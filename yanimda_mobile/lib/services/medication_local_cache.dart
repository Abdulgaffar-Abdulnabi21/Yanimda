import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/medication_models.dart';

/// A read-only-offline cache for a verified user's medication list.
///
/// Callers MUST pass the authenticated user's stable ID. This class does not
/// decide who is logged in and does not authorize access by itself.
/// Entries are encrypted before being written to SQLite.
class MedicationLocalCache {
  MedicationLocalCache._();

  static final MedicationLocalCache instance = MedicationLocalCache._();

  static const _keyStorageName = 'offline_medication_aes_key_v1';
  static const _tableName = 'medication_cache';

  final _secureStorage = const FlutterSecureStorage();
  final _cipher = AesGcm.with256bits();

  Future<Database>? _databaseFuture;
  Future<SecretKey>? _keyFuture;

  Future<Database> _database() => _databaseFuture ??= _openDatabase();

  Future<Database> _openDatabase() async {
    final directory = await getDatabasesPath();
    return openDatabase(
      p.join(directory, 'yanimda_offline_v1.db'),
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE $_tableName (
            user_id TEXT PRIMARY KEY,
            encrypted_json TEXT NOT NULL,
            saved_at TEXT NOT NULL
          )
        ''');
      },
    );
  }

  Future<SecretKey> _key() => _keyFuture ??= _loadOrCreateKey();

  Future<SecretKey> _loadOrCreateKey() async {
    final stored = await _secureStorage.read(key: _keyStorageName);
    if (stored != null) {
      final bytes = base64Decode(stored);
      if (bytes.length != 32) {
        throw StateError('Offline veri şifreleme anahtarı geçersiz.');
      }
      return SecretKey(bytes);
    }

    final created = await _cipher.newSecretKey();
    final bytes = await created.extractBytes();
    await _secureStorage.write(
      key: _keyStorageName,
      value: base64Encode(bytes),
    );
    return created;
  }

  static String _validatedUserId(String userId) {
    final id = userId.trim();
    if (id.isEmpty) {
      throw ArgumentError.value(
        userId,
        'userId',
        'Kullanıcı kimliği boş olamaz.',
      );
    }
    return id;
  }

  /// Overwrite only this user's previously cached medication list.
  /// This method must run after a successful, authenticated API response.
  Future<void> save({
    required String userId,
    required List<Medication> medications,
  }) async {
    final id = _validatedUserId(userId);
    if (medications.any((medication) => medication.userId != id)) {
      throw StateError('Başka bir kullanıcıya ait ilaçlar önbelleğe alınamaz.');
    }

    final clearJson = jsonEncode(medications.map(_toJson).toList());
    final secretBox = await _cipher.encrypt(
      utf8.encode(clearJson),
      secretKey: await _key(),
    );
    final encryptedJson = jsonEncode({
      'nonce': base64Encode(secretBox.nonce),
      'ciphertext': base64Encode(secretBox.cipherText),
      'mac': base64Encode(secretBox.mac.bytes),
    });

    final db = await _database();
    await db.insert(_tableName, {
      'user_id': id,
      'encrypted_json': encryptedJson,
      'saved_at': DateTime.now().toUtc().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// Returns null if no cache exists for this authenticated user.
  /// An empty cached list is returned as an empty list, not null.
  Future<CachedMedications?> read({required String userId}) async {
    final id = _validatedUserId(userId);
    final db = await _database();
    final rows = await db.query(
      _tableName,
      columns: ['encrypted_json', 'saved_at'],
      where: 'user_id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;

    final encrypted = jsonDecode(
      rows.single['encrypted_json']! as String,
    ) as Map<String, dynamic>;
    final secretBox = SecretBox(
      base64Decode(encrypted['ciphertext'] as String),
      nonce: base64Decode(encrypted['nonce'] as String),
      mac: Mac(base64Decode(encrypted['mac'] as String)),
    );
    final clear = await _cipher.decrypt(secretBox, secretKey: await _key());
    final rawList = jsonDecode(utf8.decode(clear)) as List<dynamic>;

    final medications = rawList
        .map(
          (entry) =>
              Medication.fromJson(Map<String, dynamic>.from(entry as Map)),
        )
        .toList(growable: false);

    if (medications.any((medication) => medication.userId != id)) {
      throw StateError('Önbellekte kullanıcı kimliği uyuşmuyor.');
    }

    return CachedMedications(
      medications: medications,
      cachedAt: DateTime.parse(rows.single['saved_at']! as String),
    );
  }

  Future<void> removeForUser({required String userId}) async {
    final db = await _database();
    await db.delete(
      _tableName,
      where: 'user_id = ?',
      whereArgs: [_validatedUserId(userId)],
    );
  }

  static Map<String, dynamic> _toJson(Medication medication) => {
    'id': medication.id,
    'user_id': medication.userId,
    'name': medication.name,
    'dosage': medication.dosage,
    'instructions': medication.instructions,
    'start_date': medication.startDate?.toIso8601String(),
    'end_date': medication.endDate?.toIso8601String(),
    'is_active': medication.isActive,
    'created_at': medication.createdAt.toIso8601String(),
    'updated_at': medication.updatedAt.toIso8601String(),
  };
}

class CachedMedications {
  const CachedMedications({required this.medications, required this.cachedAt});

  final List<Medication> medications;
  final DateTime cachedAt;
}
