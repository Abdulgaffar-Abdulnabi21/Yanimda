import 'package:flutter_test/flutter_test.dart';
import 'package:yanimda_mobile/services/offline_list_cache.dart';

void main() {
  test('İlaç saatleri birbirinden ayrı önbellek anahtarı alır', () {
    final first = OfflineListCache.medicationSchedulesFor('ilac-1');
    final second = OfflineListCache.medicationSchedulesFor('ilac-2');

    expect(first, isNot(second));
    expect(first, startsWith('medication_schedules:'));
  });

  test('Boş ilaç kimliği kabul edilmez', () {
    expect(
      () => OfflineListCache.medicationSchedulesFor('  '),
      throwsArgumentError,
    );
  });
}
