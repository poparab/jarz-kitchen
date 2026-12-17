// Repository & Riverpod providers for Tier 1 Monthly Commissary:
// wave selection persistence, packing unassigned freezer bags & component batches, and live stock counts.
import 'dart:convert';

import 'package:drift/drift.dart' hide Component;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/settings_repo.dart';
import '../../core/db/database.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../freezer/freezer_logic.dart';
import '../freezer/freezer_repository.dart';
import '../prep/prep_constants.dart' show freezerShelfDays;
import 'commissary_logic.dart';

/// Persisted counts for one [CommissaryWave].
class WaveSelection {
  final Map<String, int> dishes;
  final Map<String, int> components;

  const WaveSelection({this.dishes = const {}, this.components = const {}});

  WaveSelection copyWith({
    Map<String, int>? dishes,
    Map<String, int>? components,
  }) =>
      WaveSelection(
        dishes: dishes ?? this.dishes,
        components: components ?? this.components,
      );

  static WaveSelection decode(String? raw) {
    if (raw == null || raw.isEmpty) return const WaveSelection();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const WaveSelection();
      Map<String, int> parseMap(Object? v) {
        if (v is! Map) return const {};
        final out = <String, int>{};
        for (final e in v.entries) {
          final n = (e.value as num?)?.round() ?? 0;
          if (n > 0) out[e.key.toString()] = n;
        }
        return out;
      }

      return WaveSelection(
        dishes: parseMap(decoded['dishes']),
        components: parseMap(decoded['components']),
      );
    } catch (_) {
      return const WaveSelection();
    }
  }

  String encode() {
    final cleanDishes = {
      for (final e in dishes.entries)
        if (e.value > 0) e.key: e.value,
    };
    final cleanComponents = {
      for (final e in components.entries)
        if (e.value > 0) e.key: e.value,
    };
    return jsonEncode({
      'dishes': cleanDishes,
      'components': cleanComponents,
    });
  }
}

/// Shared setting: '0' keeps fish and shrimp/seafood soup out of the frozen month plan (bought fresh weekly); default is included.
const monthSeafoodSettingKey = 'commissary.month.seafood';

class CommissaryRepository {
  final AppDatabase db;
  CommissaryRepository(this.db);

  static String waveSettingKey(CommissaryWave wave) => 'commissary.wave.${wave.name}';

  Future<WaveSelection> loadWaveSelection(CommissaryWave wave) async {
    final raw = await getSetting(db, waveSettingKey(wave));
    return WaveSelection.decode(raw);
  }

  Future<void> saveWaveSelection(CommissaryWave wave, WaveSelection selection) =>
      setSetting(db, waveSettingKey(wave), selection.encode());

  Stream<WaveSelection> watchWaveSelection(CommissaryWave wave) {
    final key = waveSettingKey(wave);
    return (db.select(db.settings)..where((t) => t.key.equals(key)))
        .watchSingleOrNull()
        .map((r) => WaveSelection.decode(r?.value));
  }

  Future<void> setIncludeSeafood(bool on) => setSetting(db, monthSeafoodSettingKey, on ? '1' : '0');

  /// Packs one unassigned full-table (3-portion) bag of [d] into the freezer.
  Future<String> packDishBag(Dish d, {DateTime? packedOn}) async {
    final packed = dateOnly(packedOn ?? DateTime.now());
    final protein = proteinLabel(d.proteinType);
    final fz = FreezerInfo.parse(d.freezerJson);
    final bag = NewBag(
      dishId: d.id,
      label: bagLabelText(
        protein: protein.isEmpty ? null : protein,
        treatment: d.name,
        split: d.splitNote,
        cookDay: null,
        packedOn: packed,
      ),
      protein: protein.isEmpty ? null : protein,
      treatment: d.name,
      split: d.splitNote,
      atThaw: atThawNote(fz),
      cookDay: null,
      packedOn: packed,
      useBy: addDays(packed, freezerShelfDays),
      location: 'freezer',
      status: 'frozen',
    );
    return FreezerRepository(db).insertNew(bag, emergency: false);
  }

  /// Packs [batches] of component [c] into `PrepBatches` (freezer or fridge according to `c.freezable`).
  Future<String> packComponentBatch(Component c, {int batches = 1, DateTime? madeOn}) async {
    final count = batches < 1 ? 1 : batches;
    final made = dateOnly(madeOn ?? DateTime.now());
    final shelfDays = c.freezable ? (c.freezerDays ?? 90) : (c.keepsDays ?? 30);
    final qty = (c.yieldQty ?? 100) * count;
    final id = newId();
    await db.into(db.prepBatches).insert(PrepBatchesCompanion.insert(
          id: id,
          updatedAt: Value(DateTime.now()),
          componentId: c.id,
          name: c.name,
          madeOn: made,
          useBy: addDays(made, shelfDays),
          qty: qty,
          qtyLeft: qty,
          unit: Value(c.yieldUnit ?? 'g'),
          location: Value(c.freezable ? 'freezer' : 'fridge'),
          status: const Value('active'),
        ));
    return id;
  }
}

final commissaryRepoProvider = Provider<CommissaryRepository>((ref) => CommissaryRepository(ref.watch(dbProvider)));

final commissaryWaveSelectionProvider =
    StreamProvider.family<WaveSelection, CommissaryWave>((ref, wave) => ref.watch(commissaryRepoProvider).watchWaveSelection(wave));

/// Active unassigned commissary bags in the freezer (`cookDay == null && emergencyBuffer == false`).
final commissaryStockCountProvider = StreamProvider<int>((ref) {
  final db = ref.watch(dbProvider);
  return (db.select(db.freezerBags)
        ..where((b) =>
            b.deleted.equals(false) &
            b.location.equals('freezer') &
            b.status.equals('frozen') &
            b.cookDay.isNull() &
            b.emergencyBuffer.equals(false)))
      .watch()
      .map((rows) => rows.length);
});

/// Active unassigned commissary frozen bags grouped by `dishId`.
final commissaryStockByDishProvider = StreamProvider<Map<String, int>>((ref) {
  final db = ref.watch(dbProvider);
  return (db.select(db.freezerBags)
        ..where((b) =>
            b.deleted.equals(false) &
            b.location.equals('freezer') &
            b.status.equals('frozen') &
            b.cookDay.isNull() &
            b.emergencyBuffer.equals(false) &
            b.dishId.isNotNull()))
      .watch()
      .map((rows) {
    final counts = <String, int>{};
    for (final b in rows) {
      final id = b.dishId;
      if (id != null) counts[id] = (counts[id] ?? 0) + 1;
    }
    return counts;
  });
});

/// Active prep batches grouped by `componentId` (for Bases & Butters stock badges).
final commissaryStockByComponentProvider =
    StreamProvider<Map<String, ({int batches, double qtyLeft, String unit})>>((ref) {
  final db = ref.watch(dbProvider);
  return (db.select(db.prepBatches)..where((b) => b.deleted.equals(false) & b.status.equals('active'))).watch().map((rows) {
    final out = <String, ({int batches, double qtyLeft, String unit})>{};
    for (final b in rows) {
      if (b.qtyLeft <= 0.5) continue;
      final prev = out[b.componentId];
      if (prev == null) {
        out[b.componentId] = (batches: 1, qtyLeft: b.qtyLeft, unit: b.unit);
      } else {
        out[b.componentId] = (batches: prev.batches + 1, qtyLeft: prev.qtyLeft + b.qtyLeft, unit: prev.unit);
      }
    }
    return out;
  });
});

/// Whether seafood is part of the frozen month plan (shared setting, default true).
final commissaryIncludeSeafoodProvider = StreamProvider<bool>((ref) {
  final db = ref.watch(dbProvider);
  return (db.select(db.settings)..where((t) => t.key.equals(monthSeafoodSettingKey)))
      .watchSingleOrNull()
      .map((r) => r?.value != '0');
});

/// "Dinners stocked": frozen dinner bags (see [isDinnerBag]); the same number the hub, Commissary and Freezer show.
final dinnersStockedProvider = StreamProvider<int>((ref) {
  final db = ref.watch(dbProvider);
  return (db.select(db.freezerBags)..where((b) => b.deleted.equals(false) & b.status.equals('frozen') & b.location.equals('freezer') & b.dishId.isNotNull()))
      .watch()
      .map((rows) => rows.length);
});
