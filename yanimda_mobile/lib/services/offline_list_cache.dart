import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Kullanıcıya ve veri türüne göre ayrılmış, şifreli, salt-okunur offline önbellek.
/// Kimlik doğrulaması burada yapılmaz: çağıran servis doğrulanmış kullanıcı ID'si verir.
class OfflineListCache {
  OfflineListCache._();

  static final OfflineListCache instance = OfflineListCache._();

  static const String tasks = 'tasks';
  static const String appointments = 'appointments';
  static const String today = 'today';

  // Each medication's schedules are kept separately from other medications.
  static String medicationSchedulesFor(String medicationId) {
    if (medicationId.trim().isEmpty) {
      throw ArgumentError('İlaç kimliği boş olamaz.');
    }
    return 'medication_schedules:$medicationId';
  }

  static const _table = 'offline_list_cache';
  static const _keyName = 'offline_list_cache_aes_key_v1';

  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();
  final AesGcm _cipher = AesGcm.with256bits();
  Future<Database>? _databaseFuture;
  Future<SecretKey>? _keyFuture;

  Future<Database> _database() => _databaseFuture ??= _openDatabase();

  Future<Database> _openDatabase() async {
    final directory = await getDatabasesPath();
    return openDatabase(
      p.join(directory, 'yanimda_offline_lists_v1.db'),
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE $_table (
            user_id TEXT NOT NULL,
            category TEXT NOT NULL,
            encrypted_json TEXT NOT NULL,
            saved_at TEXT NOT NULL,
            PRIMARY KEY (user_id, category)
          )
        ''');
      },
    );
  }

  Future<SecretKey> _key() => _keyFuture ??= _loadOrCreateKey();

  Future<SecretKey> _loadOrCreateKey() async {
    final stored = await _secureStorage.read(key: _keyName);
    if (stored != null) {
      final bytes = base64Decode(stored);
      if (bytes.length != 32) {
        throw StateError('Offline önbellek şifreleme anahtarı geçersiz.');
      }
      return SecretKey(bytes);
    }
    final created = await _cipher.newSecretKey();
    await _secureStorage.write(
      key: _keyName,
      value: base64Encode(await created.extractBytes()),
    );
    return created;
  }

  static void _validate(String userId, String category) {
    if (userId.trim().isEmpty) {
      throw ArgumentError('Kullanıcı kimliği boş olamaz.');
    }
    if (category != tasks &&
        category != appointments &&
        category != today &&
        !(category.startsWith('medication_schedules:') &&
            category.substring('medication_schedules:'.length).trim().isNotEmpty)) {
      throw ArgumentError('Bilinmeyen offline önbellek türü.');
    }
  }

  /// Yalnızca kimliği doğrulanmış API yanıtını kaydetmek için kullanılır.
  /// Sunucu listesinde kullanıcı kimliği varsa onu da doğrular.
  Future<void> save({
    required String userId,
    required String category,
    required List<Map<String, dynamic>> entries,
  }) async {
    _validate(userId, category);
    for (final entry in entries) {
      final owner = entry['user_id'];
      if (owner != null && owner != userId) {
        throw StateError('Başka kullanıcıya ait kayıtlar saklanamaz.');
      }
    }

    final plaintext = utf8.encode(jsonEncode(entries));
    final encrypted = await _cipher.encrypt(
      plaintext,
      secretKey: await _key(),
    );
    final payload = jsonEncode({
      'nonce': base64Encode(encrypted.nonce),
      'ciphertext': base64Encode(encrypted.cipherText),
      'mac': base64Encode(encrypted.mac.bytes),
    });
    final db = await _database();
    await db.insert(
      _table,
      {
        'user_id': userId,
        'category': category,
        'encrypted_json': payload,
        'saved_at': DateTime.now().toUtc().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// null: henüz veri kaydedilmemiş. Boş liste: sunucudan boş liste alınmış.
  Future<CachedOfflineList?> read({
    required String userId,
    required String category,
  }) async {
    _validate(userId, category);
    final db = await _database();
    final rows = await db.query(
      _table,
      columns: ['encrypted_json', 'saved_at'],
      where: 'user_id = ? AND category = ?',
      whereArgs: [userId, category],
      limit: 1,
    );
    if (rows.isEmpty) return null;

    final payload = jsonDecode(rows.single['encrypted_json']! as String)
        as Map<String, dynamic>;
    final box = SecretBox(
      base64Decode(payload['ciphertext'] as String),
      nonce: base64Decode(payload['nonce'] as String),
      mac: Mac(base64Decode(payload['mac'] as String)),
    );
    final decrypted = await _cipher.decrypt(box, secretKey: await _key());
    final raw = jsonDecode(utf8.decode(decrypted)) as List<dynamic>;
    final entries = raw
        .map((entry) => Map<String, dynamic>.from(entry as Map))
        .toList(growable: false);
    for (final entry in entries) {
      final owner = entry['user_id'];
      if (owner != null && owner != userId) {
        throw StateError('Önbellekte hesap kimliği uyuşmuyor.');
      }
    }
    return CachedOfflineList(
      entries: entries,
      cachedAt: DateTime.parse(rows.single['saved_at']! as String),
    );
  }
}

class CachedOfflineList {
  const CachedOfflineList({required this.entries, required this.cachedAt});

  final List<Map<String, dynamic>> entries;
  final DateTime cachedAt;
}
