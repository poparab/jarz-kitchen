import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jarz_kitchen/core/db/database.dart';
import 'package:jarz_kitchen/features/discover/discover_repository.dart';
import 'package:jarz_kitchen/features/discover/import_draft.dart';
import 'package:jarz_kitchen/features/discover/jsonld_recipe.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('parseIsoDuration', () {
    test('common forms', () {
      expect(parseIsoDuration('PT45M'), 45);
      expect(parseIsoDuration('PT1H30M'), 90);
      expect(parseIsoDuration('P0DT20M'), 20);
      expect(parseIsoDuration('P1DT2H'), 26 * 60);
      expect(parseIsoDuration('PT90S'), 2); // rounds 1.5 up
      expect(parseIsoDuration('PT2H'), 120);
    });
    test('bad input', () {
      expect(parseIsoDuration(null), isNull);
      expect(parseIsoDuration('soon'), isNull);
      expect(parseIsoDuration('P'), isNull);
    });
  });

  group('JSON-LD', () {
    String page(String json) => '<html><head><script type="application/ld+json">$json</script></head></html>';

    test('graph with HowToSection and yield list', () {
      final r = extractRecipeFromHtml(page('''
{"@context":"https://schema.org","@graph":[
 {"@type":"WebSite","name":"x"},
 {"@type":["Recipe","Thing"],"name":"Shish Tawook &amp; Toum","description":"<p>Great</p>",
  "recipeIngredient":["500 g chicken breast","2 tbsp yogurt"],
  "prepTime":"PT15M","cookTime":"PT10M","recipeYield":["4","4 servings"],
  "image":{"@type":"ImageObject","url":"http://i/x.jpg"},
  "recipeInstructions":[
    {"@type":"HowToSection","name":"Marinate","itemListElement":[{"@type":"HowToStep","text":"Mix it."},{"@type":"HowToStep","text":"Rest 1h."}]},
    {"@type":"HowToStep","text":"Grill."}]}
]}'''), sourceUrl: 'http://x');
      expect(r, isNotNull);
      expect(r!.name, 'Shish Tawook & Toum');
      expect(r.description, 'Great');
      expect(r.ingredients, ['500 g chicken breast', '2 tbsp yogurt']);
      expect(r.steps, ['Mix it.', 'Rest 1h.', 'Grill.']);
      expect(r.totalMin, 25);
      expect(r.activeMin, 15);
      expect(r.yieldText, '4 servings');
      expect(r.imageUrl, 'http://i/x.jpg');
      expect(r.sourceUrl, 'http://x');
    });

    test('top-level array, string instructions, numeric yield', () {
      final r = extractRecipeFromHtml(page('[{"@type":"Recipe","name":"Eggs","recipeIngredient":["3 eggs"],'
          '"recipeInstructions":"Whisk.\\nCook.","totalTime":"PT10M","recipeYield":2}]'));
      expect(r!.steps, ['Whisk.', 'Cook.']);
      expect(r.totalMin, 10);
      expect(r.yieldText, '2 servings');
    });

    test('skips broken blocks and non-recipes', () {
      final html = '<script type="application/ld+json">{oops</script>${page('{"@type":"Article"}')}'
          '<script type="application/ld+json">{"@type":"Recipe","name":"Ok","recipeIngredient":["1 egg"]}</script>';
      expect(extractRecipeFromHtml(html)!.name, 'Ok');
      expect(extractRecipeFromHtml('<html></html>'), isNull);
    });
  });

  group('draft', () {
    const pantry = [
      IngredientRef('ing-chicken-breast', 'Chicken breast (boneless)'),
      IngredientRef('ing-olive-oil', 'Olive oil'),
      IngredientRef('ing-yogurt', 'Greek yogurt'),
      IngredientRef('ing-garlic', 'Garlic'),
    ];

    test('ingredient line parsing', () {
      final a = parseIngredientLine('1 1/2 tbsp olive oil, divided');
      expect(a.qty, 1.5);
      expect(a.unit, 'tbsp');
      expect(a.name, 'olive oil');
      expect(a.note, 'divided');
      final b = parseIngredientLine('2 cups yogurt (plain)');
      expect(b.qty, 480);
      expect(b.unit, 'ml');
      final c = parseIngredientLine('1 kg chicken breasts');
      expect(c.qty, 1000);
      expect(c.unit, 'g');
      final d = parseIngredientLine('Salt to taste');
      expect(d.qty, isNull);
      expect(parseIngredientLine('½ tsp cumin').qty, 0.5);
      expect(parseIngredientLine('3 garlic cloves').unit, 'pc');
    });

    test('fuzzy matching and no loose matches', () {
      expect(matchIngredient('chicken breasts', pantry)?.id, 'ing-chicken-breast');
      expect(matchIngredient('extra virgin olive oil', pantry)?.id, 'ing-olive-oil');
      expect(matchIngredient('oil', pantry), isNull);
      expect(matchIngredient('tahini', pantry), isNull);
    });

    test('exclusion warnings', () {
      final w = findExclusions('Crispy bacon, red wine, a cup of bulgur, brand name, white mushrooms, spring onions');
      final text = w.join('|');
      expect(text, contains('bacon'));
      expect(text, contains('wine'));
      expect(text, contains('bulgur'));
      expect(text, contains('mushrooms'));
      expect(text, contains('spring onions'));
      expect(text.contains('bran'), isFalse); // "brand" is not bran
      expect(findExclusions('chicken thighs and lemon'), isEmpty);
    });

    test('fromParsed maps lines, flags unmatched, guesses protein', () {
      final d = ImportDraft.fromParsed(
          const ParsedRecipe(name: 'T', ingredients: ['500 g chicken breast', '1 tsp sumac', '2 slices ham'], steps: ['Go'], yieldText: '4 servings'), pantry);
      expect(d.lines[0].matched, isTrue);
      expect(d.lines[1].matched, isFalse);
      expect(d.proteinType, 'chicken');
      expect(d.warnings.any((w) => w.contains('ham')), isTrue);
      expect(d.warnings.any((w) => w.contains('not in the pantry')), isTrue);
      expect(d.toDishJson()['steps'], [
        {'text': 'Go'}
      ]);
    });

    test('plain text parser', () {
      final r = parseRecipeText('Spicy kofta\nIngredients\n- 500 g mince\n- 1 tsp cumin\nMethod\n1. Mix\n2. Grill');
      expect(r!.name, 'Spicy kofta');
      expect(r.ingredients, ['500 g mince', '1 tsp cumin']);
      expect(r.steps, ['Mix', 'Grill']);
      expect(parseRecipeText('just words'), isNull);
    });
  });

  group('repository (offline)', () {
    test('url import parses JSON-LD and saving creates a want_to_try dish', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      await db.into(db.ingredients).insert(IngredientsCompanion.insert(id: 'ing-egg', nameEn: 'Egg', category: 'dairy_eggs'));
      final client = MockClient((req) async => http.Response(
          '<script type="application/ld+json">{"@type":"Recipe","name":"Omelette","recipeIngredient":["3 eggs","1 tsp chili flakes"],'
          '"recipeInstructions":["Whisk","Fry"]}</script>',
          200,
          headers: {'content-type': 'text/html'}));
      final repo = DiscoverRepository(db, client: client);
      final id = await repo.createJob('url', 'https://example.com/omelette');
      expect(await repo.process(id), isNull);
      final job = await (db.select(db.importJobs)..where((j) => j.id.equals(id))).getSingle();
      expect(job.status, 'ready');
      final draft = (await repo.draftForJob(job))!;
      expect(draft.name, 'Omelette');
      expect(draft.lines.first.matched, isTrue);
      final dishId = await repo.saveDraft(draft, jobId: id);
      final dish = await (db.select(db.dishes)..where((d) => d.id.equals(dishId))).getSingle();
      expect(dish.status, 'want_to_try');
      expect(dish.source, 'imported');
      final after = await (db.select(db.importJobs)..where((j) => j.id.equals(id))).getSingle();
      expect(after.status, 'accepted');
      await db.close();
    });

    test('photo without backend stays queued; page without recipe fails', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final repo = DiscoverRepository(db, client: MockClient((r) async => http.Response('<html></html>', 200)));
      final p = await repo.createJob('photo', 'x.jpg');
      expect(await repo.process(p), contains('Connect backend'));
      expect((await (db.select(db.importJobs)..where((j) => j.id.equals(p))).getSingle()).status, 'queued');
      final u = await repo.createJob('url', 'https://example.com');
      expect(await repo.process(u), contains('No recipe data'));
      expect((await (db.select(db.importJobs)..where((j) => j.id.equals(u))).getSingle()).status, 'failed');
      await db.close();
    });

    test('backend path uses import-recipe', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      String? called;
      final repo = DiscoverRepository(db, callFunction: (n, b) async {
        called = n;
        return {
          'dish': {'name': 'AI dish', 'ingredients': [], 'steps': []},
          'warnings': ['careful']
        };
      });
      final id = await repo.createJob('text', 'anything');
      expect(await repo.process(id), isNull);
      expect(called, 'import-recipe');
      final job = await (db.select(db.importJobs)..where((j) => j.id.equals(id))).getSingle();
      final draft = (await repo.draftForJob(job))!;
      expect(draft.warnings, contains('careful'));
      await db.close();
    });
  });
}
