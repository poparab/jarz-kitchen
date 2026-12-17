// Loads assets/seed/*.json into the database (first run and after app updates).
import 'dish_edit_marks.dart';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../db/database.dart';
import '../models/models.dart' show decodeStrings;

/// Returns the raw text of a seed file (e.g. `dishes.json`) or null if missing.
typedef SeedLoader = Future<String?> Function(String fileName);

Future<String?> assetSeedLoader(String fileName) async {
  try {
    return await rootBundle.loadString('assets/seed/$fileName');
  } catch (_) {
    return null;
  }
}

/// Seeds every table from assets when the `people` table is empty.
Future<void> seedIfEmpty(AppDatabase db, {SeedLoader? loader}) async {
  final count = await db.people.count().getSingle();
  if (count > 0) return;
  await _run(db, loader ?? assetSeedLoader, onlyMissing: false);
}

/// Inserts seed rows whose ids are not present yet (also counts soft-deleted
/// rows as present, so a dish the user deleted does not come back).
Future<void> reseedMissing(AppDatabase db, {SeedLoader? loader}) =>
    _run(db, loader ?? assetSeedLoader, onlyMissing: true);

Future<void> _run(AppDatabase db, SeedLoader load, {required bool onlyMissing}) async {
  _failedFiles.clear();
  // Parse outside the transaction so a bad file only skips that file.
  final files = <String, List<Map<String, dynamic>>>{};
  final hashes = <String, String>{};
  for (final f in _files) {
    try {
      final text = await load(f);
      if (text == null || text.trim().isEmpty) continue;
      final raw = jsonDecode(text);
      if (raw is! List) continue;
      files[f] = raw.whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList();
      hashes[f] = _fnv(text);
    } catch (e) {
      debugPrint('Seed: skipped $f ($e)');
    }
  }
  if (files.isEmpty) return;
  _catalogStamp = await _readCatalogStamp(load);

  await db.transaction(() async {
    await _table(db, db.people, 'people.json', files, onlyMissing, _person);
    await _table(db, db.ingredients, 'ingredients.json', files, onlyMissing, _ingredient);
    await _table(db, db.substitutions, 'substitutions.json', files, onlyMissing, _substitution);
    await _table(db, db.components, 'components.json', files, onlyMissing, _component);
    await _table(db, db.dishes, 'dishes.json', files, onlyMissing, _dish);
    await _table(db, db.exercises, 'exercises.json', files, onlyMissing, _exercise);
    await _table(db, db.programs, 'programs.json', files, onlyMissing, _program);
    await _refreshChanged(db, files, hashes, onlyMissing);
  });
}

/// Server-first catalog (push_catalog.py): the moment the bundled dishes/components were last pushed to the backend,
/// from `assets/seed/catalog_meta.json`. Null when the file is missing (then the seeder behaves as before).
/// A dish or component row whose updatedAt is after the stamp changed after the bundled copy was made (on the server
/// or in the app), so the bundled copy must never overwrite it. Rows the seeder writes carry the stamp as their
/// updatedAt, so they never look newer than the server's copy of the same push and are never pushed back over it.
DateTime? _catalogStamp;

Future<DateTime?> _readCatalogStamp(SeedLoader load) async {
  try {
    final text = await load('catalog_meta.json');
    if (text == null || text.trim().isEmpty) return null;
    final m = jsonDecode(text);
    return m is Map ? DateTime.tryParse('${m['stamp']}') : null;
  } catch (_) {
    return null;
  }
}

/// True when [updatedAt] is after the catalog stamp: the row is newer than the bundled copy and is left alone.
bool _newerThanBundled(DateTime updatedAt) {
  final s = _catalogStamp;
  return s != null && updatedAt.isAfter(s);
}

/// FNV-1a hash of a seed file's text: tells whether the bundled file changed since last applied.
String _fnv(String text) {
  var h = 0x811c9dc5;
  for (final c in text.codeUnits) {
    h = ((h ^ c) * 0x01000193) & 0xFFFFFFFF;
  }
  return '${text.length}:${h.toRadixString(16)}';
}

/// v2 prefix: devices that recorded hashes during the failed first v2 import retry once.
/// Seed files with at least one row that failed to insert or refresh during this run;
/// their hash is not recorded, so the next start tries again.
final _failedFiles = <String>{};

String _hashKey(String file) => 'seed.hash.v2.$file';

const _catalogSyncKey = 'seed.catalog.3tier.v1';
const _catalogSyncKeyV2 = 'seed.catalog.3tier.v2';
const _catalogSyncKeyV3 = 'seed.catalog.3tier.v3';
const _catalogSyncKeyV4 = 'seed.catalog.3tier.v4';

/// v3: dishes whose seed content changed after v2 ran on devices (short ribs: honest times and tradition).
const catalogV3DishIds = <String>['dish-c-short-ribs'];

/// v4 (mince menu): koobideh and Aleppo kebab dropped, shakshuka cup is cheese-only; the burger and daoud basha are new rows.
const catalogV4DishIds = <String>[
  'dish-scout-kabab-koobideh',
  'dish-lib-main-004',
  'dish-bf-shakshuka-cup',
  'dish-c-beef-burger',
  'dish-c-daoud-basha',
];

/// Setting that lists the dish ids the v1 catalog pass dropped (so v2 only rescues seed drops, never a user's own drop).
const _autoDroppedKey = 'seed.catalog.autodropped';

/// Dish ids whose seed status/content changed after v1; v2 re-applies them (drop -> want_to_try when rescued).
/// Extend this list and bump the key to run another pass.
const catalogV2DishIds = <String>[
  'dish-a2',
  'dish-a3',
  'dish-a4',
  'dish-a5',
  'dish-a6',
  'dish-a7',
  'dish-b1',
  'dish-b2',
  'dish-b3',
  'dish-b4',
  'dish-b5',
  'dish-b6',
  'dish-b7',
  'dish-x1',
  'dish-bf-beef-labneh-mezze',
  'dish-bf-chicken-halloumi-box',
  'dish-bf-quraish-spiced-beef',
  'dish-bf-shakshuka-cup',
  'dish-c-balsamic-brisket',
  'dish-c-beef-birria',
  'dish-c-bolti-zaatar-sumac',
  'dish-c-harissa-lamb-shanks',
  'dish-c-moroccan-chicken-chickpea',
  'dish-c-seabass-herb-butter',
  'dish-c-short-ribs',
  'dish-chicken-burrito-bowl',
  'dish-lib-main-004',
  'dish-lib-main-005',
  'dish-lib-main-025',
  'dish-lib-main-043',
  'dish-lib-main-046',
  'dish-lib-main-051',
  'dish-lib-main-058',
  'dish-lib-main-061',
  'dish-lib-main-063',
  'dish-lib-main-085',
  'dish-lib-main-088',
  'dish-lib-main-090',
  'dish-lib-main-108',
  'dish-lib-main-130',
  'dish-lib-main-151',
  'dish-lib-main-153',
  'dish-lib-soup-148',
  'dish-scout-anticuchos-de-lomo',
  'dish-scout-carne-asada',
  'dish-scout-chermoula-lamb-chops',
  'dish-scout-crying-tiger-beef',
  'dish-scout-gai-yang',
  'dish-scout-kabab-koobideh',
  'dish-scout-katmis-mtsvadi',
  'dish-scout-kofta-el-hati',
  'dish-scout-lebanese-lemon-garlic-chicken',
  'dish-scout-ojingeo-gui',
  'dish-scout-pollo-asado',
  'dish-scout-ras-el-hanout-lamb',
  'dish-scout-singari-sea-bass',
  'dish-scout-tandoori-prawns',
  'dish-scout-tavuk-sis',
  'dish-scout-teba-shio',
];

/// True when a dish must not be dropped: it is in a current/future plan entry, has a live freezer bag or has a rating.
Future<bool> _dishInUse(AppDatabase db, String id) async {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final plan = await (db.select(db.planEntries)
        ..where((t) => t.dishId.equals(id) & t.deleted.equals(false) & t.day.isBiggerOrEqualValue(today))
        ..limit(1))
      .get();
  if (plan.isNotEmpty) return true;
  final bags = await (db.select(db.freezerBags)
        ..where((t) =>
            t.dishId.equals(id) & t.deleted.equals(false) & (t.status.equals('frozen') | t.status.equals('thawing')))
        ..limit(1))
      .get();
  if (bags.isNotEmpty) return true;
  final ratings = await (db.select(db.ratings)..where((t) => t.dishId.equals(id) & t.deleted.equals(false))..limit(1)).get();
  return ratings.isNotEmpty;
}

/// When a bundled seed file changed since it was last applied, existing rows pick up the new
/// content: every seeded component, and dishes whose source is sprint01 / scout. Dishes made or
/// imported by the user, ratings, status, tweak notes and photos are never touched.
/// On a fresh install ([onlyMissing] false) the hashes are just recorded.
Future<void> _refreshChanged(
  AppDatabase db,
  Map<String, List<Map<String, dynamic>>> files,
  Map<String, String> hashes,
  bool onlyMissing,
) async {
  final stored = <String, String>{
    for (final s in await db.select(db.settings).get())
      if (s.key.startsWith('seed.hash.v2.') || s.key == _catalogSyncKey || s.key == _catalogSyncKeyV2 || s.key == _catalogSyncKeyV3 || s.key == _catalogSyncKeyV4 || s.key == _autoDroppedKey)
        s.key: s.value,
  };
  final needCatalogSync = onlyMissing && stored[_catalogSyncKey] != '1';
  final needCatalogV2 = onlyMissing && stored[_catalogSyncKeyV2] != '1';
  final needCatalogV3 = onlyMissing && stored[_catalogSyncKeyV3] != '1';
  final needCatalogV4 = onlyMissing && stored[_catalogSyncKeyV4] != '1';
  final autoDropped = <String>{
    if (stored[_autoDroppedKey] != null) ...decodeStrings(stored[_autoDroppedKey]),
  };
  var autoDroppedChanged = false;
  for (final entry in hashes.entries) {
    final key = _hashKey(entry.key);
    final changed = stored[key] != entry.value;
    final runDishes = entry.key == 'dishes.json' && (changed || needCatalogSync || needCatalogV2 || needCatalogV3 || needCatalogV4);
    if (onlyMissing && (changed || runDishes)) {
      final rows = files[entry.key] ?? const [];
      if (entry.key == 'components.json') {
        for (final m in rows) {
          final id = m['id'];
          if (id is! String || id.isEmpty) continue;
          try {
            final curC = await (db.select(db.components)..where((t) => t.id.equals(id))).getSingleOrNull();
            if (curC != null && _newerThanBundled(curC.updatedAt)) continue;
            await (db.update(db.components)..where((t) => t.id.equals(id))).write(_component(m));
          } catch (e) {
            _failedFiles.add('components.json');
            debugPrint('Seed: could not refresh component $id ($e)');
          }
        }
      } else if (entry.key == 'dishes.json') {
        for (final m in rows) {
          final id = m['id'];
          if (id is! String || id.isEmpty) continue;
          try {
            final cur = await (db.select(db.dishes)..where((t) => t.id.equals(id))).getSingleOrNull();
            if (cur == null) continue;
            if (_newerThanBundled(cur.updatedAt)) continue;
            final edited = dishUserEdited(cur.serviceJson);
            if (needCatalogSync && !edited) {
              if (m['status'] == 'drop' && cur.status != 'drop' && cur.status != 'keep') {
                if (await _dishInUse(db, id)) continue;
                await (db.update(db.dishes)..where((t) => t.id.equals(id)))
                    .write(DishesCompanion(status: const Value('drop'), updatedAt: Value(DateTime.now())));
                if (autoDropped.add(id)) autoDroppedChanged = true;
                continue;
              }
              if (m['status'] == 'active' && m['source'] == 'sprint01' && cur.source == 'library_v5') {
                final upd = _dish(m).copyWith(
                  status: cur.status == 'keep' ? const Value.absent() : Value(m['status'] as String),
                  tweakNotes: const Value.absent(),
                  photoUrl: const Value.absent(),
                );
                await (db.update(db.dishes)..where((t) => t.id.equals(id))).write(upd);
                continue;
              }
            }
            if (!edited &&
                cur.status != 'keep' &&
                ((needCatalogV2 && catalogV2DishIds.contains(id)) || (needCatalogV3 && catalogV3DishIds.contains(id)) ||
                    (needCatalogV4 && catalogV4DishIds.contains(id)))) {
              if (await _applyCatalogV2(db, cur, m, autoDropped, hasRecord: stored[_autoDroppedKey] != null)) continue;
            }
            if (!changed) continue;
            // breakfast_v2 dishes were first seeded with source 'manual': match them by id
            final seeded = cur.source == 'sprint01' || cur.source == 'scout' || id.startsWith('dish-bf-');
            if (seeded && !edited) {
              final upd = _dish(m).copyWith(
                status: const Value.absent(),
                tweakNotes: const Value.absent(),
                photoUrl: const Value.absent(),
                source: const Value.absent(),
                sourceUrl: const Value.absent(),
              );
              await (db.update(db.dishes)..where((t) => t.id.equals(id))).write(upd);
            } else {
              // R7-B5 / R7-B6: a dish the household edited, and the library dishes, keep their content; only new Arabic
              // text whose English text is still the seed's own is added.
              final add = _additiveArabic(cur, m);
              if (add != null) await (db.update(db.dishes)..where((t) => t.id.equals(id))).write(add);
            }
          } catch (e) {
            _failedFiles.add('dishes.json');
            debugPrint('Seed: could not refresh dish $id ($e)');
          }
        }
      }
    }
    if (changed && !_failedFiles.contains(entry.key)) {
      await db.into(db.settings).insertOnConflictUpdate(SettingsCompanion.insert(key: key, value: entry.value));
    }
  }
  if (autoDroppedChanged) {
    await db.into(db.settings).insertOnConflictUpdate(
        SettingsCompanion.insert(key: _autoDroppedKey, value: jsonEncode(autoDropped.toList()..sort())));
  }
  if (files.containsKey('dishes.json') && !_failedFiles.contains('dishes.json')) {
    if (stored[_catalogSyncKey] != '1') {
      await db.into(db.settings).insertOnConflictUpdate(SettingsCompanion.insert(key: _catalogSyncKey, value: '1'));
    }
    if (stored[_catalogSyncKeyV2] != '1') {
      await db.into(db.settings).insertOnConflictUpdate(SettingsCompanion.insert(key: _catalogSyncKeyV2, value: '1'));
    }
    if (stored[_catalogSyncKeyV3] != '1') {
      await db.into(db.settings).insertOnConflictUpdate(SettingsCompanion.insert(key: _catalogSyncKeyV3, value: '1'));
    }
    if (stored[_catalogSyncKeyV4] != '1') {
      await db.into(db.settings).insertOnConflictUpdate(SettingsCompanion.insert(key: _catalogSyncKeyV4, value: '1'));
    }
  }
}

/// v2 pass for one dish: re-applies the seed status and content. Returns true when it handled the dish.
/// A rescue (seed no longer drops it) only revives a dish that the seed dropped (or, on a device with no record
/// of v1 drops, any dropped dish), moving it to `want_to_try`.
Future<bool> _applyCatalogV2(
  AppDatabase db,
  Dish cur,
  Map<String, dynamic> m,
  Set<String> autoDropped, {
  required bool hasRecord,
}) async {
  final id = cur.id;
  final seedStatus = (m['status'] as String?) ?? 'want_to_try';
  final now = Value(DateTime.now());
  if (seedStatus == 'drop') {
    if (cur.status == 'drop' || await _dishInUse(db, id)) return true;
    await (db.update(db.dishes)..where((t) => t.id.equals(id))).write(DishesCompanion(status: const Value('drop'), updatedAt: now));
    return true;
  }
  final isDropped = cur.status == 'drop';
  if (isDropped && hasRecord && !autoDropped.contains(id)) return true; // the user's own drop stays
  if (cur.source == 'manual' && !id.startsWith('dish-bf-')) {
    // user-created dish: only the status flip, never its content
    if (isDropped) {
      await (db.update(db.dishes)..where((t) => t.id.equals(id)))
          .write(DishesCompanion(status: const Value('want_to_try'), updatedAt: now));
    }
    return true;
  }
  final upd = _dish(m).copyWith(
    status: isDropped ? const Value('want_to_try') : const Value.absent(),
    tweakNotes: const Value.absent(),
    photoUrl: const Value.absent(),
    source: const Value.absent(),
    sourceUrl: const Value.absent(),
    updatedAt: now,
  );
  await (db.update(db.dishes)..where((t) => t.id.equals(id))).write(upd);
  return true;
}

String _tr(Object? v) => (v as String? ?? '').trim();

Map<String, dynamic> _asMap(String? json) {
  if (json == null || json.trim().isEmpty) return <String, dynamic>{};
  try {
    final d = jsonDecode(json);
    return d is Map ? Map<String, dynamic>.from(d) : <String, dynamic>{};
  } catch (_) {
    return <String, dynamic>{};
  }
}

/// The Arabic keys of a seed dish that an existing dish can take without losing anything of its own (R7-B5): a key is added
/// only when the dish has none yet AND its English counterpart is still the seed's text (an edited English text would
/// not match its new Arabic). Null when nothing is to be added.
DishesCompanion? _additiveArabic(Dish cur, Map<String, dynamic> seed) {
  var changed = false;
  final svc = _asMap(cur.serviceJson);
  final seedSvc = seed['service'] is Map ? Map<String, dynamic>.from(seed['service'] as Map) : <String, dynamic>{};
  void svcKey(String arKey, String? curEn, String enKey) {
    final ar = _tr(seed[arKey]).isNotEmpty ? _tr(seed[arKey]) : _tr(seedSvc[arKey]);
    if (ar.isEmpty || _tr(svc[arKey]).isNotEmpty) return;
    if (_tr(curEn) != _tr(seed[enKey])) return;
    svc[arKey] = ar;
    changed = true;
  }

  svcKey('summaryAr', cur.summary, 'summary');
  svcKey('splitNoteAr', cur.splitNote, 'splitNote');
  svcKey('carbSideAr', cur.carbSide, 'carbSide');
  final fz = _asMap(cur.freezerJson);
  final seedFz = seed['freezer'] is Map ? Map<String, dynamic>.from(seed['freezer'] as Map) : <String, dynamic>{};
  var fzChanged = false;
  if (_tr(seedFz['labelNoteAr']).isNotEmpty && _tr(fz['labelNoteAr']).isEmpty && _tr(fz['labelNote']) == _tr(seedFz['labelNote'])) {
    fz['labelNoteAr'] = seedFz['labelNoteAr'];
    fzChanged = true;
  }
  final nameAr = _tr(seed['nameAr']);
  final addName = nameAr.isNotEmpty && _tr(cur.nameAr).isEmpty && _tr(cur.name) == _tr(seed['name']);
  if (!changed && !fzChanged && !addName) return null;
  return DishesCompanion(
    serviceJson: changed ? Value(jsonEncode(svc)) : const Value.absent(),
    freezerJson: fzChanged ? Value(jsonEncode(fz)) : const Value.absent(),
    nameAr: addName ? Value(nameAr) : const Value.absent(),
  );
}

const _files = [
  'people.json',
  'ingredients.json',
  'substitutions.json',
  'components.json',
  'dishes.json',
  'exercises.json',
  'programs.json',
];

Future<void> _table<T extends Table, D>(
  AppDatabase db,
  TableInfo<T, D> table,
  String file,
  Map<String, List<Map<String, dynamic>>> files,
  bool onlyMissing,
  Insertable<D> Function(Map<String, dynamic>) build,
) async {
  final rows = files[file];
  if (rows == null) return;
  var existing = <String>{};
  if (onlyMissing) {
    final res = await db.customSelect('SELECT id FROM ${table.actualTableName}').get();
    existing = res.map((r) => r.read<String>('id')).toSet();
  }
  for (final row in rows) {
    final id = row['id'];
    if (id is! String || id.isEmpty) continue;
    if (existing.contains(id)) continue;
    try {
      await db.into(table).insertOnConflictUpdate(build(row));
    } catch (e) {
      _failedFiles.add(file);
      debugPrint('Seed: bad row $id in $file ($e)');
    }
  }
}

// ---- field helpers -------------------------------------------------------

String? _s(Map<String, dynamic> m, String k) {
  final v = m[k];
  return v == null ? null : v.toString();
}

Value<String?> _sn(Map<String, dynamic> m, String k) => Value(_s(m, k));

Value<double?> _dn(Map<String, dynamic> m, String k) {
  final v = m[k];
  if (v is num) return Value(v.toDouble());
  if (v is String) return Value(double.tryParse(v));
  return const Value(null);
}

Value<int?> _in(Map<String, dynamic> m, String k) {
  final v = m[k];
  if (v is num) return Value(v.round());
  if (v is String) return Value(int.tryParse(v));
  return const Value(null);
}

/// Optional non-null value: absent -> column default.
Value<String> _sd(Map<String, dynamic> m, String k) {
  final v = _s(m, k);
  return v == null ? const Value.absent() : Value(v);
}

Value<double> _dd(Map<String, dynamic> m, String k) {
  final v = m[k];
  return v is num ? Value(v.toDouble()) : const Value.absent();
}

Value<int> _id(Map<String, dynamic> m, String k) {
  final v = m[k];
  return v is num ? Value(v.round()) : const Value.absent();
}

Value<bool> _bd(Map<String, dynamic> m, String k) {
  final v = m[k];
  return v is bool ? Value(v) : const Value.absent();
}

/// Native JSON under [k] (no `Json` suffix) -> JSON text column.
Value<String> _j(Map<String, dynamic> m, String k) =>
    m[k] == null ? const Value.absent() : Value(jsonEncode(m[k]));

Value<DateTime> _updated(Map<String, dynamic> m) {
  final v = m['updatedAt'];
  final d = v is String ? DateTime.tryParse(v) : null;
  return Value(d ?? DateTime.now());
}

/// Dishes and components: a seed row without its own updatedAt takes the catalog stamp (see [_catalogStamp]), so a
/// fresh install or a seed refresh never looks newer than the server's copy of the same push.
Value<DateTime> _updatedCatalog(Map<String, dynamic> m) {
  final v = m['updatedAt'];
  final d = v is String ? DateTime.tryParse(v) : null;
  return Value(d ?? _catalogStamp ?? DateTime.now());
}

String _req(Map<String, dynamic> m, String k, [String fallback = '']) => _s(m, k) ?? fallback;

// ---- per-table mapping ---------------------------------------------------

PeopleCompanion _person(Map<String, dynamic> m) => PeopleCompanion(
      id: Value(_req(m, 'id')),
      updatedAt: _updated(m),
      name: Value(_req(m, 'name')),
      heightCm: _dn(m, 'heightCm'),
      startKg: _dn(m, 'startKg'),
      goalKg: _dn(m, 'goalKg'),
      kcalMin: _in(m, 'kcalMin'),
      kcalMax: _in(m, 'kcalMax'),
      proteinMinG: _in(m, 'proteinMinG'),
      proteinMaxG: _in(m, 'proteinMaxG'),
      fiberMinG: _in(m, 'fiberMinG'),
      portionFactor: _dd(m, 'portionFactor'),
      exclusionsJson: _j(m, 'exclusions'),
      ttcSafety: _bd(m, 'ttcSafety'),
    );

IngredientsCompanion _ingredient(Map<String, dynamic> m) => IngredientsCompanion(
      id: Value(_req(m, 'id')),
      updatedAt: _updated(m),
      nameEn: Value(_req(m, 'nameEn')),
      nameAr: _sn(m, 'nameAr'),
      category: Value(_req(m, 'category', 'other')),
      defaultShop: _sd(m, 'defaultShop'),
      unit: _sd(m, 'unit'),
      gramsPerPiece: _dn(m, 'gramsPerPiece'),
      kcal100: _dn(m, 'kcal100'),
      protein100: _dn(m, 'protein100'),
      carbs100: _dn(m, 'carbs100'),
      fat100: _dn(m, 'fat100'),
      fiber100: _dn(m, 'fiber100'),
      nutritionSource: _sn(m, 'nutritionSource'),
      role: _sn(m, 'role'),
      approved: _bd(m, 'approved'),
      notes: _sn(m, 'notes'),
      flagsJson: _j(m, 'flags'),
    );

SubstitutionsCompanion _substitution(Map<String, dynamic> m) => SubstitutionsCompanion(
      id: Value(_req(m, 'id')),
      updatedAt: _updated(m),
      fromName: Value(_req(m, 'fromName')),
      toName: Value(_req(m, 'toName')),
      note: _sn(m, 'note'),
    );

ComponentsCompanion _component(Map<String, dynamic> m) => ComponentsCompanion(
      id: Value(_req(m, 'id')),
      updatedAt: _updatedCatalog(m),
      name: Value(_req(m, 'name')),
      nameAr: _sn(m, 'nameAr'),
      role: Value(_req(m, 'role', 'sauce')),
      ingredientsJson: _j(m, 'ingredients'),
      stepsJson: _j(m, 'steps'),
      keepsDays: _in(m, 'keepsDays'),
      freezable: _bd(m, 'freezable'),
      heat: _id(m, 'heat'),
      notes: _sn(m, 'notes'),
      freezerDays: _in(m, 'freezerDays'),
      yieldQty: _dn(m, 'yieldQty'),
      yieldUnit: _sn(m, 'yieldUnit'),
      finishJson: _j(m, 'finish'),
      prepJson: _j(m, 'prep'),
    );

/// The dish's service JSON with its Arabic summary, split note and carb-side note folded in (R5-U9): the seed keeps them
/// as dish keys, the database keeps them inside `serviceJson` (no extra column, no sync schema change).
Value<String> _dishService(Map<String, dynamic> m) {
  final extra = {for (final k in const ['summaryAr', 'splitNoteAr', 'carbSideAr']) if ((m[k] as String?)?.trim().isNotEmpty ?? false) k: m[k]};
  if (extra.isEmpty) return _j(m, 'service');
  final base = m['service'] is Map ? Map<String, dynamic>.from(m['service'] as Map) : <String, dynamic>{};
  return Value(jsonEncode({...base, ...extra}));
}

DishesCompanion _dish(Map<String, dynamic> m) => DishesCompanion(
      id: Value(_req(m, 'id')),
      updatedAt: _updatedCatalog(m),
      name: Value(_req(m, 'name')),
      nameAr: _sn(m, 'nameAr'),
      mealType: Value(_req(m, 'mealType', 'dinner')),
      proteinType: _sn(m, 'proteinType'),
      tradition: _sn(m, 'tradition'),
      heat: _id(m, 'heat'),
      difficulty: _sd(m, 'difficulty'),
      activeMin: _in(m, 'activeMin'),
      totalMin: _in(m, 'totalMin'),
      status: _sd(m, 'status'),
      source: _sd(m, 'source'),
      sourceUrl: _sn(m, 'sourceUrl'),
      equipment: _sn(m, 'equipment'),
      summary: _sn(m, 'summary'),
      componentsJson: _j(m, 'components'),
      ingredientsJson: _j(m, 'ingredients'),
      stepsJson: _j(m, 'steps'),
      prepTasksJson: _j(m, 'prepTasks'),
      freezerJson: _j(m, 'freezer'),
      safetyJson: _j(m, 'safety'),
      splitNote: _sn(m, 'splitNote'),
      carbSide: _sn(m, 'carbSide'),
      kcalPerPortion: _dn(m, 'kcalPerPortion'),
      proteinPerPortion: _dn(m, 'proteinPerPortion'),
      carbsPerPortion: _dn(m, 'carbsPerPortion'),
      fiberPerPortion: _dn(m, 'fiberPerPortion'),
      costNote: _sn(m, 'costNote'),
      photoUrl: _sn(m, 'photoUrl'),
      tagsJson: _j(m, 'tags'),
      tweakNotes: _sn(m, 'tweakNotes'),
      serviceJson: _dishService(m),
    );

ExercisesCompanion _exercise(Map<String, dynamic> m) => ExercisesCompanion(
      id: Value(_req(m, 'id')),
      updatedAt: _updated(m),
      name: Value(_req(m, 'name')),
      nameAr: _sn(m, 'nameAr'),
      muscle: Value(_req(m, 'muscle', 'full_body')),
      equipmentJson: _j(m, 'equipment'),
      homeOk: _bd(m, 'homeOk'),
      gymOk: _bd(m, 'gymOk'),
      lowImpact: _bd(m, 'lowImpact'),
      measure: _sd(m, 'measure'),
      cues: _sn(m, 'cues'),
      regressionsJson: _j(m, 'regressions'),
      progressionsJson: _j(m, 'progressions'),
      imageUrl: _sn(m, 'imageUrl'),
    );

ProgramsCompanion _program(Map<String, dynamic> m) => ProgramsCompanion(
      id: Value(_req(m, 'id')),
      updatedAt: _updated(m),
      name: Value(_req(m, 'name')),
      mode: Value(_req(m, 'mode', 'home')),
      person: _sd(m, 'person'),
      description: _sn(m, 'description'),
      daysJson: _j(m, 'days'),
      active: _bd(m, 'active'),
    );
