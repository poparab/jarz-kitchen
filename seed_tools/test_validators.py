# -*- coding: utf-8 -*-
"""One failing fixture per audit round-1 rule (validate_audit.py) plus the live seed must pass them all.

Run: python -m unittest test_validators   (from app/seed_tools)
"""
import json
import unittest
from pathlib import Path

import validate_audit as V

SEED = Path(__file__).resolve().parent.parent / 'jarz_kitchen' / 'assets' / 'seed'


def line(name, qty=None, unit='g', iid=None, group=None, note=None):
    d = {'name': name, 'qty': qty, 'unit': unit}
    if iid:
        d['ingredientId'] = iid
    if group:
        d['group'] = group
    if note:
        d['note'] = note
    return d


def dish(**kw):
    d = dict(id='dish-x', name='X', mealType='dinner', source='manual', proteinType='chicken', ingredients=[], steps=[], prepTasks=[], components=[],
             freezer={'freezable': False, 'acidAtThaw': False}, safety={}, tags=[], splitNote=None, summary='', service=None, totalMin=30)
    d.update(kw)
    return d


def comp(**kw):
    c = dict(id='cmp-x', name='X', role='sauce', ingredients=[], steps=[], keepsDays=5, freezable=False, notes=None, finish=[],
             prep={'activeMin': 5, 'passiveMin': 0, 'resource': 'hands', 'who': 'either', 'finishSteps': [], 'container': 'a', 'containerAr': 'ب'})
    c.update(kw)
    return c


ING = {
    'ing-chicken-thigh-boneless': {'id': 'ing-chicken-thigh-boneless', 'category': 'poultry'},
    'ing-beef-mince': {'id': 'ing-beef-mince', 'category': 'red_meat'},
    'ing-sea-bass-fillet': {'id': 'ing-sea-bass-fillet', 'category': 'seafood'},
    'ing-lemon-juice': {'id': 'ing-lemon-juice', 'category': 'produce'},
}


def run(rule, dishes=(), comps=(), subs=()):
    errs = []
    ctx = dict(dishes=list(dishes), comps={c['id']: c for c in comps}, ings=ING, subs=list(subs))
    rule(ctx, errs.append)
    return errs


class RuleFixtures(unittest.TestCase):
    def test_acid_in_freezable_marinade(self):
        c = comp(role='marinade', freezable=True, ingredients=[line('Lemon juice', 25, iid='ing-lemon-juice')])
        self.assertTrue(run(V.rule_acid_freezer, comps=[c]))
        ok = comp(role='marinade', freezable=True, ingredients=[line('Garlic', 10)], finish=[line('Lemon juice', 25, iid='ing-lemon-juice')])
        self.assertFalse(run(V.rule_acid_freezer, comps=[ok]))

    def test_acid_bagged_with_the_meat(self):
        d = dish(freezer={'freezable': True, 'acidAtThaw': False}, ingredients=[line('Lime juice', 30, iid='ing-lime-juice', group='Marinade')])
        self.assertTrue(run(V.rule_acid_freezer, dishes=[d]))
        ok = dish(freezer={'freezable': True, 'acidAtThaw': True}, ingredients=[line('Lime juice', 30, group='Add at thaw')],
                  prepTasks=[{'id': 'thaw', 'when': 'at_thaw'}])
        self.assertFalse(run(V.rule_acid_freezer, dishes=[ok]))

    def test_acid_at_thaw_needs_a_task(self):
        d = dish(freezer={'freezable': True, 'acidAtThaw': True})
        self.assertTrue(run(V.rule_acid_freezer, dishes=[d]))

    def test_protein_quantity(self):
        d = dish(ingredients=[line('Chicken', 1400, iid='ing-chicken-thigh-boneless')])
        self.assertTrue(run(V.rule_protein_qty, dishes=[d]))
        self.assertFalse(run(V.rule_protein_qty, dishes=[dish(ingredients=[line('Chicken', 750, iid='ing-chicken-thigh-boneless')])]))

    def test_split_note_sums_to_the_protein(self):
        d = dish(proteinType='beef', splitNote='500 g him / 250 g her mince', ingredients=[line('Beef mince', 600, iid='ing-beef-mince')])
        self.assertTrue(run(V.rule_protein_qty, dishes=[d]))

    def test_keep_days(self):
        self.assertTrue(run(V.rule_keep_days, dishes=[dish(freezer={'keepsDaysFridge': 4, 'labelNote': 'Chicken tagine | cooked in sauce | reheat steaming'})]))
        self.assertTrue(run(V.rule_keep_days, dishes=[dish(freezer={'keepsDaysFridge': 4, 'labelNote': 'Musakhan chicken | rubbed, no onions'})]))
        self.assertFalse(run(V.rule_keep_days, dishes=[dish(freezer={'keepsDaysFridge': 3, 'labelNote': 'Chicken tagine | cooked in sauce'})]))

    def test_substitutions(self):
        self.assertTrue(run(V.rule_substitutions, subs=[{'id': 'sub-a', 'toName': 'Cauliflower rice, cabbage ribbons'}]))
        self.assertTrue(run(V.rule_substitutions, subs=[{'id': 'sub-b', 'toName': 'Green onion whites'}]))
        self.assertFalse(run(V.rule_substitutions, subs=[{'id': 'sub-c', 'toName': 'Yellow onion + celery'}]))

    def test_protein_type(self):
        d = dish(proteinType='veg', ingredients=[line('Beef mince', 750, iid='ing-beef-mince')])
        self.assertTrue(run(V.rule_protein_type, dishes=[d]))
        self.assertFalse(run(V.rule_protein_type, dishes=[dish(proteinType='beef', ingredients=[line('Beef mince', 750, iid='ing-beef-mince')])]))

    def test_her_temp_on_cooked_meat(self):
        self.assertTrue(run(V.rule_her_temp, dishes=[dish(mealType='breakfast', tags=['breakfast_v2'], proteinType='beef')]))
        self.assertFalse(run(V.rule_her_temp, dishes=[dish(mealType='breakfast', tags=['breakfast_v2'], proteinType='beef', safety={'herTargetTempC': 71})]))

    def test_shelf_life_note_vs_field(self):
        self.assertTrue(run(V.rule_shelf_life, comps=[comp(keepsDays=4, notes='Fridge 1 month.')]))
        self.assertTrue(run(V.rule_shelf_life, comps=[comp(keepsDays=21, steps=[{'text': 'Fridge 5 days, then eat.', 'textAr': 'ب'}])]))
        self.assertFalse(run(V.rule_shelf_life, comps=[comp(keepsDays=14, notes='Fridge 14 days.')]))

    def test_finish_step_does_not_hardcode_grams(self):
        c = comp(prep={'activeMin': 5, 'passiveMin': 0, 'resource': 'hands', 'who': 'either', 'container': 'a', 'containerAr': 'ب',
                       'finishSteps': [{'text': 'Grate 3 g garlic into the 50 g of dressing you use.', 'textAr': 'ب'}]})
        self.assertTrue(run(V.rule_finish_hardcoded, comps=[c]))

    def test_at_thaw_never_a_cooking_step(self):
        d = dish(service={'fire': [{'atMin': 0}]}, steps=[{'text': 'Add 30 g lemon juice to the bag at thaw.'}])
        self.assertTrue(run(V.rule_step_at_thaw, dishes=[d]))

    def test_one_marinating_window(self):
        d = dish(source='scout', summary='marinated 4-8 h', prepTasks=[{'title': 'Marinate 2-4 h'}])
        self.assertTrue(run(V.rule_one_window, dishes=[d]))

    def test_eggs_in_steps_match_the_list(self):
        d = dish(ingredients=[line('Eggs', 6.5, 'pc', iid='ing-egg')], steps=[{'text': 'Whisk 10 eggs with the spinach.'}])
        self.assertTrue(run(V.rule_step_vs_ingredient, dishes=[d]))

    def test_fish_has_an_arabic_market_name(self):
        d = dish(proteinType='fish', ingredients=[line('Fish cubes', 300, iid='ing-sea-bass-fillet')])
        self.assertTrue(run(V.rule_fish_names, dishes=[d]))
        self.assertTrue(run(V.rule_fish_names, dishes=[dish(ingredients=[line('cut in 3 cm chunks', 750, iid='ing-chicken-thigh-boneless')])]))

    def test_probe_temperature_only(self):
        self.assertTrue(run(V.rule_temp_c, dishes=[dish(steps=[{'text': 'Roast at 200 C 12 minutes.', 'tempC': 200}])]))

    def test_non_freezable_dish_has_no_at_thaw_group(self):
        self.assertTrue(run(V.rule_acid_freezer, dishes=[dish(ingredients=[line('Lemon juice', 40, group='Add at thaw')])]))

    def test_pho_is_not_cooked_by_ladling(self):
        d = dish(steps=[{'text': 'Ladle boiling broth over the raw slices; cover her bowl 2 min to reach 63 °C.'}])
        self.assertTrue(run(V.rule_cooked_in_bowl, dishes=[d]))

    def test_whole_cut_fields_and_rest(self):
        d = dish(id='dish-lib-main-093', proteinType='beef', safety={'herTargetTempC': 63})
        self.assertTrue(run(V.rule_whole_cut, dishes=[d]))
        d2 = dish(proteinType='beef', safety={'herTargetTempC': 63, 'wholeCut': True, 'hisMinC': 55, 'hisMaxC': 57}, steps=[{'text': 'Sear; her slices back in the pan to 63 °C.'}])
        self.assertTrue(run(V.rule_whole_cut, dishes=[d2]))

    def test_breakfast_light_plates(self):
        self.assertTrue(run(V.rule_breakfast_light, dishes=[dish(id='dish-lib-light-020', mealType='snack')]))

    def test_arabic_on_steps_and_pull_lines(self):
        self.assertTrue(run(V.rule_arabic_text, comps=[comp(steps=['Mix and store airtight.'])]))
        d = dish(service={'pull': [{'text': 'Tomato 250 g', 'textAr': 'Tomato 250 g'}]})
        self.assertTrue(run(V.rule_arabic_text, dishes=[d]))

    def test_wait_after_the_cooking_steps(self):
        d = dish(service={'fire': [{'atMin': 0}]}, steps=[{'text': 'Sear.'}, {'text': 'Dice the tomato and drain it 5 min.'}])
        self.assertTrue(run(V.rule_step_order, dishes=[d]))

    def test_passive_minutes_match_the_step(self):
        c = comp(steps=[{'text': 'Marinate the thighs 2 h or overnight.', 'textAr': 'ب'}])
        self.assertTrue(run(V.rule_passive_min, comps=[c]))

    def test_session_components_are_referenced(self):
        c = comp(id='cmp-labneh')
        c['prep']['session'] = 'saturday'
        self.assertTrue(run(V.rule_session_components, comps=[c]))

    def test_timer_matches_per_side(self):
        d = dish(service={'fire': [{'text': 'Sear 2 min per side in two batches', 'minutes': 2}]})
        self.assertTrue(run(V.rule_timers, dishes=[d]))

    def test_step_timer_text(self):
        bad = dish(steps=[{'text': 'Sear 3 min per side for medium-rare.', 'minutes': 12}])
        self.assertTrue(run(V.rule_step_timer_text, dishes=[bad]))
        ok = dish(steps=[{'text': 'Sear 3 min per side (his, 6 min); hers 1-2 min more (8 min on the timer).', 'minutes': 8}])
        self.assertFalse(run(V.rule_step_timer_text, dishes=[ok]))
        rest = dish(steps=[{'text': 'Salt the steaks, sear 3 min per side. Rest 5 min.', 'minutes': 11}])
        self.assertFalse(run(V.rule_step_timer_text, dishes=[rest]))

    def test_component_cook_min(self):
        p = {'activeMin': 10, 'passiveMin': 30, 'resource': 'oven', 'who': 'either', 'finishSteps': [], 'container': 'a', 'containerAr': 'ب'}
        bad = comp(steps=[{'text': 'Air-fry the whole eggplant 200 C for 25 min.'}], prep=p)
        self.assertTrue(run(V.rule_component_cook_min, comps=[bad]))
        ok = comp(steps=[{'text': 'Air-fry the whole eggplant 200 C for 25 min.'}], prep=dict(p, activeMin=5, passiveMin=20))
        self.assertFalse(run(V.rule_component_cook_min, comps=[ok]))
        marinated = comp(steps=[{'text': 'Marinate 2 h, then roast 16 min.'}], prep=dict(p, passiveMin=120))
        self.assertFalse(run(V.rule_component_cook_min, comps=[marinated]))

    def test_no_dev_notes(self):
        bad = dish(steps=[{'text': 'Take the meat out 20 min early. (the setout task does this while the pan heats)'}])
        self.assertTrue(run(V.rule_no_dev_notes, dishes=[bad]))
        self.assertFalse(run(V.rule_no_dev_notes, dishes=[dish(steps=[{'text': 'Rest the steak (3 min), then slice.'}])]))

    def test_component_name_ar(self):
        self.assertTrue(run(V.rule_component_name_ar, comps=[comp(nameAr='Garlic yogurt')]))
        self.assertFalse(run(V.rule_component_name_ar, comps=[comp(nameAr='زبادي بالثوم')]))

    def test_label_note_ar(self):
        d = dish(freezer={'freezable': True, 'labelNote': 'Adana logs \u00b7 6 \u00d7 125 g \u00b7 him 4, her 2'})
        self.assertTrue(run(V.rule_label_note_ar, dishes=[d]))
        d['freezer']['labelNoteAr'] = 'أصابع أضنة \u00b7 6 \u00d7 125 جم'
        self.assertFalse(run(V.rule_label_note_ar, dishes=[d]))

    def test_label_note_ar_required_for_every_active_freezable_dish(self):
        # R5-B5: not only the templated notes
        d = dish(status='active', freezer={'freezable': True, 'labelNote': 'Pulled beef \u00b7 315 + 160 g \u00b7 reheat steaming hot'})
        self.assertTrue(run(V.rule_label_note_ar, dishes=[d]))
        d['freezer']['labelNoteAr'] = 'لحمة مسحّبة'
        self.assertFalse(run(V.rule_label_note_ar, dishes=[d]))
        dormant = dish(status='want_to_try', freezer={'freezable': True, 'labelNote': 'Poached chicken | 750 g | reheat steaming'})
        self.assertFalse(run(V.rule_label_note_ar, dishes=[dormant]))

    def test_library_bag_text_ar(self):
        # R8-U6: a library dish's split note has an Arabic version too
        d = dish(status='want_to_try', splitNote='500 g him / 250 g her')
        self.assertEqual(len(run(V.rule_library_bag_ar, dishes=[d])), 1)
        d['splitNoteAr'] = 'him 500'
        self.assertEqual(len(run(V.rule_library_bag_ar, dishes=[d])), 1)
        d['splitNoteAr'] = '500 جم له / 250 جم لها'
        self.assertFalse(run(V.rule_library_bag_ar, dishes=[d]))
        self.assertFalse(run(V.rule_library_bag_ar, dishes=[dish(status='active', splitNote='500 g him')]))

    def test_dish_text_ar_required_for_every_active_dish(self):
        # R5-U9: summary and split note have an Arabic version without English words
        d = dish(status='active', summary='Grill dinner. Buy: chicken 750 g.', splitNote='Him: two-thirds. Her: one-third.')
        self.assertEqual(len(run(V.rule_dish_text_ar, dishes=[d])), 2)
        d['summaryAr'] = 'عشا مشويات. الشراء: فراخ 750 جم.'
        d['splitNoteAr'] = 'Him: ثلثين. هي: التلت.'
        self.assertEqual(len(run(V.rule_dish_text_ar, dishes=[d])), 1)
        d['splitNoteAr'] = 'هو: ثلثين. هي: التلت.'
        self.assertFalse(run(V.rule_dish_text_ar, dishes=[d]))
        d['ingredients'] = [line('Onion', 100, note='sliced')]
        self.assertTrue(run(V.rule_dish_text_ar, dishes=[d]))
        d['ingredients'][0]['noteAr'] = 'متقطّع شرايح'
        self.assertFalse(run(V.rule_dish_text_ar, dishes=[d]))
        self.assertFalse(run(V.rule_dish_text_ar, dishes=[dish(status='want_to_try', summary='x', splitNote='y')]))

    def test_shared_library_label_notes_have_arabic(self):
        d = dish(status='want_to_try', freezer={'freezable': True, 'labelNote': 'Whole cut, bag with salt only; thaw in fridge.'})
        self.assertTrue(run(V.rule_label_note_ar, dishes=[d]))

    def test_arabic_spelling(self):
        self.assertTrue(run(V.rule_arabic_dish_spelling, dishes=[dish(nameAr='جوجه \u06a9باب')]))
        self.assertFalse(run(V.rule_arabic_dish_spelling, dishes=[dish(nameAr='جوجه كباب')]))

    def test_variant_tags(self):
        self.assertTrue(run(V.rule_variant_tags, dishes=[dish(tags=['variant:Beef Pho'])]))
        self.assertTrue(run(V.rule_variant_tags, dishes=[dish(tags=['variant:beef-pho'])]))  # one dish only

    def test_total_minutes(self):
        d = dish(source='library_v5', totalMin=30, steps=[{'minutes': 120}, {'minutes': 10}])
        self.assertTrue(run(V.rule_total_min, dishes=[d]))

    def test_depends_on_stays_in_the_same_when(self):
        d = dish(prepTasks=[{'id': 'a', 'when': 'friday'}, {'id': 'b', 'when': 'cook_day', 'dependsOn': ['a']}])
        self.assertTrue(run(V.rule_depends_on, dishes=[d]))


class RoundTwoFixtures(unittest.TestCase):
    """One failing fixture (and a passing twin) per audit round-2 rule."""

    def test_freezable_dish_never_bags_a_non_freezable_acid_marinade(self):
        m = comp(id='cmp-m', role='marinade', freezable=False, ingredients=[line('Lemon juice', 30, iid='ing-lemon-juice')])
        d = dish(freezer={'freezable': True, 'acidAtThaw': True}, components=[{'role': 'marinade', 'componentId': 'cmp-m'}])
        self.assertTrue(run(V.rule_acid_split, dishes=[d], comps=[m]))
        ok = comp(id='cmp-m', role='marinade', freezable=False, ingredients=[line('Garlic', 10)])
        self.assertFalse(run(V.rule_acid_split, dishes=[d], comps=[ok]))
        # not freezable dish: the marinade is mixed on the cook day, fine
        self.assertFalse(run(V.rule_acid_split, dishes=[dish(components=[{'role': 'marinade', 'componentId': 'cmp-m'}])], comps=[m]))

    def test_one_marinating_window_per_dish(self):
        m = comp(id='cmp-m', role='marinade', steps=[{'text': 'Chicken marinates up to 48 h.'}])
        d = dish(components=[{'role': 'marinade', 'componentId': 'cmp-m'}],
                 prepTasks=[{'id': 'thaw', 'when': 'at_thaw', 'title': 'Add the lemon (up to 24 h in the lemon)'}])
        self.assertTrue(run(V.rule_marinate_window, dishes=[d], comps=[m]))
        m2 = comp(id='cmp-m', role='marinade', steps=[{'text': 'Chicken takes the lemon 4-24 h.'}])
        self.assertFalse(run(V.rule_marinate_window, dishes=[d], comps=[m2]))
        # label disagrees with the task
        d3 = dish(freezer={'freezable': True, 'acidAtThaw': False, 'labelNote': 'fridge, up to 40 h'},
                  prepTasks=[{'id': 'marinate', 'when': 'friday', 'title': 'Coat the chicken (fridge, up to 24 h)'}])
        self.assertTrue(run(V.rule_marinate_window, dishes=[d3]))

    def test_no_raw_marinate_task_in_the_saturday_session(self):
        d = dish(prepTasks=[{'id': 'marinate', 'when': 'saturday', 'title': 'Cube the chicken and marinate (Saturday session, fridge, up to 40 h)'}])
        self.assertTrue(run(V.rule_marinate_session, dishes=[d]))
        self.assertFalse(run(V.rule_marinate_session, dishes=[dish(prepTasks=[{'id': 'marinate', 'when': 'friday', 'title': 'Cube and marinate'}])]))
        self.assertFalse(run(V.rule_marinate_session, dishes=[dish(tags=['sunday_only'], prepTasks=d['prepTasks'])]))
        # a cooked Saturday batch is not a raw marinade
        self.assertFalse(run(V.rule_marinate_session, dishes=[dish(prepTasks=[{'id': 'braise', 'when': 'saturday', 'title': 'Batch braise the beef'}])]))

    def test_garlic_in_oil_keeps_four_days(self):
        c = comp(id='cmp-g', keepsDays=7, ingredients=[line('Garlic', 16, iid='ing-garlic'), line('Olive oil', 28, iid='ing-olive-oil')])
        self.assertTrue(run(V.rule_garlic_oil, comps=[c]))
        self.assertFalse(run(V.rule_garlic_oil, comps=[dict(c, keepsDays=4)]))
        # acidified (lemon) or a pinch in a big cooked batch: not this rule
        acid = dict(c, ingredients=c['ingredients'] + [line('Lemon juice', 30, iid='ing-lemon-juice')])
        self.assertFalse(run(V.rule_garlic_oil, comps=[acid]))
        big = dict(c, ingredients=[line('Tomato', 2000, iid='ing-tomato'), line('Garlic', 6, iid='ing-garlic'), line('Olive oil', 30, iid='ing-olive-oil')])
        self.assertFalse(run(V.rule_garlic_oil, comps=[big]))

    def test_no_acid_at_thaw_for_fish(self):
        d = dish(proteinType='fish', freezer={'freezable': True, 'acidAtThaw': True},
                 prepTasks=[{'id': 'thaw', 'when': 'at_thaw', 'title': 'Move the bag and add 25 g lemon juice'}])
        self.assertEqual(len(run(V.rule_fish_acid, dishes=[d])), 2)
        ok = dish(proteinType='fish', freezer={'freezable': True, 'acidAtThaw': False}, prepTasks=[{'id': 'thaw', 'when': 'day_before', 'title': 'Move the bag'}])
        self.assertFalse(run(V.rule_fish_acid, dishes=[ok]))
        self.assertFalse(run(V.rule_fish_acid, dishes=[dish(freezer={'freezable': True, 'acidAtThaw': True})]))

    def test_short_acid_window_is_not_at_thaw(self):
        m = comp(id='cmp-m', role='marinade', steps=[{'text': 'Steak 2-4 h only.'}])
        d = dish(freezer={'freezable': True, 'acidAtThaw': True}, components=[{'role': 'marinade', 'componentId': 'cmp-m'}])
        self.assertTrue(run(V.rule_short_window, dishes=[d], comps=[m]))
        long_ = comp(id='cmp-m', role='marinade', steps=[{'text': 'Thighs up to 24 h in the citrus.'}])
        self.assertFalse(run(V.rule_short_window, dishes=[d], comps=[long_]))
        cook_day = dish(freezer={'freezable': True, 'acidAtThaw': False}, components=[{'role': 'marinade', 'componentId': 'cmp-m'}])
        self.assertFalse(run(V.rule_short_window, dishes=[cook_day], comps=[m]))

    def test_at_thaw_text_has_arabic(self):
        bad = dish(prepTasks=[{'id': 'thaw', 'when': 'at_thaw', 'title': 'Add lemon', 'titleAr': 'ضيف lemon juice'}])
        self.assertTrue(run(V.rule_thaw_arabic, dishes=[bad]))
        self.assertTrue(run(V.rule_thaw_arabic, dishes=[dish(prepTasks=[{'id': 'thaw', 'when': 'at_thaw', 'title': 'Add lemon'}])]))
        ok = dish(prepTasks=[{'id': 'thaw', 'when': 'at_thaw', 'title': 'Add lemon', 'titleAr': 'ضيف عصير ليمون'}])
        self.assertFalse(run(V.rule_thaw_arabic, dishes=[ok]))
        # an at-thaw ingredient line without any Arabic name
        d = dish(ingredients=[line('Lime juice', 30, iid='ing-unknown', group='At thaw (add to bag)')])
        self.assertTrue(run(V.rule_thaw_arabic, dishes=[d]))
        d2 = dish(ingredients=[dict(line('Lime juice', 30, iid='ing-unknown', group='At thaw (add to bag)'), nameAr='عصير ليمون أخضر')])
        self.assertFalse(run(V.rule_thaw_arabic, dishes=[d2]))
        m = comp(role='marinade', finish=[line('Apple cider vinegar', 15, iid='ing-unknown')])
        self.assertTrue(run(V.rule_thaw_arabic, comps=[m]))

    def test_freeze_months_match_freezer_days(self):
        c = comp(freezable=True, freezerDays=90, steps=[{'text': 'Strain; freeze in portions (6 months).'}])
        self.assertTrue(run(V.rule_freeze_months, comps=[c]))
        self.assertFalse(run(V.rule_freeze_months, comps=[dict(c, freezerDays=180)]))
        self.assertTrue(run(V.rule_freeze_months, comps=[dict(c, freezable=False, freezerDays=None)]))


class LiveSeed(unittest.TestCase):
    def test_live_seed_passes_every_audit_rule(self):
        data = {fn: json.loads((SEED / fn).read_text(encoding='utf8')) for fn in ('dishes.json', 'components.json', 'substitutions.json')}
        ings = {i['id']: i for i in json.loads((SEED / 'ingredients.json').read_text(encoding='utf8'))}
        errs = []
        V.run({'dishes.json': data['dishes.json'], 'components.json': data['components.json'], 'substitutions.json': data['substitutions.json']}, ings, errs.append)
        self.assertEqual(errs, [])


if __name__ == '__main__':
    unittest.main()
