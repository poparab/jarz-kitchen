import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/data/settings_repo.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/core/providers.dart';

void main() {
  test('get/set/json and live provider', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    expect(await getSetting(db, 'k'), isNull);
    await setSetting(db, 'k', 'v');
    await setSetting(db, 'k', 'v2');
    expect(await getSetting(db, 'k'), 'v2');
    await setJson(db, 'j', {'a': [1, 2]});
    expect(await getJson(db, 'j'), {'a': [1, 2]});
    expect(await getJson(db, 'missing'), isNull);

    final c = ProviderContainer(overrides: [dbProvider.overrideWithValue(db)]);
    addTearDown(c.dispose);
    final sub = c.listen(settingProvider('k'), (_, _) {});
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(sub.read().value, 'v2');
    await setSetting(db, 'k', 'v3');
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(sub.read().value, 'v3');
  });
}
