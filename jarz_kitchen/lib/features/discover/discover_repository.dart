// Import jobs, want-to-try queue and saving drafts as dishes.
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../core/db/database.dart';
import '../../core/providers.dart';
import '../../core/sync/backend.dart';
import 'import_draft.dart';
import 'jsonld_recipe.dart';

typedef FunctionCaller = Future<Map<String, dynamic>> Function(String name, Map<String, dynamic> body);

class DiscoverRepository {
  DiscoverRepository(this.db, {this.callFunction, http.Client? client}) : _http = client ?? http.Client();
  final AppDatabase db;

  /// Non-null only when the backend is ready.
  final FunctionCaller? callFunction;
  final http.Client _http;

  Stream<List<Dish>> watchWantToTry() => (db.select(db.dishes)
        ..where((d) => d.deleted.equals(false) & d.status.equals('want_to_try'))
        ..orderBy([(d) => OrderingTerm.desc(d.updatedAt)]))
      .watch();

  Stream<List<ImportJob>> watchJobs() => (db.select(db.importJobs)
        ..where((j) => j.deleted.equals(false) & j.status.isNotValue('accepted'))
        ..orderBy([(j) => OrderingTerm.desc(j.updatedAt)])
        ..limit(15))
      .watch();

  Future<List<IngredientRef>> pantry() async {
    final rows = await (db.select(db.ingredients)..where((i) => i.deleted.equals(false))).get();
    return [for (final i in rows) IngredientRef(i.id, i.nameEn, i.nameAr)];
  }

  Future<List<Dish>> allDishes() => (db.select(db.dishes)..where((d) => d.deleted.equals(false))).get();

  Future<void> setDishStatus(String id, String status) => (db.update(db.dishes)..where((d) => d.id.equals(id)))
      .write(DishesCompanion(status: Value(status), updatedAt: Value(DateTime.now())));

  // ---- import ----

  Future<String> createJob(String kind, String input) async {
    final id = newId();
    await db.into(db.importJobs).insert(ImportJobsCompanion.insert(id: id, kind: kind, input: input, updatedAt: Value(DateTime.now())));
    return id;
  }

  Future<void> _update(String id, {String? status, String? resultJson, String? error}) =>
      (db.update(db.importJobs)..where((j) => j.id.equals(id))).write(ImportJobsCompanion(
        status: status == null ? const Value.absent() : Value(status),
        resultJson: resultJson == null ? const Value.absent() : Value(resultJson),
        error: Value(error),
        updatedAt: Value(DateTime.now()),
      ));

  Future<void> discardJob(String id) =>
      (db.update(db.importJobs)..where((j) => j.id.equals(id))).write(ImportJobsCompanion(deleted: const Value(true), updatedAt: Value(DateTime.now())));

  /// Runs the job. Returns an error text, or null on success (job is then `ready`).
  Future<String?> process(String jobId, {String? photoBase64}) async {
    final job = await (db.select(db.importJobs)..where((j) => j.id.equals(jobId))).getSingle();
    await _update(jobId, status: 'processing');
    try {
      if (callFunction != null) {
        final res = await callFunction!('import-recipe', {
          'kind': job.kind,
          'input': job.input,
          if (photoBase64 != null) 'photoBase64': photoBase64,
        });
        if (res['dish'] is! Map) throw StateError('The backend returned no recipe.');
        await _update(jobId, status: 'ready', resultJson: jsonEncode({'dish': res['dish'], 'warnings': res['warnings'] ?? const []}));
        return null;
      }
      if (job.kind == 'url') {
        final uri = Uri.tryParse(job.input.trim());
        if (uri == null || !uri.hasScheme) throw StateError('That does not look like a web address.');
        final resp = await _http.get(uri, headers: {'User-Agent': 'Mozilla/5.0 JarzKitchen'}).timeout(const Duration(seconds: 20));
        if (resp.statusCode >= 400) throw StateError('The site answered ${resp.statusCode}.');
        final parsed = extractRecipeFromHtml(utf8.decode(resp.bodyBytes, allowMalformed: true), sourceUrl: uri.toString());
        if (parsed == null || parsed.ingredients.isEmpty) {
          throw StateError('No recipe data found on that page. Connect backend in Settings to read it with AI.');
        }
        return _storeParsed(jobId, parsed);
      }
      if (job.kind == 'text') {
        final parsed = parseRecipeText(job.input);
        if (parsed == null) throw StateError('Could not find an "Ingredients" heading. Connect backend in Settings to read free text with AI.');
        return _storeParsed(jobId, parsed);
      }
      throw StateError('Connect backend in Settings to read ${job.kind == 'photo' ? 'photos' : 'this kind of input'}.');
    } catch (e) {
      final msg = e is StateError ? e.message : e.toString();
      // Photos with no backend stay queued so they can be retried later.
      final stillQueued = callFunction == null && job.kind != 'url' && job.kind != 'text';
      await _update(jobId, status: stillQueued ? 'queued' : 'failed', error: msg);
      return msg;
    }
  }

  Future<String?> _storeParsed(String jobId, ParsedRecipe parsed) async {
    final draft = ImportDraft.fromParsed(parsed, await pantry());
    await _update(jobId, status: 'ready', resultJson: jsonEncode({'dish': draft.toDishJson(), 'warnings': draft.warnings}));
    return null;
  }

  Future<ImportDraft?> draftForJob(ImportJob job) async {
    if (job.resultJson == null) return null;
    final m = jsonDecode(job.resultJson!);
    if (m is! Map) return null;
    final dish = m['dish'];
    if (dish is! Map) return null;
    return ImportDraft.fromDishJson(Map<String, dynamic>.from(dish), await pantry(),
        warnings: (m['warnings'] as List? ?? const []).map((e) => e.toString()).toList());
  }

  /// Saves the draft as a want_to_try dish and closes the job.
  Future<String> saveDraft(ImportDraft d, {String? jobId, String source = 'imported'}) async {
    final id = newId();
    await db.into(db.dishes).insert(DishesCompanion.insert(
      id: id,
      name: d.name.trim().isEmpty ? 'Imported recipe' : d.name.trim(),
      mealType: d.mealType,
      proteinType: Value(d.proteinType),
      tradition: Value(d.tradition),
      heat: Value(d.heat),
      activeMin: Value(d.activeMin),
      totalMin: Value(d.totalMin),
      status: const Value('want_to_try'),
      source: Value(source),
      sourceUrl: Value(d.sourceUrl),
      summary: Value(d.summary),
      photoUrl: Value(d.photoUrl),
      ingredientsJson: Value(jsonEncode([for (final l in d.lines) l.line.toJson()])),
      stepsJson: Value(jsonEncode([for (final s in d.steps) {'text': s}])),
      tagsJson: Value(jsonEncode(d.tags)),
      updatedAt: Value(DateTime.now()),
    ));
    if (jobId != null) await _update(jobId, status: 'accepted');
    return id;
  }

  // ---- scout ----

  Future<List<ImportDraft>> scout({int count = 5}) async {
    if (callFunction == null) throw StateError('Connect backend in Settings');
    final dishes = await allDishes();
    final pantryRows = await pantry();
    final res = await callFunction!('dish-scout', {
      'count': count,
      'avoidIds': [for (final d in dishes) d.id],
      'pantry': [for (final p in pantryRows) p.nameEn],
    });
    final list = (res['dishes'] as List? ?? const []).whereType<Map>();
    return [for (final m in list) ImportDraft.fromDishJson(Map<String, dynamic>.from(m), pantryRows)];
  }
}

final discoverRepositoryProvider = Provider<DiscoverRepository>((ref) {
  final ready = ref.watch(backendStatusProvider) == BackendStatus.ready;
  return DiscoverRepository(
    ref.watch(dbProvider),
    callFunction: ready ? (n, b) => invokeFunction(ref, n, b) : null,
  );
});

final wantToTryProvider = StreamProvider<List<Dish>>((ref) => ref.watch(discoverRepositoryProvider).watchWantToTry());
final importJobsProvider = StreamProvider<List<ImportJob>>((ref) => ref.watch(discoverRepositoryProvider).watchJobs());
