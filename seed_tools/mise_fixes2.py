# -*- coding: utf-8 -*-
"""Audit round 2 (R2-S1 .. R2-S16, R2-M1, R2-M7, R2-M9): dish-level fixes that sit on top of the built assemblies.

apply(dishes, comps, per_portion) runs from build_seed.main() after mise_extra.apply(). Every patch asserts that the text it
replaces is there, so a changed source fails the build loudly instead of silently skipping the fix.

The acid-timing contract the app reads (one convention, three cases):
  * acid at thaw (night before, up to 24 h in the acid): freezer.acidAtThaw true, a prep task id `thaw` with when `at_thaw`
    whose title ends "(up to N h in the lemon)" / "(up to N h in the citrus)", the acid lines in the dish group "At thaw (add to bag)".
  * acid at the cook-day afternoon (short window, beef): freezer.acidAtThaw false, a prep task id `marinate` with when `cook_day`
    whose title contains "N-M h before cooking", the acid lines in the dish group "Citrus, added 2-4 h before cooking (not frozen)".
  * acid at the table (fish fillets): freezer.acidAtThaw false, no acid task, the lemon in the dish group "At the table".
"""
import re
from lines import mk
from mise_components import LL
from catalog import BY_KEY


def _dish(byid, did):
    d = byid.get(did)
    assert d is not None, did
    return d


def _task(d, tid):
    t = [x for x in d['prepTasks'] if x['id'] == tid]
    assert len(t) == 1, (d['id'], tid)
    return t[0]


def _sub(text, old, new, what):
    assert old in text, (what, old[:60])
    return text.replace(old, new)


def _step_text(d, i, old, new, ar_old=None, ar_new=None, minutes=None):
    s = d['steps'][i]
    s['text'] = _sub(s['text'], old, new, d['id'] + ' step %d' % i)
    if ar_new is not None:
        s['textAr'] = ar_new if ar_old is None else _sub(s['textAr'], ar_old, ar_new, d['id'] + ' step %d ar' % i)
    if minutes is not None:
        s['minutes'] = minutes


def _freezer(d, **kw):
    d['freezer'].update(kw)


def _renutrition(d, per_portion):
    d.update(per_portion(d['ingredients']))


def apply(dishes, comps, per_portion):
    by = {d['id']: d for d in dishes}

    # ---------------------------------------------------------------- R2-S2 / R2-S3 / R2-S4 / R2-S8: acid timing and bag labels
    _freezer(_dish(by, 'dish-scout-carne-asada'), acidAtThaw=False,
             labelNote='Steaks in the spice paste, frozen flat · 750 g · him 2/3, her 1/3 · add the citrus 2-4 h before cooking (cook-day afternoon), not at thaw')
    _freezer(_dish(by, 'dish-scout-pollo-asado'),
             labelNote='Pollo asado thighs · 750 g · him 2/3, her 1/3 · add orange juice, lime juice and vinegar at thaw (up to 24 h in the citrus)')
    _freezer(_dish(by, 'dish-scout-pollo-a-la-brasa'),
             labelNote='Thighs in brasa marinade · 750 g · him 2/3, her 1/3 · add 30 g lime juice at thaw')
    _freezer(_dish(by, 'dish-scout-joojeh-kabab'),
             labelNote='Joojeh in saffron yogurt (no lemon) · 750 g · him 2/3, her 1/3 · add 30 g lemon juice at thaw (up to 24 h in the lemon)')
    _freezer(_dish(by, 'dish-scout-lebanese-lemon-garlic-chicken'),
             labelNote='Chicken in yogurt marinade (no lemon) · 750 g · him 2/3, her 1/3 · add 40 g lemon juice at thaw (up to 24 h in the lemon)')
    # raw dry-brined wings freeze fine (R2-S8): fridge only for a Saturday / Sunday dinner
    _freezer(_dish(by, 'dish-scout-teba-shio'), freezable=True, keepsDaysFridge=2,
             labelNote='Dry-brined wings · 1.4 kg · him 2/3, her 1/3 · Saturday or Sunday dinner: uncovered in the fridge; any other day: frozen flat')

    # R3-U2: raw fish, shrimp and calamari keep 1 day in the fridge (trying to conceive); the soup's raw tubs freeze flat
    # for any dinner after Saturday and thaw the night before. The cooked soup base keeps 3 days on its own.
    _freezer(_dish(by, 'dish-b1'), freezable=True, keepsDaysFridge=1,
             labelNote='Raw seafood tubs (fish, shrimp, calamari) · him 2/3, her 1/3 · Friday or Saturday dinner: fridge, 1 day; any later day: frozen flat, thawed the night before')

    # sea bream fillets: the lemon goes on the cooked fish, never into the bag (R2-S2)
    d = _dish(by, 'dish-lib-main-149')
    _freezer(d, acidAtThaw=False, labelNote="Za'atar-oil freezes in; squeeze the lemon over the cooked fish at the table.")
    t = _task(d, 'thaw')
    t.update(when='day_before', title='Move the bag from the freezer to the fridge', titleAr='انقل الكيس من الفريزر للتلاجة')
    t = _task(d, 'rub')
    t['title'] = _sub(t['title'], '(cook fresh or freeze, lemon at thaw)', '(cook fresh or freeze flat; the lemon goes on the cooked fish)', 'lib-149 rub')

    # ---------------------------------------------------------------- R2-S6 whole roasted chicken: one path (raw freeze, lemon at thaw, roast on the cook day)
    d = _dish(by, 'dish-lib-main-139')
    lines = []
    for l in d['ingredients']:
        if l['name'] == 'Lemon, zest and juice':
            lines.append(mk('Lemon zest', None, 'to_taste', 'zest of 1 lemon', 'Rub', 'lemon'))
            continue
        lines.append(l)
    for l in LL('lemon-juice 40'):
        l['group'] = 'Add at thaw'
        lines.append(l)
    assert len(lines) == len(d['ingredients']) + 1
    d['ingredients'] = lines
    _step_text(d, 0, 'Rub herbs, lemon, garlic, paprika, salt and oil under and over the skin.',
               'Rub the herbs, lemon zest, garlic, paprika, salt and oil under and over the skin; the lemon juice goes in at thaw.',
               'ودلّكي التتبيلة تحت وفوق الجلد.', 'ودلّكي التتبيلة (من غير عصير الليمون) تحت وفوق الجلد؛ والعصير بيتضاف وقت الفك.')
    t = _task(d, 'spatch')
    t.update(title='Spatchcock the bird, rub it with the herb-oil rub and the lemon zest (no juice), bag flat and freeze',
             titleAr='اشطري الفرخة ودلّكيها بتتبيلة الأعشاب والزيت وقشر الليمون (من غير عصير)، وكيّسيها مسطّحة وجمّديها')
    t = _task(d, 'roast')
    t.update(when='cook_day', dependsOn=[])
    t = _task(d, 'thaw')
    t.update(title='Move the bag to the fridge and add 40 g lemon juice (the juice of 1 lemon)', titleAr='انقل الكيس للتلاجة وضيف 40 جم عصير ليمون (عصير ليمونة)')
    _freezer(d, labelNote='Freeze the bird raw with the herb-oil rub and the zest (no juice); add the lemon juice at thaw; roast on the cook day.')
    d['tags'] = [x for x in d['tags'] if x != 'friday']
    _renutrition(d, per_portion)

    # ---------------------------------------------------------------- R2-S9 / R2-M9 / R2-S13: library plates
    d = _dish(by, 'dish-lib-main-146')
    _step_text(d, 1, 'Roast on a rack 20–25 min', 'Roast on a rack 20–25 min',
               ar_old='حمّريها 20–25 دقيقة لحد 63 درجة وشرائحها تروح لحد النهاية ونصيبها يرتاح 3 دقايق)؛ نصيبه يتسحب عند 55-57 درجة.',
               ar_new='حمّري على رف في الفرن 220 درجة 20-25 دقيقة، وقلّبي مرة؛ حصتها لحد 63 درجة في أسمك جزء وبعدين تريّح 3 دقايق؛ وحصته تتسحب عند 55-57 درجة.')

    d = _dish(by, 'dish-lib-main-006')
    for l in d['ingredients']:
        if l['name'].startswith('Roast chicken breast'):
            assert l['qty'] == 250
            l['qty'] = 750
    d['splitNote'] = 'Chickpeas 150 g him x2 / 150 g her; chicken breast 500 g him / 250 g her'
    d['safety']['note'] = _sub(d['safety']['note'], 'Protein is light, about 25 g per portion, so the chicken breast add-on keeps him on target.',
                               'The chickpeas alone are light on protein, so the table-standard 750 g chicken breast add-on (500 g him / 250 g her) keeps him on target.', 'lib-006 safety')
    _renutrition(d, per_portion)

    d = _dish(by, 'dish-lib-main-011')
    _step_text(d, 0, 'Simmer the chicken in the stock with onion, allspice, cinnamon, bay and salt for 20 minutes, until a probe reads 74 C.',
               'Reheat the chicken poached on Friday in its broth (onion, allspice, cinnamon, bay) until a probe reads 74 C all through, about 8 minutes.',
               ar_new='سخّني الفراخ المسلوقة يوم الجمعة في مرقها (البصل والبهارات والقرفة وورق الغار) لحد 74 درجة في النص، حوالي 8 دقايق.', minutes=8)

    d = _dish(by, 'dish-lib-main-035')
    _freezer(d, freezable=True)
    _step_text(d, 0, 'Simmer the stock with the onion, carrot, celery, bay, salt and the whole chicken breasts for 18 minutes, until the chicken reads 74 C.',
               'Bring the Friday soup base (stock, onion, carrot, celery, bay and the poached chicken breasts) to a simmer for 8 minutes, until the chicken reads 74 C.',
               ar_new='وصّلي قاعدة الشوربة بتاعة الجمعة (المرق والبصل والجزر والكرفس وورق الغار وصدور الفراخ المسلوقة) للغليان 8 دقايق، لحد ما الفراخ توصل 74 درجة.', minutes=8)
    _step_text(d, 1, 'Strain the broth and discard the vegetables, or keep the carrot diced in the soup.', 'The broth was strained on Friday; keep the diced carrot in the soup.',
               ar_new='المرق اتصفّى يوم الجمعة؛ سيبي الجزر المقطّع مكعبات في الشوربة.')

    d = _dish(by, 'dish-lib-main-022')
    _step_text(d, 0, 'Cook the onions in the oil over medium-low heat 18 minutes until deeply golden. Keep a third aside for the topping.',
               'Warm the onions caramelized on Friday in the oil for 2 minutes. Keep a third aside for the topping.',
               ar_new='سخّن البصل المحمّر يوم الجمعة في الزيت دقيقتين، واحتفظ بثلثه للتزيين.', minutes=2)

    d = _dish(by, 'dish-lib-main-008')
    _freezer(d, freezable=False, labelNote='Spiced lamb mince · cooked on the day; leftovers keep 4 days, reheat steaming hot')

    for did, tmin, step_en, step_old_ar, step_ar, ttitle, ttitle_ar in (
        ('dish-lib-main-043', 245, ('Roast at 160 C for 4 hours covered, then uncover 30 minutes to colour. Meat is tender at 90 C; it must pass 63 C for her.',
                                    'Roast at 175 C for 2.5 hours covered, then uncover 30 minutes to colour. Tender at about 90 C (a fork slides in; if not, give it 20 more minutes); it must pass 63 C for her.'),
         None, 'اشوي على 175 درجة ساعتين ونص مغطى ثم اكشفه 30 دقيقة ليتحمّر. ينضج على 90 درجة تقريباً (الشوكة تدخل بسهولة؛ لو لأ اديه 20 دقيقة كمان)؛ وأقل حد لحصتها 63 درجة.',
         'Slow-roast lamb 3 hours (175 C, covered then uncovered)', 'اشوي الضاني 3 ساعات (175 درجة، مغطى وبعدين مكشوف)'),
        ('dish-lib-main-052', 215, ('Roast at 160 C for 3.5 hours, then uncover for 30 minutes. Tender at about 90 C, never below 63 C for her.',
                                    'Roast at 175 C for 2.5 hours covered, then uncover for 30 minutes. Tender at about 90 C (a fork slides in; if not, give it 20 more minutes), never below 63 C for her.'),
         None, 'اشويه على 175 درجة ساعتين ونص مغطى ثم اكشفه 30 دقيقة. ينضج على 90 درجة تقريباً (الشوكة تدخل بسهولة؛ لو لأ اديه 20 دقيقة كمان) وأقل حد لحصتها 63 درجة.',
         'Roast lamb 3 hours (175 C)', 'اشوي الضاني 3 ساعات (175 درجة)')):
        d = _dish(by, did)
        st = [i for i, s in enumerate(d['steps']) if s['text'].startswith('Roast at 160 C')]
        assert len(st) == 1, did
        _step_text(d, st[0], step_en[0], step_en[1], ar_new=step_ar, minutes=180)
        t = _task(d, 'roast')
        t.update(minutes=180, title=ttitle, titleAr=ttitle_ar)
        d['totalMin'] = tmin

    by['dish-x1']['totalMin'] = 25   # the dinner itself is a reheat; the braise is the Saturday batch

    # ---------------------------------------------------------------- R2-S10: no fixed weekday in a summary the planner can place anywhere
    d = _dish(by, 'dish-a2')
    d['summary'] = _sub(d['summary'], "Keep the trimmings mince (≈300 g) for Wednesday's Adana.", 'Keep the trimmings mince (≈300 g) for the Adana kebab or a kofta breakfast.', 'a2 summary')
    d = _dish(by, 'dish-a6')
    d['summary'] = _sub(d['summary'], "Add Saturday's tenderloin trimmings (≈300 g).", 'The 300 g beef mince is in the ingredient list; the tenderloin trimmings from the steak dinner can replace it.', 'a6 summary')

    # R2-U17: the eggplant fatteh is built on chickpeas (and an egg), not a dairy protein; the yogurt is only the sauce
    d = _dish(by, 'dish-lib-main-007')
    assert d['proteinType'] == 'dairy'
    d['proteinType'] = 'legumes'

    # ---------------------------------------------------------------- R2-S12: sn7 is a light snack, not a protein snack
    d = _dish(by, 'dish-sn7')
    d['summary'] = _sub(d['summary'], 'A 2-minute protein snack:', 'A 2-minute light snack:', 'sn7 summary')

    # ---------------------------------------------------------------- R2-S14: calamari lines carry the Egyptian market name
    for did, old in (('dish-b1', 'Calamari rings'), ('dish-scout-ojingeo-gui', 'Calamari'), ('dish-lib-main-063', 'Calamari')):
        hit = [l for l in _dish(by, did)['ingredients'] if l['name'] == old]
        assert len(hit) == 1, (did, old)
        hit[0]['name'] = old + ' (كاليماري)'

    # ---------------------------------------------------------------- R2-M7: every acid / at-thaw line carries its Arabic name (the app reads nameAr or the ingredient's nameAr)
    def _ar(l):
        e = BY_KEY.get((l.get('ingredientId') or 'ing-')[4:])
        return e['ar'] if e else None
    for c in comps.values():
        for l in c.get('finish') or []:
            if _ar(l):
                l['nameAr'] = _ar(l)
    for d in dishes:
        for l in d['ingredients']:
            if re.search(r'thaw|citrus|At the table', l.get('group') or '', re.I) and _ar(l):
                l['nameAr'] = _ar(l)
    return dishes
