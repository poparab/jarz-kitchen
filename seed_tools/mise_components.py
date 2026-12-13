# -*- coding: utf-8 -*-
"""Weekly mise en place: component patches (existing 59) + new components, per app/CONTRACT_mise.md.

apply(COMPONENTS) is called by build_seed.py after build_static_components() and build_dinners().
All lines use catalog keys (see catalog.py / scout_ingredients.json / mise_ingredients.json).
"""
import re
from catalog import BY_KEY
from lines import mk

CONT = {
    'jar': ('Glass jar with lid', 'برطمان زجاج بغطا'),
    'squeeze': ('Squeeze bottle', 'زجاجة ضغط'),
    'airtight': ('Airtight jar, kept dry', 'برطمان محكم الغلق وناشف'),
    'tub': ('Lidded tub', 'علبة بغطا'),
    'bag': ('Freezer bag, laid flat', 'كيس فريزر متفرد مسطّح'),
    'box': ('Box lined with paper towel', 'علبة مبطّنة بمنديل ورق'),
    'tray': ('Tray, then tub', 'صينية ثم علبة'),
}
# role -> (activeMin, passiveMin, resource, who, container)
ROLE_DEF = {
    'sauce': (8, 0, 'hands', 'either', 'jar'), 'dressing': (5, 0, 'hands', 'either', 'jar'), 'pickle': (10, 30, 'hands', 'her', 'jar'),
    'rub': (3, 0, 'hands', 'either', 'airtight'), 'marinade': (8, 0, 'hands', 'either', 'jar'), 'garnish': (10, 0, 'hands', 'either', 'tub'),
    'crunch': (8, 12, 'oven', 'either', 'airtight'), 'oil': (8, 15, 'burner', 'him', 'jar'), 'base': (15, 45, 'burner', 'him', 'tub'),
    'salad': (5, 0, 'hands', 'either', 'jar'), 'side': (10, 0, 'hands', 'either', 'tub'), 'protein': (10, 60, 'oven', 'him', 'tub'),
}


def LL(spec):
    """'lemon-juice 120; garlic 10 grated; salt; lemon 2pc zest only' -> IngredientLine list."""
    out = []
    for seg in [s.strip() for s in spec.split(';') if s.strip()]:
        t = seg.split(None, 2)
        key = t[0]
        e = BY_KEY[key]
        qty = unit = note = None
        rest = t[1:]
        if rest and re.match(r'^\d', rest[0]):
            m = re.match(r'^(\d+(?:\.\d+)?)([a-z]*)$', rest[0])
            qty = float(m.group(1))
            unit = m.group(2) or e['unit']
            note = rest[1] if len(rest) > 1 else None
        else:
            unit = 'to_taste'
            note = ' '.join(rest) or None
        out.append(mk(e['en'], qty, unit, note, None, key))
    return out


def ST(pairs):
    return [{'text': a, 'textAr': b} for a, b in pairs]


def _sum_yield(ings):
    return sum(l['qty'] for l in ings if l.get('unit') in ('g', 'ml') and l.get('qty') is not None)


def _finish(comp, **kw):
    """Apply the contract keys to a component dict."""
    c = comp
    role = c['role']
    d = ROLE_DEF.get(role, ROLE_DEF['side'])
    act, pas, res, who = kw.get('prep') or d[:4]
    cont = kw.get('cont') or d[4]
    ce, ca = CONT[cont] if isinstance(cont, str) else cont
    c['prep'] = {'activeMin': act, 'passiveMin': pas, 'resource': res, 'who': who,
                 'finishSteps': ST(kw.get('fsteps', [])), 'container': ce, 'containerAr': ca}
    if kw.get('soak'):
        # passiveMin is a soak done the night BEFORE the session (dried beans): no rest row after the hands work,
        # a "night before" task of the session instead (R3-U6)
        assert pas >= 240, (c['id'], pas)
        c['prep']['soakBefore'] = True
    c['freezerDays'] = kw.get('frz') if c['freezable'] else None
    c['yieldUnit'] = kw.get('yu', 'g')
    c['yieldQty'] = kw.get('yld') or round(_sum_yield(c['ingredients']))
    c['finish'] = LL(kw['fin']) if kw.get('fin') else []
    return c


COMPS = None  # set by apply()


def fix(cid, **kw):
    c = COMPS[cid]
    for k_in, k_out in (('role', 'role'), ('name', 'name'), ('ar', 'nameAr'), ('keeps', 'keepsDays'), ('heat', 'heat'), ('notes', 'notes')):
        if k_in in kw:
            c[k_out] = kw[k_in]
    if 'freezable' in kw:
        c['freezable'] = kw['freezable']
    if kw.get('frz') and 'freezable' not in kw:
        c['freezable'] = True
    if 'ings' in kw:
        c['ingredients'] = LL(kw['ings'])
    if 'drop' in kw:  # ingredient ids that leave the component (the acid moves to the dish's at-thaw group)
        gone = [l for l in c['ingredients'] if l.get('ingredientId') in kw['drop']]
        assert len(gone) == len(kw['drop']), (cid, kw['drop'])
        c['ingredients'] = [l for l in c['ingredients'] if l not in gone]
    if 'steps' in kw:
        c['steps'] = ST(kw['steps'])
    _finish(c, **kw)


def new(cid, name, ar, role, keeps, ings, steps, **kw):
    assert cid not in COMPS, cid
    c = dict(id=cid, name=name, nameAr=ar, role=role, ingredients=LL(ings), steps=ST(steps), keepsDays=keeps,
             freezable=bool(kw.get('frz')), heat=kw.get('heat', 0), notes=kw.get('notes'))
    COMPS[cid] = c
    _finish(c, **kw)


def apply(components):
    global COMPS
    COMPS = components
    COMPS.pop('cmp-mast-o-khiar-dinner', None)  # duplicate of cmp-mast-o-khiar (dishes reference the one component)
    existing(); boosters()
    import mise_breakfast
    mise_breakfast.components(new)
    import mise_fixes
    mise_fixes.apply(COMPS)  # audit round 1: shelf lives, notes, Arabic steps
    for c in COMPS.values():
        assert 'prep' in c and 'yieldQty' in c, c['id']
        # the pull list shows only the dressing/base grams of these salads; the veg is listed on its own line
        c['name'] = re.sub(r' dressing \+ (?:veg|cucumber)', ' dressing', c['name']).replace(' + veg)', ')')
    return COMPS


ACID_NAME = re.compile(r'lemon|lime\b|vinegar|orange|pomegranate|citrus', re.I)


def is_acid_line(l):
    """An acid ingredient line (juice or vinegar; zest and wedges for service are not acid-at-thaw)."""
    return bool(ACID_NAME.search(l.get('name') or '')) and 'zest' not in ((l.get('name') or '') + (l.get('note') or '')).lower() and l.get('unit') != 'to_taste'


# =====================================================================  existing components
def existing():
    fix('cmp-tahini-lemon', keeps=5, yld=280, fsteps=[('Loosen with a spoon of ice water if it has set.', 'فكّها بملعقة مية متلجة لو تقلت.')], prep=(6, 0, 'hands', 'either'))
    fix('cmp-chimichurri', name='Chimichurri base (herbs at service)', ar='قاعدة شيميتشوري (الأعشاب وقت التقديم)', keeps=7, heat=2,
        ings='garlic 15 grated; red-pepper-flakes 4; apple-cider-vinegar 45; olive-oil 90; water 20; dried-oregano 2; salt 4',
        steps=[('Grate the garlic into the vinegar and let it sit 5 min.', 'اشرش الثوم في الخل واسيبه 5 دقايق.'),
               ('Stir in the oil, water, chili flakes, dried oregano and salt. Jar it. Keeps 7 days.', 'قلّب معاه الزيت والمية والشطة المجروشة والأوريجانو الناشف والملح. احفظه في برطمان. بيعيش 7 أيام.')],
        fin='parsley 20 finely chopped; oregano-fresh 2 finely chopped',
        fsteps=[('Chop 20 g parsley and 2 g fresh oregano very fine and stir into the base; rest 5 min.', 'قطّع 20 جم بقدونس و2 جم أوريجانو طازة ناعم جداً وقلّبهم في القاعدة واسيبها 5 دقايق.')],
        yld=178, notes='Base without fresh herbs keeps 7 days; the herbs go in at service (they turn dull in vinegar after 2-3 days). Full table use: 40 g base + the finish herbs.')
    fix('cmp-toum', keeps=14, yld=395, prep=(12, 0, 'hands', 'him'), cont='jar',
        steps=[('Blend garlic, salt and a little lemon juice to a paste.', 'اضرب الثوم والملح وشوية ليمون لحد ما يبقى معجون.'),
               ('Stream in the oil very slowly, alternating with lemon juice and ice water, until fluffy white.', 'نزّل الزيت خيط رفيع جداً بالتبادل مع الليمون والمية المتلجة لحد ما يبقى أبيض ورغوي.'),
               ('Jar and refrigerate. Acidified, so it keeps 14 days; always a clean spoon.', 'احفظه في برطمان في التلاجة. بسبب الليمون بيعيش 14 يوم؛ دايماً بمعلقة نضيفة.')])
    fix('cmp-peri-peri-sauce', keeps=14, heat=3, yld=118, cont='squeeze',
        steps=[('Blend the chili, garlic, spices, oil, lemon juice and vinegar smooth.', 'اضرب الشطة والثوم والتوابل والزيت والليمون والخل ناعم.'),
               ('Simmer 5 min on low, cool, bottle. Cooked chili sauce keeps 14 days.', 'سيّحه 5 دقايق على نار هادية، بردّه وعبّيه. صوص الشطة المطبوخ بيعيش 14 يوم.')])
    fix('cmp-aji-verde', name='Aji verde base (cilantro at service)', ar='قاعدة أجي فيردي (الكزبرة وقت التقديم)', keeps=4, heat=2,
        ings='greek-yogurt 120; green-chili 15; garlic 6; parmesan 10; lime-juice 15; olive-oil 10; salt 2',
        steps=[('Blend the yogurt, chili, garlic, parmesan, lime juice and oil smooth. Salt.', 'اضرب الزبادي والشطة الخضرا والثوم والبارميزان وعصير الليمون الأخضر والزيت ناعم. ملّح.'),
               ('Jar; yogurt sauce keeps 4 days (pasteurized yogurt only).', 'احفظه في برطمان؛ صوص الزبادي بيعيش 4 أيام (زبادي مبستر بس).')],
        fin='cilantro 25 finely chopped',
        fsteps=[('Stick-blend or chop 25 g cilantro into the base for 20 seconds until green.', 'اضرب أو قطّع 25 جم كزبرة في القاعدة 20 ثانية لحد ما تخضّر.')], yld=178)
    fix('cmp-mast-o-khiar', name='Cucumber yogurt (mast-o-khiar / cacik / raita)', ar='ماست وخيار (مست أو خيار / جاجيك / رايتا)', keeps=4,
        ings='greek-yogurt 200; garlic 3 grated; salt 2', yld=205,
        steps=[('Stir the grated garlic and salt into the yogurt. Jar. Keeps 4 days (pasteurized yogurt only).', 'قلّب الثوم المبشور والملح في الزبادي. احفظه في برطمان. بيعيش 4 أيام (زبادي مبستر بس).')],
        fin='cucumber 150 grated and squeezed dry; mint 6 chopped; walnuts 15 chopped',
        fsteps=[('Grate the cucumber, squeeze it dry, fold into the yogurt with the mint; walnuts on top (Persian) or a pinch of cumin (raita).', 'اشرش الخيار واعصره كويس وقلّبه مع الزبادي والنعناع؛ العين الجمل فوقه (فارسي) أو رشة كمون (رايتا).')],
        notes='One base, three names: mast-o-khiar (walnuts), cacik (mint, olive oil), raita (cumin). The cucumber goes in at service so the sauce stays thick.')
    fix('cmp-chermoula', name='Chermoula base (herbs at service)', ar='قاعدة شرمولة (الأعشاب وقت التقديم)', keeps=4, frz=90, heat=1, cont='jar',
        ings='garlic 16; cumin 5; sweet-paprika 4; smoked-paprika 2; red-pepper-flakes 2; olive-oil 40; salt 5', yld=74,
        steps=[('Blend the garlic with the oil, spices and salt to a paste; the lemon juice is not in it (lamb: it goes in at thaw; fish: on the cooked fillets at the table). Garlic in oil: fridge 4 days, or freeze flat.', 'اضرب الثوم مع الزيت والتوابل والملح لحد ما يبقى معجون؛ عصير الليمون مش فيه (الضاني: بيتضاف وقت الفك؛ السمك: على الفيليه المطبوخ على السفرة). ثوم في زيت: التلاجة 4 أيام أو فريزر مسطّح.'),
               ('Use it as the marinade; the herbs are added fresh at service.', 'استخدمه كتتبيلة؛ والأعشاب بتتضاف طازة وقت التقديم.')],
        fin='lemon-juice 25; cilantro 30 finely chopped; parsley 30 finely chopped',
        fsteps=[('At thaw (lamb only): add 25 g lemon juice per 74 g of base to the bag, never before it is frozen; fish gets its lemon at the table.', 'وقت الفك (للضاني بس): ضيف 25 جم عصير ليمون لكل 74 جم قاعدة في الكيس، ومش قبل ما يتجمّد؛ والسمك بياخد الليمون على السفرة.'), ('Chop 30 g cilantro and 30 g parsley very fine and stir them into the base (per 74 g of base), for the spoon-over sauce.', 'قطّع 30 جم كزبرة و30 جم بقدونس ناعم جداً وقلّبهم في القاعدة (لكل 74 جم قاعدة) لصوص الفوق.')])
    fix('cmp-smoky-yogurt', keeps=4, yld=95)
    fix('cmp-mint-coriander-chutney', name='Mint-coriander chutney base (herbs at service)', ar='قاعدة شطنية نعناع وكزبرة (الأعشاب وقت التقديم)', keeps=4, heat=2,
        ings='greek-yogurt 100; green-chili 8; garlic 4; ginger 4; lemon-juice 20; cumin 1; salt 2', yld=139,
        steps=[('Blend the yogurt with chili, garlic, ginger, lemon, cumin and salt. Jar; keeps 4 days.', 'اضرب الزبادي مع الشطة والثوم والجنزبيل والليمون والكمون والملح. برطمان؛ بيعيش 4 أيام.')],
        fin='mint 14 chopped; cilantro 18 chopped',
        fsteps=[('Blend or chop the mint and cilantro into the part of the base you are using until bright green.', 'اضرب أو قطّع النعناع والكزبرة في الكمية اللي هتستخدمها من القاعدة لحد ما يخضّر.')])
    fix('cmp-pink-pickled-onions', role='pickle', keeps=21, yld=300, prep=(8, 30, 'hands', 'her'),
        steps=[('Slice the onion paper-thin.', 'قطّع البصل شرايح رفيعة جداً.'), ('Toss with lime juice, salt and honey; ready in 30 min, keeps 21 days.', 'قلّبه مع عصير الليمون الأخضر والملح والعسل؛ بيجهز في نص ساعة ويعيش 21 يوم.')])
    fix('cmp-garlic-herb-butter-coins', keeps=4, frz=90, role='garnish', yld=122, prep=(10, 30, 'hands', 'either'), cont='bag',
        notes='Garlic in butter: fridge 4 days, so the log is frozen the same day and coins are cut from frozen.')
    fix('cmp-shatta', keeps=14, heat=3, yld=75, cont='squeeze')
    fix('cmp-roasted-spiced-chickpeas', role='crunch', keeps=7, yld=380, prep=(5, 20, 'oven', 'either'), cont='airtight')
    for cid, y in (('cmp-zaatar', 36), ('cmp-baharat', 30), ('cmp-shawarma-spice', 30), ('cmp-five-spice', 20), ('cmp-curry-blend', 25)):
        fix(cid, keeps=60, yld=y, cont='airtight', prep=(3, 0, 'hands', 'either'))
    fix('cmp-labneh', keeps=7, yld=520, prep=(5, 1440, 'passive', 'her'), cont='tub')
    fix('cmp-greek-yogurt-from-milk', keeps=7, yld=1000, prep=(10, 480, 'passive', 'her'), cont='tub')
    fix('cmp-ricotta', keeps=5, yld=180, prep=(8, 10, 'burner', 'either'), cont='tub')
    fix('cmp-fresh-tomato-sauce', keeps=5, frz=180, yld=900, prep=(10, 45, 'oven', 'either'), cont='bag')
    fix('cmp-harissa', keeps=4, frz=90, heat=3, yld=150, prep=(10, 20, 'hands', 'either'), cont='jar')
    fix('cmp-pomegranate-molasses', keeps=30, yld=250, yu='ml', prep=(5, 60, 'burner', 'him'), cont='squeeze')
    fix('cmp-garlic-confit', role='oil', keeps=4, frz=60, ings='garlic 150; olive-oil 100', yld=250, prep=(5, 90, 'oven', 'him'), cont='jar',
        steps=[('Cover the peeled garlic with the olive oil in an oven dish.', 'غطّي الثوم المقشر بزيت الزيتون في طبق فرن.'),
               ('Oven 95 °C for 90 min. Cool, jar under the oil. Fridge 4 days only (botulism risk) or freeze in cubes; never room temperature.', 'فرن 95 درجة 90 دقيقة. بردّه وعبّيه تحت الزيت. التلاجة 4 أيام بس (خطر البوتيولزم) أو فريزر مكعبات؛ ما يتسابش برا التلاجة أبداً.')])
    fix('cmp-mixed-pickles', role='pickle', keeps=21, ings='cucumber 300; carrot 150; cauliflower 200; apple-cider-vinegar 240; water 240; salt 30; garlic 15; bay-leaves 1pc', yld=1100,
        prep=(15, 0, 'hands', 'her'), cont='jar')
    fix('cmp-preserved-lemons', role='pickle', keeps=180, yld=6, yu='pc', ings='lemon 6pc; salt 90; lemon-juice 120', prep=(15, 30240, 'passive', 'her'), cont='jar',
        notes='Fermented/salt-cured for 3 weeks, then months in the fridge: the one component outside the quick-pickle bound.')
    fix('cmp-sun-dried-tomatoes', role='garnish', keeps=7, freezable=True, frz=60, ings='tomato 1000; olive-oil 60; thyme 3', yld=170, prep=(10, 420, 'oven', 'him'), cont='jar',
        steps=[('Halve the tomatoes, salt lightly, oven 95 °C for 6-8 h until leathery.', 'نصّف الطماطم وملّحها خفيف، فرن 95 درجة من 6 لـ 8 ساعات لحد ما تبقى جلدية.'),
               ('Pack under the olive oil with thyme. Oil-packed: fridge 7 days, or freeze.', 'عبّيها تحت زيت الزيتون مع الزعتر. في الزيت: التلاجة 7 أيام أو فريزر.')])
    fix('cmp-ful-medames', keeps=4, frz=90, yld=2200, prep=(10, 120, 'burner', 'him'), cont='tub',
        fin='olive-oil 24; lemon-juice 30; cumin 2; parsley 10 chopped',
        fsteps=[('Microwave 2 min, then stir in the olive oil, lemon, cumin and chopped parsley.', 'سخّنه في الميكروويف دقيقتين وقلّب فيه زيت الزيتون والليمون والكمون والبقدونس المفروم.')])
    fix('cmp-chickpeas-batch', keeps=4, frz=90, yld=1100, prep=(5, 90, 'burner', 'him'), cont='tub')
    fix('cmp-roast-chicken', keeps=3, frz=60, yld=1, yu='pc', prep=(10, 65, 'oven', 'him'), cont='tub')
    fix('cmp-poached-chicken-breast', keeps=3, frz=60, yld=4, yu='pc', prep=(5, 20, 'burner', 'him'), cont='tub')
    fix('cmp-bone-broth', keeps=4, frz=90, yld=2000, yu='ml', prep=(10, 600, 'passive', 'him'), cont='tub')
    fix('cmp-hummus', keeps=4, yld=420, prep=(10, 0, 'hands', 'either'), fin='olive-oil 10; smoked-paprika 1',
        fsteps=[('Swirl a spoon of olive oil and a pinch of paprika on top.', 'اعمل دوّامة بملعقة زيت زيتون ورشة بابريكا فوقه.')])
    fix('cmp-tatbeela-rub', keeps=3, yld=150, notes='Fish rub paste (no bran). Garlic and lemon in oil: use within 3 days.')
    # ---- salads: dressing in the session, vegetables cut at service (finish)
    fix('cmp-salata-baladi', name='Salata baladi dressing + veg', ings='lemon-juice 90; olive-oil 60; cumin 3; green-chili 12 finely chopped; salt 5', keeps=7, yld=170,
        steps=[('Whisk the lemon, oil, cumin, chopped green chili and salt. Jar; keeps 7 days.', 'اخفق الليمون والزيت والكمون والشطة الخضرا المفرومة والملح. برطمان؛ بيعيش 7 أيام.')],
        fin='tomato 350 diced; cucumber 300 diced; onion 60 finely chopped; parsley 15 chopped',
        fsteps=[('Dice the tomato, cucumber and onion small, add the parsley, and dress with the dressing amount in your pull list just before serving.', 'قطّع الطماطم والخيار والبصل مكعبات صغيرة وضيف البقدونس وتبّلهم بكمية الصوص اللي في قايمة السحب قبل التقديم على طول.')])
    fix('cmp-ensalada-criolla', ings='apple-cider-vinegar 60; olive-oil 50; dried-oregano 1; salt 3', keeps=7, yld=114,
        steps=[('Whisk vinegar, oil, oregano and salt. Jar; keeps 7 days.', 'اخفق الخل والزيت والأوريجانو والملح. برطمان؛ بيعيش 7 أيام.')],
        fin='tomato 300 sliced; red-onion 40 thinly sliced; parsley 10 chopped',
        fsteps=[('Slice the tomato and onion, toss with the parsley and 25 g of the dressing.', 'قطّع الطماطم والبصل وقلّبهم مع البقدونس و25 جم من الصوص.')])
    fix('cmp-shish-tawook-marinade', keeps=3, frz=60, cont='bag', yld=160, drop=['ing-lemon-juice'],
        steps=[('Whisk everything except the lemon juice; coat the cubed chicken, bag it flat and freeze.', 'اخفق كل حاجة ما عدا عصير الليمون؛ غطّي مكعبات الفراخ وكيّسها مسطّحة وجمّدها.'),
               ('At thaw: add 30 g lemon juice to the bag; the chicken takes the lemon for up to 24 h, never longer.', 'وقت الفك: ضيف 30 جم عصير ليمون للكيس؛ الفراخ تاخد الليمون لحد 24 ساعة، مش أكتر.')])
    fix('cmp-fattoush', name='Fattoush dressing + veg (no bread)', ings='pomegranate-molasses 24; lemon-juice 60; olive-oil 90; sumac 9; salt 4', keeps=7, yld=187,
        steps=[('Whisk molasses, lemon, oil, sumac and salt. Jar; keeps 7 days.', 'اخفق الدبس والليمون والزيت والسماق والملح. برطمان؛ بيعيش 7 أيام.')],
        fin='romaine 250 torn; tomato 250 diced; cucumber 250 diced; radish 80 sliced; parsley 15 chopped; mint 10 chopped; pumpkin-seeds 20 toasted',
        fsteps=[('Toss the cut veg and herbs with the dressing amount in your pull list; add the toasted pumpkin seeds at the last second for crunch.', 'قلّب الخضار المقطعة والأعشاب بكمية الصوص اللي في قايمة السحب؛ وضيف لب القرع المحمّص في آخر لحظة للقرمشة.')])
    fix('cmp-peri-peri-paste', ings='red-chili 20; garlic 17; smoked-paprika 5; sweet-paprika 3; dried-oregano 2; black-pepper 1; olive-oil 20; salt 6', keeps=4, frz=90, heat=3, yld=74,
        steps=[('Blend into a paste (no acid). It goes on the chicken and freezes flat; garlic in oil, so 4 days in the fridge.', 'اضرب الكل معجون (من غير حمض). بيتحط على الفراخ ويتجمّد مسطّح؛ ثوم في زيت يعني 4 أيام في التلاجة.'),
               ('Add the lemon juice to the bag at thaw.', 'ضيف عصير الليمون للكيس وقت الفك.')], cont='bag',
        notes='Marinade half of the peri-peri pair; the side sauce is cmp-peri-peri-sauce.')
    fix('cmp-salada-mista', ings='apple-cider-vinegar 45; olive-oil 30; dried-oregano 3; salt 4', keeps=7, yld=82,
        steps=[('Whisk vinegar, oil, oregano and salt. Jar; keeps 7 days.', 'اخفق الخل والزيت والأوريجانو والملح. برطمان؛ بيعيش 7 أيام.')],
        fin='romaine 200 chopped; tomato 250 wedges; cucumber 200 sliced; bell-pepper 100 sliced; red-onion 40 thin; olives-black 30',
        fsteps=[('Chop the veg and dress with the dressing amount in your pull list at the table.', 'قطّع الخضار وتبّلها بكمية الصوص اللي في قايمة السحب على السفرة.')])
    fix('cmp-ezme', name='Ezme dressing + veg', ings='pomegranate-molasses 36; lemon-juice 45; olive-oil 30; red-pepper-flakes 3; sumac 6; green-chili 10 finely chopped; salt 4', keeps=7, heat=2, yld=134,
        steps=[('Whisk molasses, lemon, oil, flakes, sumac, chopped chili and salt. Jar; keeps 7 days.', 'اخفق الدبس والليمون والزيت والشطة المجروشة والسماق والشطة المفرومة والملح. برطمان؛ بيعيش 7 أيام.')],
        fin='tomato 300 finely diced; bell-pepper 120 finely diced; onion 50 finely chopped; parsley 15 chopped; mint 5 chopped',
        fsteps=[('Dice the tomato very fine and drain it 5 min, toss with the veg and herbs and 45 g of the dressing.', 'قطّع الطماطم ناعم جداً وصفّيها 5 دقايق، وقلّبها مع الخضار والأعشاب و45 جم من الصوص.')])
    fix('cmp-sumac-onions', role='pickle', keeps=10, ings='red-onion 150; sumac 4; lemon-juice 30; salt 2', yld=186,
        steps=[('Slice the onion paper-thin and massage with sumac, lemon and salt. Jar; keeps 10 days.', 'قطّع البصل شرايح رفيعة جداً ودلّكه بالسماق والليمون والملح. برطمان؛ بيعيش 10 أيام.')],
        fin='parsley 10 chopped', fsteps=[('Fold in the chopped parsley just before serving.', 'قلّب البقدونس المفروم قبل التقديم على طول.')], prep=(6, 20, 'hands', 'her'))
    fix('cmp-garlic-yogurt', keeps=4, yld=153,
        fin='lemon-juice 10', fsteps=[('Squeeze a little lemon over the top just before serving.', 'اعصر شوية ليمون فوقه قبل التقديم.')])
    fix('cmp-brasa-marinade', keeps=4, frz=60, yld=76, cont='bag', notes='Garlic in oil, no acid: 4 days fridge or freeze flat; add 30 g lime juice at thaw.')
    fix('cmp-kababgy-lamb-marinade', keeps=2, yld=155)
    fix('cmp-baba-ghanoug', keeps=2, yld=640, prep=(5, 20, 'oven', 'either'), notes='Roasted eggplant dip; short life, make it Friday for Saturday chef\'s night.')
    fix('cmp-alexandrian-soup-base', keeps=4, frz=90, yld=2000, yu='ml', prep=(20, 25, 'burner', 'him'), cont='tub')
    fix('cmp-joojeh-marinade', keeps=3, frz=60, cont='bag', yld=201, drop=['ing-lemon-juice'],
        steps=[('Bloom the saffron in hot water.', 'فتّح الزعفران في مية سخنة.'),
               ('Mix with the rest (no lemon juice); coat the cubed chicken, bag it flat and freeze.', 'اخلطه مع الباقي (من غير عصير ليمون)؛ غطّي مكعبات الفراخ وكيّسها مسطّحة وجمّدها.'),
               ('At thaw: add 30 g lemon juice to the bag; the chicken takes the lemon for up to 24 h, never longer.', 'وقت الفك: ضيف 30 جم عصير ليمون للكيس؛ الفراخ تاخد الليمون لحد 24 ساعة، مش أكتر.')],
        notes='Frozen flat on the raw chicken; the 30 g lemon juice goes in at thaw, up to 24 h in the lemon, never longer.')
    fix('cmp-bulgogi-marinade', keeps=3, frz=60, yld=269, cont='bag')
    fix('cmp-cucumber-quick-kimchi', name='Cucumber quick-kimchi dressing + cucumber', ings='rice-vinegar 60; garlic 15 grated; red-pepper-flakes 6; sesame-oil 9; sesame-seeds 6', keeps=7, heat=2, yld=96,
        steps=[('Stir vinegar, grated garlic, chili flakes, sesame oil and seeds. Jar; keeps 7 days.', 'قلّب الخل والثوم المبشور والشطة المجروشة وزيت السمسم والسمسم. برطمان؛ بيعيش 7 أيام.')],
        fin='cucumber 400 salted and drained',
        fsteps=[('Drain the salted cucumber (cut and salted 10 min earlier) and toss with the dressing amount in your pull list.', 'صفّي الخيار المملّح (اللي اتقطّع واتملّح من 10 دقايق) وقلّبه بكمية الصوص اللي في قايمة السحب.')])
    fix('cmp-bulgogi-wrap-sauce', keeps=5, yld=41, cont='squeeze', heat=2)
    fix('cmp-tandoori-marinade', keeps=3, frz=60, yld=220, cont='bag')
    fix('cmp-kachumber', ings='lemon-juice 80; cumin 2; salt 4; green-chili 10 finely chopped', keeps=7, yld=96,
        steps=[('Stir lemon juice, toasted cumin, chopped chili and salt. Jar; keeps 7 days.', 'قلّب الليمون والكمون المحمّص والشطة المفرومة والملح. برطمان؛ بيعيش 7 أيام.')],
        fin='cucumber 300 diced; tomato 300 diced; red-onion 60 diced; cilantro 10 chopped',
        fsteps=[('Dice everything small and toss with the dressing amount in your pull list.', 'قطّع كل حاجة مكعبات صغيرة وقلّبها بكمية الصوص اللي في قايمة السحب.')])
    fix('cmp-tare', keeps=14, yld=80, cont='squeeze', prep=(10, 5, 'burner', 'him'))
    fix('cmp-sunomono', name='Sunomono dressing + cucumber', ings='rice-vinegar 100; stevia 1; sesame-seeds 15; salt 3', keeps=14, yld=119,
        steps=[('Stir vinegar, stevia, sesame and salt. Jar; keeps 14 days.', 'قلّب الخل والستيفيا والسمسم والملح. برطمان؛ بيعيش 14 يوم.')],
        fin='cucumber 400 paper-thin salted and drained',
        fsteps=[('Drain the salted cucumber (sliced and salted 10 min earlier) and dress with 30 g.', 'صفّي الخيار المملّح (اللي اتقطّع واتملّح من 10 دقايق) وتبّله بـ 30 جم.')])
    fix('cmp-sesame-spinach', name='Sesame dressing for spinach', role='dressing', ings='tahini 45; soy-sauce 18; rice-vinegar 15', keeps=5, yld=78, cont='squeeze',
        steps=[('Whisk tahini, soy sauce and rice vinegar with a spoon of water. Jar; keeps 5 days.', 'اخفق الطحينة والصويا صوص وخل الأرز مع معلقة مية. برطمان؛ بيعيش 5 أيام.')],
        fin='spinach 300 wilted', fsteps=[('Wilt the spinach 1 min in a dry pan, squeeze, toss with the dressing amount in your pull list.', 'ذبّل السبانخ دقيقة في مقلاة ناشفة واعصرها وقلّبها بكمية الصوص اللي في قايمة السحب.')])
    fix('cmp-pulled-beef-rub', ings='salt 15; black-pepper 3; cumin 6; smoked-paprika 10; dried-oregano 4; cinnamon 1; cayenne 3', keeps=60, yld=42, cont='airtight', prep=(3, 0, 'hands', 'either'),
        steps=[('Mix the spices and salt; keep dry in a jar (60 days). The beef goes in the dish, not in the jar.', 'اخلط التوابل والملح؛ احفظها ناشفة في برطمان (60 يوم). اللحمة في الطبق مش في البرطمان.')])
    fix('cmp-pico-de-gallo', name='Pico de gallo (lime-chili base + veg)', ings='lime-juice 100; green-chili 20 finely chopped; salt 6', keeps=7, heat=2, yld=126,
        steps=[('Stir lime juice, finely chopped chili and salt. Jar; keeps 7 days.', 'قلّب عصير الليمون الأخضر والشطة المفرومة ناعم والملح. برطمان؛ بيعيش 7 أيام.')],
        fin='tomato 350 diced; red-onion 80 diced; cilantro 20 chopped',
        fsteps=[('Dice the tomato and onion, add the cilantro and 35 g of the lime-chili base; salt at the table.', 'قطّع الطماطم والبصل وضيف الكزبرة و35 جم من قاعدة الليمون والشطة؛ الملح على السفرة.')])
    # anything not touched yet: contract defaults
    for c in COMPS.values():
        if 'prep' not in c:
            raise AssertionError('component not patched: ' + c['id'])


# =====================================================================  new freshness boosters and dish-specific bases
def boosters():
    new('cmp-lemon-vinaigrette', 'Lemon vinaigrette (garlic at service)', 'فينيجريت ليمون (الثوم وقت التقديم)', 'dressing', 7,
        'lemon-juice 120; olive-oil 150; dijon 10; honey 6; black-pepper 1; salt 4',
        [('Whisk the lemon juice with the mustard, honey, pepper and salt, then the oil in a thin stream.', 'اخفق الليمون مع الدجون والعسل والفلفل والملح وبعدين الزيت خيط رفيع.'),
         ('Jar. Keeps 7 days without the garlic.', 'برطمان. بيعيش 7 أيام من غير الثوم.')],
        fin='garlic 3 grated', fsteps=[('Grate a small clove of garlic per 20 g of dressing (about 1 g per 10 g) into the dressing amount in your pull list and stir.', 'اشرش فص ثوم صغير لكل 20 جم صوص (حوالي 1 جم لكل 10 جم) في كمية الصوص اللي في قايمة السحب وقلّب.')], prep=(5, 0, 'hands', 'either'))
    new('cmp-sumac-lemon-dressing', 'Sumac-lemon dressing', 'صوص سماق وليمون', 'dressing', 7,
        'lemon-juice 100; olive-oil 120; sumac 12; honey 4; salt 4', [('Whisk everything; the sumac settles, shake before use.', 'اخفق كل حاجة؛ السماق بيرسب، رجّ قبل الاستخدام.'), ('Jar; keeps 7 days.', 'برطمان؛ بيعيش 7 أيام.')])
    new('cmp-pomegranate-dressing', 'Pomegranate-molasses dressing', 'صوص دبس الرمان', 'dressing', 7,
        'pomegranate-molasses 60; lemon-juice 60; olive-oil 120; sumac 4; red-pepper-flakes 1; salt 4', [('Whisk molasses, lemon, sumac, flakes and salt, then the oil.', 'اخفق الدبس والليمون والسماق والشطة والملح وبعدين الزيت.'), ('Jar; keeps 7 days.', 'برطمان؛ بيعيش 7 أيام.')])
    new('cmp-lime-chili-dressing', 'Lime-chili dressing', 'صوص ليمون أخضر وشطة', 'dressing', 7,
        'lime-juice 100; olive-oil 100; green-chili 15 finely chopped; honey 5; cumin 1; salt 5', [('Whisk lime juice, honey, cumin and salt; add the oil and the chopped chili.', 'اخفق الليمون الأخضر والعسل والكمون والملح؛ وضيف الزيت والشطة المفرومة.'), ('Jar; keeps 7 days.', 'برطمان؛ بيعيش 7 أيام.')], heat=1)
    new('cmp-herb-oil', 'Herb oil', 'زيت أعشاب', 'oil', 4,
        'parsley 60; cilantro 30; olive-oil 200; salt 3',
        [('Blanch the herbs 10 seconds, shock in ice water, squeeze very dry.', 'سلّق الأعشاب 10 ثواني وحطها في مية متلجة واعصرها ناشفة جداً.'),
         ('Blend with the oil and salt 1 min, strain through a fine sieve. Fridge 4 days only (herbs in oil), or freeze in cubes.', 'اضربها مع الزيت والملح دقيقة وصفّيها بمصفاة ناعمة. التلاجة 4 أيام بس (أعشاب في زيت) أو فريزر مكعبات.')],
        frz=60, prep=(12, 5, 'burner', 'him'), cont='squeeze', notes='Drizzle on grilled fish, soups and steak for a bright green finish.')
    new('cmp-gremolata', 'Gremolata (zest-garlic base, parsley at service)', 'جريمولاتا (قاعدة الليمون والثوم والبقدونس وقت التقديم)', 'garnish', 3,
        'lemon 2pc zest only; garlic 12 grated; olive-oil 25; salt 2',
        [('Zest the lemons with a microplane, mix with the grated garlic, oil and salt. Keeps 3 days.', 'بشّر قشر الليمون ناعم واخلطه مع الثوم المبشور والزيت والملح. بيعيش 3 أيام.')],
        fin='parsley 30 finely chopped', fsteps=[('Chop 30 g parsley very fine and fold into the base; spoon over grilled meat or fish.', 'قطّع 30 جم بقدونس ناعم جداً وقلّبه في القاعدة؛ واحطها على اللحمة أو السمك المشوي.')], prep=(8, 0, 'hands', 'her'))
    new('cmp-zhoug-base', 'Zhoug base (herbs at service)', 'قاعدة زحاوق (الأعشاب وقت التقديم)', 'sauce', 4,
        'green-chili 60; garlic 20; cumin 3; coriander-ground 3; cardamom 1; olive-oil 80; salt 4',
        [('Blend the chilies, garlic, spices, oil and salt to a coarse paste; the lemon juice goes in at thaw. Garlic in oil: fridge 4 days or freeze.', 'اضرب الشطة والثوم والتوابل والزيت والملح معجون خشن؛ عصير الليمون بيتضاف وقت الفك. ثوم في زيت: التلاجة 4 أيام أو فريزر.')],
        fin='lemon-juice 40; cilantro 40; parsley 20', fsteps=[('At thaw: add 40 g lemon juice per 171 g of base, never before it is frozen.', 'وقت الفك: ضيف 40 جم عصير ليمون لكل 171 جم قاعدة، ومش قبل ما يتجمّد.'), ('Blitz the cilantro and parsley into the part of the base you are using for 20 seconds.', 'اضرب الكزبرة والبقدونس في الكمية اللي هتستخدمها من القاعدة 20 ثانية.')],
        heat=3, frz=60, prep=(10, 0, 'hands', 'either'), notes='Yemeni-Israeli green chili sauce; very hot, a teaspoon is enough per plate.')
    new('cmp-green-tahini', 'Green tahini (herbs at service)', 'طحينة خضرا (الأعشاب وقت التقديم)', 'sauce', 5,
        'tahini 120; lemon-juice 60; garlic 5; water 100; salt 3',
        [('Whisk the tahini with lemon and garlic (it seizes), then ice water until pale and pourable. Keeps 5 days.', 'اخفق الطحينة مع الليمون والثوم (هتتشد) وبعدين مية متلجة لحد ما تبقى فاتحة وسايحة. بتعيش 5 أيام.')],
        fin='parsley 25; cilantro 15', fsteps=[('Stick-blend the parsley and cilantro into the part of the tahini sauce you are using for 20 seconds.', 'اضرب البقدونس والكزبرة في الكمية اللي هتستخدمها من الطحينة 20 ثانية.')])
    new('cmp-dukkah', 'Dukkah', 'دقة', 'crunch', 30,
        'hazelnuts 60; sesame-seeds 40; coriander-seeds 20; cumin 10; black-pepper 2; salt 4',
        [('Toast the hazelnuts, sesame and coriander seeds separately in the oven at 170 °C for 8 min.', 'حمّص البندق والسمسم وحب الكزبرة كل واحد لوحده في الفرن على 170 درجة 8 دقايق.'),
         ('Pulse coarse with the cumin, pepper and salt (do not make a paste). Airtight, 30 days; freezer 90.', 'اجرش خشن مع الكمون والفلفل والملح (مش معجون). محكم الغلق 30 يوم؛ فريزر 90.')],
        frz=90, prep=(8, 12, 'oven', 'either'), notes='Egyptian nut-and-spice crunch for eggs, labneh, grilled chicken or fish: a spoon on top at service.')
    new('cmp-crispy-garlic-chips', 'Crispy garlic chips', 'ثوم مقرمش', 'crunch', 5,
        'garlic 100 sliced thin; olive-oil 60 for frying, most stays in the pan',
        [('Slice the garlic paper-thin, fry in the oil on low until pale gold (3-4 min), lift out onto paper.', 'قطّع الثوم شرايح رفيعة جداً وحمّره في الزيت على نار هادية لحد ما يبقى دهبي فاتح (3 لـ 4 دقايق) وارفعه على ورق مطبخ.'),
         ('Salt, cool fully, store dry. Do not keep the garlic oil: use it the same day or discard.', 'ملّحه وسيبه يبرد خالص واحفظه ناشف. ما تحتفظش بزيت الثوم: استخدمه نفس اليوم أو ارميه.')],
        prep=(10, 5, 'burner', 'him'), yld=40, notes='Dry and drained; the frying oil is not part of the component (garlic in oil would be a 4-day item).')
    new('cmp-crispy-onions', 'Crispy onions', 'بصل مقرمش', 'crunch', 7,
        'onion 300 sliced thin; olive-oil 25; salt 3',
        [('Slice the onion very thin, toss with the oil and salt.', 'قطّع البصل رفيع جداً وقلّبه بالزيت والملح.'),
         ('Air fryer 170 °C, 14-16 min, shaking every 4 min until deep gold. Cool on paper, store dry.', 'قلاية هوائية 170 درجة من 14 لـ 16 دقيقة مع رج كل 4 دقايق لحد ما يبقى دهبي غامق. بردّه على ورق وخزّنه ناشف.')],
        prep=(6, 16, 'oven', 'either'), yld=70, notes='Stands in for fried shallots (shallots are not in the pantry).')
    new('cmp-seed-crunch', 'Toasted seed crunch', 'مقرمشات بذور محمّصة', 'crunch', 21,
        'pumpkin-seeds 60; sunflower-seeds 40; sesame-seeds 20; sumac 3; smoked-paprika 2; olive-oil 5; salt 3',
        [('Toss the seeds with the oil, sumac, paprika and salt.', 'قلّب البذور مع الزيت والسماق والبابريكا والملح.'), ('Dry pan or oven 170 °C 8 min, stirring, until popping and golden. Cool, jar; 21 days.', 'مقلاة ناشفة أو فرن 170 درجة 8 دقايق مع التقليب لحد ما تفرقع وتدهّب. بردها واحفظها؛ 21 يوم.')],
        prep=(5, 10, 'oven', 'either'), yld=133)
    new('cmp-pickled-chilies', 'Quick-pickled chilies', 'شطة خضرا مخللة سريعة', 'pickle', 21,
        'green-chili 200 sliced; apple-cider-vinegar 150; water 100; salt 10; honey 5; garlic 5',
        [('Slice the chilies into rings (gloves), pack in a jar with the garlic.', 'قطّع الشطة حلقات (بجوانتي) وحطها في برطمان مع الثوم.'), ('Warm vinegar, water, salt and honey until dissolved, pour over, cool. Ready in 1 h; 21 days.', 'سخّن الخل والمية والملح والعسل لحد ما يدوبوا وصبّهم فوقها وسيبهم يبردوا. جاهزة بعد ساعة؛ 21 يوم.')],
        heat=2, prep=(10, 60, 'hands', 'her'), yld=450, notes='Bold heat for tacos, kebabs and eggs.')
    new('cmp-pickled-turnips', 'Pink pickled turnips (mekhaleel lift)', 'مخلل لفت بالشمندر', 'pickle', 21,
        'turnip 500 sticks; beetroot 80 sliced; apple-cider-vinegar 200; water 300; salt 25; garlic 10',
        [('Cut the turnip into sticks, pack in a jar with the beet slices and garlic.', 'قطّع اللفت أصابع وحطه في برطمان مع شرايح الشمندر والثوم.'),
         ('Dissolve the salt in warm water, add vinegar, pour over. Ready in 3-5 days (the beet turns it pink); keeps 21 days.', 'دوّب الملح في مية دافية وضيف الخل وصبّهم فوقه. بيجهز في 3 لـ 5 أيام (الشمندر بيلوّنه وردي)؛ بيعيش 21 يوم.')],
        prep=(12, 4320, 'hands', 'her'), yld=1050, notes='Takes the place of pickled red cabbage (no cabbage in this house).')
    new('cmp-preserved-lemon-salsa', 'Preserved-lemon salsa (herbs at service)', 'سالسا ليمون مخلل (الأعشاب وقت التقديم)', 'sauce', 7,
        'preserved-lemon 40 rind only, finely diced; olive-oil 60; garlic 4 grated; red-chili 8 chopped; cumin 1',
        [('Rinse the preserved lemon, discard the pulp, dice the rind very fine and mix with the oil, garlic, chili and cumin. Keeps 7 days.', 'اغسل الليمون المخلل وارمي اللب وقطّع القشرة ناعم جداً واخلطها مع الزيت والثوم والشطة والكمون. بيعيش 7 أيام.')],
        fin='parsley 20 chopped; mint 5 chopped', fsteps=[('Fold in 20 g parsley and 5 g mint; spoon over fish or lamb.', 'قلّب 20 جم بقدونس و5 جم نعناع؛ واحطها على السمك أو الضاني.')], prep=(8, 0, 'hands', 'either'))
    new('cmp-harissa-yogurt', 'Harissa yogurt', 'زبادي بالهريسة', 'sauce', 4,
        'greek-yogurt 200; harissa 40; lemon-juice 15; salt 1', [('Fold the harissa, lemon and salt into the yogurt; do not whisk. Keeps 4 days (pasteurized yogurt).', 'قلّب الهريسة والليمون والملح في الزبادي؛ من غير خفق. بيعيش 4 أيام (زبادي مبستر).')],
        heat=2, prep=(4, 0, 'hands', 'either'))
    new('cmp-chili-garlic-crisp-oil', 'Chili-garlic crisp oil', 'زيت شطة وثوم مقرمش', 'oil', 4,
        'olive-oil 150; garlic 30 sliced thin; red-pepper-flakes 15; sesame-seeds 10; salt 3',
        [('Warm the oil with the sliced garlic on low until the garlic is pale gold (4 min).', 'سخّن الزيت مع الثوم المقطع على نار هادية لحد ما الثوم يبقى دهبي فاتح (4 دقايق).'),
         ('Pour over the flakes, sesame and salt in a heatproof jar; it sizzles. Fridge 4 days (garlic in oil) or freeze.', 'صبّه على الشطة المجروشة والسمسم والملح في برطمان يستحمل الحرارة؛ هيزّ. التلاجة 4 أيام (ثوم في زيت) أو فريزر.')],
        heat=3, frz=60, prep=(8, 10, 'burner', 'him'), cont='jar', notes='A spoon over eggs, noodles-style veg, grilled fish or labneh.')
    new('cmp-kebab-spice', 'Kebab spice', 'بهارات كباب', 'rub', 60,
        'sweet-paprika 15; cumin 8; coriander-ground 8; allspice 4; sumac 8; black-pepper 5; cinnamon 2; nutmeg 1', [('Mix and store airtight; 60 days. About 12 g per 750 g of mince.', 'اخلط واحفظ في برطمان محكم؛ 60 يوم. حوالي 12 جم لكل 750 جم لحمة مفرومة.')], yld=51, notes='Shared by the kofta and kebab dishes.')
    new('cmp-tandoori-dry-mix', 'Tandoori dry mix', 'بهارات تندوري ناشفة', 'rub', 60,
        'sweet-paprika 20; cayenne 5; cumin 10; coriander-ground 8; turmeric 5; ground-ginger 6; cinnamon 2; cardamom 2; cloves 1; black-pepper 4',
        [('Mix and store airtight; 60 days. 14 g per 750 g of protein, with yogurt and garlic added at the marinade.', 'اخلط واحفظ في برطمان محكم؛ 60 يوم. 14 جم لكل 750 جم بروتين، مع الزبادي والثوم وقت التتبيل.')], heat=2, yld=63)
    new('cmp-saffron-butter', 'Saffron butter', 'زبدة بالزعفران', 'sauce', 7,
        'butter 100; saffron 0.5 bloomed in 1 tbsp hot water; lemon-juice 10; salt 1', [('Bloom the saffron in the hot water 10 min, whisk into the soft butter with lemon and salt.', 'نقّع الزعفران في المية السخنة 10 دقايق واخفقه في الزبدة الطرية مع الليمون والملح.'), ('Roll into a log; fridge 7 days or freeze coins. Melt to baste kebabs.', 'لفّها زي الأسطوانة؛ التلاجة 7 أيام أو فريزر قطع. دوّبها للدهان على الكباب.')],
        frz=90, prep=(8, 10, 'hands', 'either'), cont='bag')
    new('cmp-nam-jim-jaew', 'Nam jim jaew (onion and herbs at service)', 'صوص نام جيم جاو (البصل والأعشاب وقت التقديم)', 'dressing', 7,
        'lime-juice 40; fish-sauce 25; red-pepper-flakes 8; pomegranate-molasses 10; erythritol 3', [('Stir lime juice, fish sauce, flakes, molasses and erythritol until dissolved. Keeps 7 days.', 'قلّب الليمون الأخضر وصوص السمك والشطة والدبس والإريثريتول لحد ما يدوبوا. بيعيش 7 أيام.')],
        fin='red-onion 40 thinly sliced; mint 10; cilantro 10', fsteps=[('Fold the sliced onion, mint and cilantro into the dressing at service.', 'قلّب البصل المقطع والنعناع والكزبرة في الصوص وقت التقديم.')], heat=3, prep=(5, 0, 'hands', 'either'))
    new('cmp-lemon-garlic-marinade', 'Lemon-garlic yogurt marinade', 'تتبيلة زبادي بالليمون والثوم', 'marinade', 3,
        'greek-yogurt 100; garlic 24; olive-oil 25; black-pepper 2; salt 8',
        [('Whisk everything except the lemon juice; coat the chicken, bag it flat and freeze. Base keeps 3 days.', 'اخفق كل حاجة ما عدا عصير الليمون؛ غطّي الفراخ وكيّسها مسطّحة وجمّدها. القاعدة بتعيش 3 أيام.'),
         ('At thaw: add 40 g lemon juice to the bag; the chicken takes the lemon for up to 24 h, never longer.', 'وقت الفك: ضيف 40 جم عصير ليمون للكيس؛ الفراخ تاخد الليمون لحد 24 ساعة، مش أكتر.')],
        frz=60, cont='bag', yld=159, notes='Frozen flat on the raw chicken; the 40 g lemon juice goes in at thaw, up to 24 h in the lemon, never longer.')
    new('cmp-red-pepper-marinade', 'Red-pepper and harissa marinade', 'تتبيلة فلفل أحمر وهريسة', 'marinade', 4,
        'tomato-paste 30; harissa 18; red-pepper-flakes 6; sweet-paprika 6; smoked-paprika 5; garlic 16; cumin 3; olive-oil 28; salt 8',
        [('Mix everything except the vinegar to a thick paste; it coats chicken thighs or beef cubes (Turkish tavuk sis, Peruvian anticuchos). Garlic in oil: 4 days in the fridge, or freeze it flat on the meat and add the vinegar at thaw.', 'اخلط كل حاجة ما عدا الخل معجون تقيل؛ بيتحط على الفراخ أو مكعبات اللحمة (تافوك شيش تركي، أنتيكوتشو بيرو). ثوم في زيت: بيعيش 4 أيام في التلاجة، أو جمّده مسطّح على اللحمة وضيف الخل وقت الفك.')],
        heat=3, frz=60, cont='bag', yld=120, fin='apple-cider-vinegar 15',
        fsteps=[('At thaw: add 15 g cider vinegar per 120 g of paste to the bag, never before it is frozen.', 'وقت الفك: ضيف 15 جم خل تفاح لكل 120 جم معجون في الكيس، ومش قبل ما يتجمّد.')])
    new('cmp-citrus-asada-marinade', 'Citrus asada marinade', 'تتبيلة أسادا بالحمضيات', 'marinade', 3,
        'garlic 18; smoked-paprika 7; red-pepper-flakes 6; dried-oregano 2; cinnamon 1; allspice 1.5; olive-oil 25; salt 8',
        [('Whisk the spices, garlic, oil and salt to a paste; the orange, lime and vinegar go in at thaw. Chicken thighs stay in the citrus up to 24 h, never longer. Base keeps 3 days.', 'اخفق التوابل والثوم والزيت والملح معجون؛ البرتقال والليمون الأخضر والخل بيتضافوا وقت الفك. الفراخ تفضل في الحمضيات لحد 24 ساعة، مش أكتر. القاعدة بتعيش 3 أيام.')],
        heat=2, frz=60, cont='bag', yld=69, yu='g', fin='orange-juice 50; lime-juice 30; apple-cider-vinegar 15',
        fsteps=[('At thaw: add 50 ml orange juice, 30 g lime juice and 15 g cider vinegar per 69 g of base to the bag, never before it is frozen.', 'وقت الفك: ضيف 50 مل عصير برتقال و30 جم عصير ليمون أخضر و15 جم خل تفاح لكل 69 جم قاعدة في الكيس، ومش قبل ما يتجمّد.')])
    new('cmp-citrus-steak-marinade', 'Citrus asada steak paste', 'معجون أسادا للستيك (الحمضيات بعدين)', 'marinade', 3,
        'garlic 18; smoked-paprika 7; red-pepper-flakes 6; dried-oregano 2; cinnamon 1; allspice 1.5; olive-oil 25; salt 8',
        [('Whisk the spices, garlic, oil and salt to a paste; it freezes flat on the steaks. Base keeps 3 days.', 'اخفق التوابل والثوم والزيت والملح معجون؛ بيتجمّد مسطّح على الستيك. القاعدة بتعيش 3 أيام.'),
         ('On the cook day, 2-4 h before cooking, add 50 ml orange juice, 30 g lime juice and 15 g cider vinegar per 69 g of paste to the steaks; longer and the citrus turns the beef mushy.', 'يوم الطبخ، قبل الطبخ من ساعتين لـ 4 ساعات، ضيف 50 مل عصير برتقال و30 جم عصير ليمون أخضر و15 جم خل تفاح لكل 69 جم معجون على الستيك؛ أكتر من كده والحمض بيفرّم اللحمة.')],
        heat=2, frz=60, cont='bag', yld=69, notes='Steak only: the citrus goes on 2-4 h before cooking (cook-day afternoon), never at thaw.')
    new('cmp-gai-yang-marinade', 'Gai yang marinade', 'تتبيلة جاي يانج', 'marinade', 3,
        'garlic 25; ginger 15; cilantro 30; fish-sauce 25; soy-sauce-dark 10; black-pepper 3; coriander-ground 3; avocado-oil 20; erythritol 3',
        [('Blend everything except the lime juice to a green paste; the lime goes in at thaw. Chicken thighs 4-24 h. Base keeps 3 days (fresh cilantro).', 'اضرب كل حاجة ما عدا الليمون الأخضر معجون أخضر؛ الليمون بيتضاف وقت الفك. فخاد الفراخ من 4 لـ 24 ساعة. القاعدة بتعيش 3 أيام (كزبرة طازة).')],
        heat=1, frz=60, cont='bag', yld=134, fin='lime-juice 30',
        fsteps=[('At thaw: add 30 g lime juice per 134 g of paste to the bag, never before it is frozen.', 'وقت الفك: ضيف 30 جم عصير ليمون أخضر لكل 134 جم معجون في الكيس، ومش قبل ما يتجمّد.')])
    new('cmp-crying-tiger-marinade', 'Soy-pepper steak marinade', 'تتبيلة صويا وفلفل للستيك', 'marinade', 4,
        'black-pepper 4; garlic 15; soy-sauce 25; soy-sauce-dark 10; avocado-oil 15', [('Mix. Garlic in oil and soy: 4 days in the fridge, or freeze flat.', 'اخلط. ثوم في زيت وصويا: 4 أيام في التلاجة أو جمّده مسطّح.')],
        frz=60, cont='bag', yld=69)
    new('cmp-pomegranate-marinade', 'Pomegranate-onion marinade', 'تتبيلة رمان وبصل', 'marinade', 3,
        'onion 100 grated; garlic 15; sweet-paprika 6; sumac 4; olive-oil 25; black-pepper 2; salt 8', [('Mix the grated onion, spices, oil and salt; the pomegranate juice goes in at thaw. Chicken marinates 6-24 h. Base keeps 3 days.', 'اخلط البصل المبشور والتوابل والزيت والملح؛ عصير الرمان بيتضاف وقت الفك. الفراخ بتتتبّل من 6 لـ 24 ساعة. القاعدة بتعيش 3 أيام.')],
        frz=60, cont='bag', yld=160, fin='pomegranate-juice 100',
        fsteps=[('At thaw: add 100 ml pomegranate juice per 160 g of base to the bag, never before it is frozen.', 'وقت الفك: ضيف 100 مل عصير رمان لكل 160 جم قاعدة في الكيس، ومش قبل ما يتجمّد.')])
    new('cmp-korean-chili-paste', 'Korean-style chili paste', 'معجون شطة كوري', 'marinade', 14,
        'harissa 40; red-pepper-flakes 10; soy-sauce 25; garlic 15; ginger 10; sesame-oil 10; rice-vinegar 15; erythritol 5; lemon-juice 15',
        [('Mix to a thick paste (a gochujang stand-in; no alcohol, no mirin). Keeps 14 days.', 'اخلط معجون تقيل (بديل جوتشوجانج؛ من غير كحول ولا مرين). بيعيش 14 يوم.')], heat=3, cont='jar', yld=145)
    new('cmp-ras-el-hanout-rub', 'Ras el hanout rub', 'بهارات راس الحانوت', 'rub', 60,
        'cumin 5; ground-ginger 4; allspice 3; black-pepper 3; cinnamon 2; turmeric 2; coriander-ground 3; salt 9', [('Mix; store dry 60 days. 31 g per 1.5 kg of lamb chops, rubbed with 30 g oil at the bag.', 'اخلط؛ احفظه ناشف 60 يوم. 31 جم لكل 1.5 كجم ريش ضاني، مع 30 جم زيت وقت التعبئة.')], yld=31)
    new('cmp-shichimi-mix', 'Shichimi-style chili-sesame mix', 'خلطة شيتشيمي (شطة وسمسم)', 'rub', 60,
        'red-pepper-flakes 4; sesame-seeds 6; sesame-seeds-black 2; black-pepper 1', [('Mix; store dry 60 days. A pinch over grilled chicken and cucumber.', 'اخلط؛ احفظه ناشف 60 يوم. رشة على الفراخ المشوية والخيار.')], heat=2, yld=13)
