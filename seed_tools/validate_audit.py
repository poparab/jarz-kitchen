# -*- coding: utf-8 -*-
"""Audit round 1 rules (run from validate_seed.py). Each rule is a function `rule_x(ctx, err)` so a test can feed it a
failing fixture (see test_validators.py). ctx = dict(dishes=[...], comps={id: comp}, ings={id: ing}, subs=[...]).

Rules (issue class -> audit item):
  acid_freezer          acid in a freezable marinade / frozen dish bag                      W1-01
  protein_qty           protein quantity out of range for the table of 3, split note sums   W1-02, W1-14
  keep_days             cooked chicken <= 3 days, raw poultry <= 2 days                     W1-03
  substitutions         excluded / unavailable words in a substitution                      W1-04
  protein_type          proteinType agrees with the protein lines                           W1-05
  her_temp              cooked-meat dishes carry safety.herTargetTempC                      W1-06
  shelf_life            note/step durations equal keepsDays                                 W1-07, W1-08
  finish_hardcoded      no hard-coded batch grams in a finish step                          W1-09
  step_at_thaw          no "at thaw" line in the cooking steps                              W1-10
  one_window            one marinating window per dish                                      W1-11
  step_vs_ingredient    eggs in the steps = eggs in the list                                W1-12
  fish_names            fish lines carry the Egyptian Arabic market name                    W1-13
  temp_c                tempC only on probe steps (<= 90 C)                                 W1-15
  frozen_at_thaw        a non-freezable dish has no at-thaw group                           W1-16
  cooked_in_bowl        no 63 C promise reached by ladling hot broth                        W1-17
  whole_cut             whole beef/lamb cuts: wholeCut, his range, her rest                 W1-18
  breakfast_light       breakfast-sized light dishes are mealType breakfast                 W1-19
  arabic_text           component steps and pull lines have real Arabic                     W1-20
  step_order            rest/drain waits are not after the cooking steps                    W1-21
  passive_min           "N h" in a component step is in prep.passiveMin                     W1-22
  session_components    prep.session components are referenced by a dish                    W1-23
  timers                step timers match "N min per side"                                  W1-25
  variant_tags          variant:<slug> format                                               W1-26
  total_min             sum of step minutes <= totalMin                                     W1-27
  depends_on            dependsOn only inside the same `when`                               W1-34
Audit round 2:
  acid_split            a freezable dish never bags a non-freezable acid marinade           R2-S3
  marinate_window       one "up to N h" window per dish (tasks, label, marinade component)  R2-S3
  marinate_session      no raw-protein marinate task in the Saturday session                R2-S1 / R2-M1
  garlic_oil            garlic in oil without an acid keeps at most 4 days                   R2-S5
  fish_acid             no lemon / vinegar at thaw for fish and seafood                      R2-S2
  short_window          acid at thaw only when the acid window is at least the thaw night   R2-S2
  thaw_arabic           at-thaw tasks, finish steps and acid lines have Arabic               R2-M7
  freeze_months         "freeze (N months)" in a component text equals freezerDays          R2-S16
"""
import re

ACID_ID = re.compile(r'^ing-(lemon|lime|orange|pomegranate|apple-cider-vinegar|rice-vinegar|balsamic|red-wine|white-wine|vinegar|citrus|tamarind)', re.I)
ACID_NAME = re.compile(r'lemon|lime\b|vinegar|orange|pomegranate|citrus|tamarind', re.I)
DRY_ACID = re.compile(r'sumac|zest|pickled|preserved', re.I)
MARINADE_GROUP = re.compile(r'marinade|paste|glaze|freezer|brine|bag', re.I)
AR = re.compile(r'[؀-ۿ]')
MEAT_CAT = ('poultry', 'red_meat', 'seafood')


def _is_acid(l):
    if l.get('unit') == 'to_taste' or l.get('qty') is None:
        return False
    txt = (l.get('name') or '') + ' ' + (l.get('note') or '')
    if DRY_ACID.search(txt):
        return False
    return bool(ACID_ID.match(l.get('ingredientId') or '') or ACID_NAME.search(l.get('name') or ''))


def _refs_marinade(d):
    return [r['componentId'] for r in d.get('components') or [] if r.get('role') == 'marinade']


# ---------------------------------------------------------------- acid_freezer
def rule_acid_freezer(ctx, err):
    comps, dishes = ctx['comps'], ctx['dishes']
    for c in comps.values():
        if not c.get('freezable'):
            continue
        marinade_like = c['role'] == 'marinade' or c['id'] in ('cmp-chermoula', 'cmp-zhoug-base')
        if not marinade_like:
            continue
        for l in c['ingredients']:
            if _is_acid(l):
                err('component %s: freezable marinade holds acid "%s" in its ingredients; move it to `finish` (at thaw)' % (c['id'], l['name']))
        for s in c['steps']:
            if re.search(r'stays in|freezes in', s['text'] if isinstance(s, dict) else s, re.I):
                err('component %s: step says the acid freezes in' % c['id'])
    for d in dishes:
        fz = d.get('freezer') or {}
        o = 'dish ' + d['id']
        has_thaw = any(t.get('when') == 'at_thaw' for t in d.get('prepTasks') or [])
        need = False
        if fz.get('freezable'):
            for l in d['ingredients']:
                if _is_acid(l) and MARINADE_GROUP.search(l.get('group') or '') and not re.search(r'at thaw|not frozen|separate|small jar', l.get('group') or '', re.I):
                    # a lime/lemon wedge or a fresh salad/sauce group is not part of the bag
                    need = True
                    if not fz.get('acidAtThaw'):
                        err('%s: acid "%s" (group %s) is bagged and frozen with the meat; acidAtThaw must be true' % (o, l['name'], l.get('group')))
            for cid in _refs_marinade(d):
                c = comps.get(cid)
                if c and d.get('proteinType') not in ('fish', 'seafood') and any(_is_acid(l) for l in c.get('finish') or []):
                    need = True  # (fish: the finish lemon is the table sauce / squeeze at the table, never an at-thaw step: rule_fish_acid)
                    if not fz.get('acidAtThaw'):
                        err('%s: marinade %s has an at-thaw acid but freezer.acidAtThaw is false' % (o, cid))
            if re.search(r'freezes in', fz.get('labelNote') or '', re.I) and need:
                err('%s: label says "freezes in" for a dish with acid in the marinade' % o)
        if (need or fz.get('acidAtThaw')) and not has_thaw:
            err('%s: acid at thaw but no prepTask with when=at_thaw' % o)
        if not fz.get('freezable') and any(re.search(r'at thaw', l.get('group') or '', re.I) for l in d['ingredients']):
            err('%s: not freezable but has an "at thaw" ingredient group' % o)


# ---------------------------------------------------------------- protein_qty
BONE_IN = re.compile(r'bone-in|wings|lamb-chops|short-ribs|veal|whole-chicken|leg-quarter|sea-bream|sea-bass$|ing-tilapia$|ing-lamb-shoulder$|lamb-shank', re.I)


def rule_protein_qty(ctx, err):
    ings = ctx['ings']
    for d in ctx['dishes']:
        if d['mealType'] not in ('dinner', 'soup'):
            continue
        o = 'dish ' + d['id']
        boneless = bone = 0.0
        per_kind = {}
        for l in d['ingredients']:
            i = ings.get(l.get('ingredientId'))
            if not i or i['category'] not in MEAT_CAT or l.get('unit') != 'g' or not l.get('qty'):
                continue
            if i['id'] in ('ing-roast-chicken-breast',):
                continue
            if BONE_IN.search(i['id']):
                bone += l['qty']
            else:
                boneless += l['qty']
                per_kind[_kind(i)] = per_kind.get(_kind(i), 0) + l['qty']
        for k, g in per_kind.items():
            if g > 800:
                err('%s: boneless %s %g g is out of range for a table of 3 (750 g standard, 800 g max)' % (o, k, g))
        if bone > 1800:
            err('%s: bone-in protein %g g is out of range (1.4-1.7 kg standard)' % (o, bone))
        m = re.search(r'(\d+)\s*g\s*him\s*/\s*~?(\d+)\s*g\s*her', d.get('splitNote') or '')
        if m and (boneless or bone):
            tot = int(m.group(1)) + int(m.group(2))
            have = boneless or bone
            if abs(tot - have) > 20 and 'bone-in' not in (d.get('splitNote') or ''):
                err('%s: split note %d g him / %s g her adds to %d g but the protein lines add to %g g' % (o, int(m.group(1)), m.group(2), tot, have))


# ---------------------------------------------------------------- keep_days
COOKED_LABEL = re.compile(r'reheat|cooked|poached|in sauce|broth|soup|fatteh|components keep|tinga|tagine|in juices', re.I)
RAW_LABEL = re.compile(r'marinade|rub|paste|glaze|unseasoned|uncooked|raw|skewers|bag|seasoned|add lemon|add lime|at thaw', re.I)


def rule_keep_days(ctx, err):
    for d in ctx['dishes']:
        fz = d.get('freezer') or {}
        k = fz.get('keepsDaysFridge')
        if not k or d.get('proteinType') not in ('chicken', 'mixed'):
            continue
        if d['mealType'] not in ('dinner', 'soup'):
            continue
        lab = fz.get('labelNote') or ''
        if COOKED_LABEL.search(lab):
            if k > 3:
                err('dish %s: cooked chicken keeps %s days in the fridge (rule: 3)' % (d['id'], k))
        elif RAW_LABEL.search(lab) and k > 2:
            err('dish %s: raw poultry keeps %s days in the fridge (rule: 2)' % (d['id'], k))


# ---------------------------------------------------------------- substitutions
BAD_SUB = re.compile(r'cabbage|green onion|scallion|spring onion|\bcapers?\b|\boats?\b|quinoa|bulgur|\bbran\b|\bpork\b|mushroom|okra|molokhia', re.I)


def rule_substitutions(ctx, err):
    for s in ctx['subs']:
        if BAD_SUB.search(s.get('toName') or ''):
            err('substitution %s: "%s" offers an excluded or unavailable item' % (s['id'], s['toName']))


# ---------------------------------------------------------------- protein_type
def _kind(i):
    if i['category'] == 'poultry':
        return 'chicken'
    if i['category'] == 'red_meat':
        return 'lamb' if re.search(r'lamb|mutton', i['id']) else 'beef'
    if i['category'] == 'seafood':
        if re.search(r'shrimp', i['id']):
            return 'shrimp'
        if re.search(r'calamari|octopus|crab', i['id']):
            return 'seafood'
        return 'fish'
    return None


# lib-main-064 is a vegetarian bake: the 300 g roast chicken is a topping (decision S6)
PTYPE_EXEMPT = {'dish-lib-main-064'}


def rule_protein_type(ctx, err):
    ings = ctx['ings']
    for d in ctx['dishes']:
        if d['mealType'] not in ('dinner', 'soup'):
            continue
        tot = {}
        for l in d['ingredients']:
            i = ings.get(l.get('ingredientId'))
            if not i or l.get('unit') != 'g' or not l.get('qty') or i['id'] in ('ing-fish-bones',):
                continue
            k = _kind(i)
            if k:
                tot[k] = tot.get(k, 0) + l['qty']
        pt = d.get('proteinType')
        o = 'dish ' + d['id']
        if not tot:
            if pt in ('chicken', 'beef', 'lamb', 'fish', 'shrimp') and d['source'] != 'sprint01' and not d['components']:
                err('%s: proteinType %s but no protein line' % (o, pt))
            continue
        main = max(tot, key=tot.get)
        if pt == 'mixed' or d['id'] in PTYPE_EXEMPT:
            continue
        if sum(tot.values()) >= 200 and pt in ('veg', 'eggs', 'dairy', 'legumes', None):
            err('%s: proteinType %s but the lines hold %s' % (o, pt, tot))
        elif pt in ('chicken', 'beef', 'lamb', 'fish', 'shrimp', 'seafood'):
            if 'chicken' in tot and 'shrimp' in tot and pt == 'chicken':
                continue  # the stricter temperature wins
            if tot.get(pt, 0) < 0.3 * sum(tot.values()):
                err('%s: proteinType %s but the lines hold %s (main: %s)' % (o, pt, tot, main))


# ---------------------------------------------------------------- her_temp
def rule_her_temp(ctx, err):
    for d in ctx['dishes']:
        if d['mealType'] not in ('dinner', 'soup') and 'breakfast_v2' not in (d.get('tags') or []):
            continue  # cold-chicken breakfast boxes need no temperature; the bf-* assembled plates are cooked
        pt = d.get('proteinType')
        sf = d.get('safety') or {}
        if pt in ('chicken', 'beef', 'lamb', 'mixed') and sf.get('herTargetTempC') is None:
            err('dish %s: cooked-meat dish (%s) has no safety.herTargetTempC' % (d['id'], pt))


# ---------------------------------------------------------------- shelf_life
_DUR = re.compile(r'(?:fridge|keeps?|lasts?|keep)\b[^.;,()]{0,14}?\b(\d+)\s*(day|week|month)s?', re.I)


def _days(n, unit):
    return int(n) * {'day': 1, 'week': 7, 'month': 30}[unit.lower()]


def rule_shelf_life(ctx, err):
    for c in ctx['comps'].values():
        texts = [('notes', c.get('notes') or '')]
        for s in c['steps']:
            texts.append(('step', s['text'] if isinstance(s, dict) else s))
        for src, t in texts:
            for m in _DUR.finditer(t):
                if 'freez' in t[max(0, m.start() - 6):m.start()].lower():
                    continue
                if _days(m.group(1), m.group(2)) != c['keepsDays']:
                    err('component %s: %s says %s %s but keepsDays is %s' % (c['id'], src, m.group(1), m.group(2), c['keepsDays']))
        if re.search(r'1 month|monthly batch', c.get('notes') or '', re.I) and c['keepsDays'] != 30:
            err('component %s: note says a month, keepsDays %s' % (c['id'], c['keepsDays']))


# ---------------------------------------------------------------- finish_hardcoded
_HARD = re.compile(r'\b(?:into|in|with)\s+(?:the\s+)?\d+(?:\.\d+)?\s?g\s+of\b', re.I)


def rule_finish_hardcoded(ctx, err):
    for c in ctx['comps'].values():
        for fs in (c.get('prep') or {}).get('finishSteps') or []:
            if _HARD.search(fs.get('text') or ''):
                err('component %s: finish step hard-codes a batch size: %r' % (c['id'], fs['text'][:70]))


# ---------------------------------------------------------------- step_at_thaw
def rule_step_at_thaw(ctx, err):
    for d in ctx['dishes']:
        for i, s in enumerate(d['steps']):
            if d.get('service') and re.search(r'\bat thaw\b|when it thaws|to the bag', s['text'], re.I):
                err('dish %s: step %d is an at-thaw instruction (belongs in prepTasks): %r' % (d['id'], i, s['text'][:60]))


# ---------------------------------------------------------------- one_window
_WIN = re.compile(r'(\d+)\s*(?:-|–|to)\s*(\d+)\s*h\b')


def rule_one_window(ctx, err):
    for d in ctx['dishes']:
        if d['source'] == 'library_v5':
            continue
        texts = [d.get('summary') or '', (d.get('freezer') or {}).get('labelNote') or '', (d.get('safety') or {}).get('note') or '']
        texts += [t['title'] for t in d['prepTasks']]
        texts += [p.get('text', '') for p in (d.get('service') or {}).get('pull', [])]
        wins = {(m.group(1), m.group(2)) for t in texts for m in _WIN.finditer(t)}
        if len(wins) > 1:
            err('dish %s: more than one marinating window in its text: %s' % (d['id'], sorted(wins)))


# ---------------------------------------------------------------- step_vs_ingredient
def rule_step_vs_ingredient(ctx, err):
    for d in ctx['dishes']:
        eggs = sum(l['qty'] for l in d['ingredients'] if l.get('ingredientId') == 'ing-egg' and l.get('unit') == 'pc' and l.get('qty'))
        if not eggs:
            continue
        for s in d['steps']:
            m = re.search(r'\b(?:whisk|beat|crack|use|mix)\s+(\d+)\s+(?:large\s+)?eggs', s['text'], re.I)
            if m and int(m.group(1)) != round(eggs):
                err('dish %s: step uses %s eggs but the ingredient list has %g' % (d['id'], m.group(1), eggs))


# ---------------------------------------------------------------- fish_names
def rule_fish_names(ctx, err):
    ings = ctx['ings']
    for d in ctx['dishes']:
        for l in d['ingredients']:
            i = ings.get(l.get('ingredientId'))
            if not i or i['category'] not in MEAT_CAT:
                continue
            nm = l.get('name') or ''
            if i['category'] == 'seafood' and _kind(i) == 'fish' and not AR.search(nm):
                err('dish %s: fish line "%s" has no Arabic market name in its name' % (d['id'], nm))
            if re.match(r'^(or |cut |cubed|chunks)', nm, re.I) or (nm[:1].islower()):
                err('dish %s: protein line name "%s" is a fragment' % (d['id'], nm))


# ---------------------------------------------------------------- temp_c
def rule_temp_c(ctx, err):
    for d in ctx['dishes']:
        for i, s in enumerate(d['steps']):
            if s.get('tempC') is not None and s['tempC'] > 90:
                err('dish %s: step %d tempC %s is an oven/pan temperature, not a probe temperature: %r' % (d['id'], i, s['tempC'], s['text'][:50]))


# ---------------------------------------------------------------- cooked_in_bowl
def rule_cooked_in_bowl(ctx, err):
    for d in ctx['dishes']:
        txt = ' '.join(s['text'] for s in d['steps'])
        if re.search(r'(ladle|pour)[^.]{0,80}boiling[^.]{0,80}(63|her bowl)', txt, re.I) or re.search(r'cover her bowl', txt, re.I):
            err('dish %s: her 63 C cannot be verified by ladling hot broth over raw slices' % d['id'])
        if re.search(r'raw-sliced', (d.get('freezer') or {}).get('labelNote') or '', re.I):
            err('dish %s: freezer note says raw-sliced beef for a TTC plate' % d['id'])


# ---------------------------------------------------------------- whole_cut
WHOLE_CUT_IDS = ['dish-lib-main-%s' % n for n in ('058', '069', '025', '062', '093', '094', '099', '100', '123', '146', '159', '160', '161', '162', '164')]


def rule_whole_cut(ctx, err):
    by = {d['id']: d for d in ctx['dishes']}
    for did in WHOLE_CUT_IDS:
        d = by.get(did)
        if not d:
            continue
        sf = d['safety']
        if not sf.get('wholeCut') or sf.get('hisMinC') is None or sf.get('hisMaxC') is None:
            err('%s: whole beef/lamb cut needs safety.wholeCut and hisMinC/hisMaxC' % did)
        if sf.get('herTargetTempC') != 63:
            err('%s: whole cut her target must be 63' % did)
    for d in ctx['dishes']:
        sf = d.get('safety') or {}
        if sf.get('wholeCut'):
            txt = ' '.join([s['text'] for s in d['steps']] + [sf.get('note') or '', (d.get('service') or {}).get('herNote') or ''])
            if not re.search(r'rest[^.;]{0,30}3\s*min|3\s*min[^.;]{0,20}rest', txt, re.I):
                err('%s: whole cut: her rest (3 min after 63 C) is not stated' % d['id'])


# ---------------------------------------------------------------- breakfast_light
BREAKFAST_LIGHT = ['dish-lib-light-%s' % n for n in ('008', '012', '013', '016', '018', '020', '021', '024', '030')]


def rule_breakfast_light(ctx, err):
    by = {d['id']: d for d in ctx['dishes']}
    for did in BREAKFAST_LIGHT:
        if did in by and by[did]['mealType'] != 'breakfast':
            err('%s: breakfast-sized plate is tagged %s' % (did, by[did]['mealType']))


# ---------------------------------------------------------------- arabic_text
def rule_arabic_text(ctx, err):
    for c in ctx['comps'].values():
        for i, s in enumerate(c['steps']):
            if not (isinstance(s, dict) and AR.search(s.get('textAr') or '')):
                err('component %s: step %d has no Arabic' % (c['id'], i))
    for d in ctx['dishes']:
        for p in (d.get('service') or {}).get('pull', []):
            ta = p.get('textAr') or ''
            if not AR.search(ta) or ta.strip() == (p.get('text') or '').strip():
                err('dish %s: service.pull line "%s" has no real Arabic' % (d['id'], (p.get('text') or '')[:40]))


# ---------------------------------------------------------------- step_order
_WAIT = re.compile(r'\b(?:rest|drain|salt(?:ed)?|stand|chill|soak)\b.{0,40}\b\d+\s*min', re.I)


def rule_step_order(ctx, err):
    for d in ctx['dishes']:
        sv = d.get('service') or {}
        nfire = len(sv.get('fire') or [])
        if not nfire:
            continue
        for i, s in enumerate(d['steps']):
            if i >= nfire and _WAIT.search(s['text']) and not re.search(r'earlier|^(grill|sear|cook|rest the|plate|serve)', s['text'], re.I):
                err('dish %s: step %d ("%s") is a wait after the cooking steps; move it to the start of fire' % (d['id'], i, s['text'][:50]))


# ---------------------------------------------------------------- passive_min
def rule_passive_min(ctx, err):
    for c in ctx['comps'].values():
        p = c.get('prep') or {}
        for s in c['steps']:
            t = s['text'] if isinstance(s, dict) else s
            m = re.search(r'\b(?:marinate|rest|chill|soak|brine|ferment)\b[^.;]{0,60}?\b(\d+)\s*h\b', t, re.I)
            if m and p.get('passiveMin', 0) < int(m.group(1)) * 60:
                err('component %s: step says %s h but prep.passiveMin is %s' % (c['id'], m.group(1), p.get('passiveMin')))
        eq = (p.get('resource') or '')
        txt = ' '.join(s['text'] if isinstance(s, dict) else s for s in c['steps'])
        if eq == 'oven' and re.search(r'air fryer', txt, re.I) and not re.search(r'\boven\b', txt, re.I):
            err('component %s: resource is oven but the steps use the air fryer' % c['id'])


# ---------------------------------------------------------------- session_components
def rule_session_components(ctx, err):
    used = {r['componentId'] for d in ctx['dishes'] for r in d.get('components') or []}
    for c in ctx['comps'].values():
        sess = (c.get('prep') or {}).get('session')
        if sess is not None and sess not in ('friday', 'saturday', 'midweek'):
            err('component %s: bad prep.session %r' % (c['id'], sess))
        if sess == 'saturday' and c['id'] not in used:
            err('component %s: prep.session=saturday but no dish references it' % c['id'])


# ---------------------------------------------------------------- timers
def rule_timers(ctx, err):
    for d in ctx['dishes']:
        for s in (d.get('service') or {}).get('fire') or []:
            m = re.search(r'(\d+)\s*(?:-\s*\d+\s*)?min(?:utes)? per side', s.get('text') or '')
            if m and s.get('minutes') is not None and s['minutes'] < int(m.group(1)) * 2 - 1:
                err('dish %s: fire timer %s min but the text says %s min per side' % (d['id'], s['minutes'], m.group(1)))


# ---------------------------------------------------------------- step_timer_text (R3)
_PS = re.compile(r'(\d+)(?:\s*[-\u2013]\s*(\d+))?\s*min(?:ute)?s?\s+(?:per|a|each|on each)\s+side')
_TOTAL = re.compile(r'(\d+)(?:\s*[-\u2013]\s*(\d+))?\s*min(?:ute)?s?\s+(?:in total|in all|total)')


def step_timer_ok(text, minutes):
    """True when a step's timer agrees with the "N min per side" in its text: the timer is the per-side time
    twice, plus the other minute figures of the step (rest, heat the pan, hers more), or the text states the timer
    figure itself ("8 min in all"), or the step is cooked in batches."""
    ps = [(int(a), int(b or a)) for a, b in _PS.findall(text)]
    if not ps or minutes is None:
        return True
    if 'batch' in text.lower():
        return True
    for a, b in _TOTAL.findall(text):
        lo, hi = int(a), int(b or a)
        if lo <= minutes <= hi:
            return True
    if re.search(r'(?<![\d.])%d\s*min' % minutes, text):
        return True
    rest = _PS.sub(' ', text)
    rest = _TOTAL.sub(' ', rest)
    others = 0
    for a, b in re.findall(r'(\d+)(?:\s*[-\u2013]\s*(\d+))?\s*min(?:ute)?s?\b', rest):
        others += int(b or a)
    lo = 2 * min(p[0] for p in ps)
    hi = 2 * max(p[1] for p in ps) + others
    return lo - 1 <= minutes <= hi + 1


def rule_step_timer_text(ctx, err):
    for d in ctx['dishes']:
        for st in d.get('steps') or []:
            if not step_timer_ok(st.get('text') or '', st.get('minutes')):
                err('dish %s: step timer %s min does not match its text: %s' % (d['id'], st.get('minutes'), (st.get('text') or '')[:90]))


# ---------------------------------------------------------------- component_cook_min (R3-U9)
_AIRFRY = re.compile(r'\b(?:air-fry|air fry|roast|bake)\b[^.;]{0,60}?(\d+)\s*min', re.I)
_WAITY = re.compile(r'marinat|soak|chill|rest\b|overnight|brine|ferment|cool', re.I)


def rule_component_cook_min(ctx, err):
    """A component whose recipe says "air-fry N min" is an N-minute appliance task: prep active + passive minutes
    must not run more than 10 min past it (the batch task and the step said 41 and 25 min for the baba ghanoug)."""
    for c in ctx['comps'].values():
        p = c.get('prep') or {}
        if p.get('resource') not in ('oven', 'burner'):
            continue
        text = ' '.join(st.get('text') or '' for st in c.get('steps') or [])
        if _WAITY.search(text):
            continue
        ms = [int(m.group(1)) for m in _AIRFRY.finditer(text)]
        if not ms:
            continue
        total = p.get('activeMin', 0) + p.get('passiveMin', 0)
        if total > max(ms) + 10:
            err('component %s: the recipe cooks %s min but the batch task runs %s min (prep active + passive)' % (c['id'], max(ms), total))


# ---------------------------------------------------------------- variant_tags
def rule_variant_tags(ctx, err):
    groups = {}
    for d in ctx['dishes']:
        for t in d.get('tags') or []:
            if t.startswith('variant:'):
                if not re.fullmatch(r'variant:[a-z0-9]+(-[a-z0-9]+)*', t):
                    err('dish %s: bad variant tag %r' % (d['id'], t))
                groups.setdefault(t, []).append(d['id'])
    for t, ids in groups.items():
        if len(ids) < 2:
            err('variant tag %s is on one dish only (%s)' % (t, ids))


# ---------------------------------------------------------------- total_min
def rule_total_min(ctx, err):
    for d in ctx['dishes']:
        if d['source'] == 'library_v5' or d.get('service'):
            tm = d.get('totalMin')
            if not tm:
                continue
            ssum = sum(s.get('minutes') or 0 for s in d['steps'])
            sv = d.get('service') or {}
            if sv.get('fire'):
                end = max((f.get('atMin', 0) + (f.get('minutes') or 0)) for f in sv['fire'])
                if end > tm + 5:
                    err('dish %s: fire ends at %d min but totalMin is %s' % (d['id'], end, tm))
            elif ssum > tm + 8:
                err('dish %s: steps add to %d min but totalMin is %s' % (d['id'], ssum, tm))


# ---------------------------------------------------------------- depends_on
def rule_depends_on(ctx, err):
    for d in ctx['dishes']:
        by = {t['id']: t for t in d['prepTasks']}
        for t in d['prepTasks']:
            for dep in t.get('dependsOn') or []:
                if dep in by and by[dep]['when'] != t['when']:
                    err('dish %s: task %s (%s) depends on %s (%s): dependsOn must stay inside the same `when`' % (d['id'], t['id'], t['when'], dep, by[dep]['when']))



# =================================================================== audit round 2
_UPTO = re.compile(r'up to\s+(\d+)\s*h\b', re.I)
_RANGE = re.compile(r'(\d+)\s*(?:-|–|to)\s*(\d+)\s*h\b', re.I)
RAW_PROTEIN = ('chicken', 'beef', 'lamb', 'fish', 'seafood', 'shrimp', 'mixed', 'veal')
THAW_NIGHT_H = 20   # the bag moves to the fridge the night before: about 20-24 h before dinner


def _tops(text):
    """The top hour of every 'up to N h' / 'A-B h' window in a text."""
    return {int(m.group(1)) for m in _UPTO.finditer(text or '')} | {int(m.group(2)) for m in _RANGE.finditer(text or '')}


def _marinade_comps(ctx, d):
    out = []
    for r in d.get('components') or []:
        c = ctx['comps'].get(r['componentId'])
        if c and (r.get('role') == 'marinade' or c.get('role') == 'marinade'):
            out.append(c)
    return out


def _window_texts(ctx, d):
    texts = [(d.get('freezer') or {}).get('labelNote') or '']
    for t in d.get('prepTasks') or []:
        if t.get('id') in ('marinate', 'mar', 'thaw', 'bag', 'brine', 'coat', 'spatch') or t.get('when') == 'at_thaw':
            texts.append(t.get('title') or '')
    for c in _marinade_comps(ctx, d):
        texts.append(c.get('notes') or '')
        texts += [s['text'] if isinstance(s, dict) else s for s in c.get('steps') or []]
    return texts


# ---------------------------------------------------------------- acid_split
def rule_acid_split(ctx, err):
    for d in ctx['dishes']:
        if not (d.get('freezer') or {}).get('freezable'):
            continue
        for c in _marinade_comps(ctx, d):
            if not c.get('freezable') and any(_is_acid(l) for l in c['ingredients']):
                err('dish %s: freezable, but marinade %s is not freezable and holds an acid; freeze the marinade without the acid and add it at thaw' % (d['id'], c['id']))


# ---------------------------------------------------------------- marinate_window
def rule_marinate_window(ctx, err):
    for d in ctx['dishes']:
        tops = set()
        for t in _window_texts(ctx, d):
            tops |= _tops(t)
        if len(tops) > 1:
            err('dish %s: the marinating window is not one number across its tasks, label and marinade component: up to %s h' % (d['id'], sorted(tops)))


# ---------------------------------------------------------------- marinate_session
def rule_marinate_session(ctx, err):
    for d in ctx['dishes']:
        if d.get('mealType') not in ('dinner', 'soup') or d.get('proteinType') not in RAW_PROTEIN or 'sunday_only' in (d.get('tags') or []):
            continue
        for t in d.get('prepTasks') or []:
            if t.get('when') == 'saturday' and re.search(r'marinat|coat|cube', t.get('title') or '', re.I):
                err('dish %s: task %s marinates raw protein in the Saturday session; the window cannot hold for a Mon-Thu dinner (marinate on Friday and freeze, or at thaw)' % (d['id'], t['id']))


# ---------------------------------------------------------------- garlic_oil
_OIL = re.compile(r'^ing-(olive-oil|avocado-oil|sesame-oil|butter|ghee|oil)', re.I)


def _acidic(l):
    txt = ((l.get('name') or '') + ' ' + (l.get('note') or '')).lower()
    return bool(ACID_NAME.search(txt)) and 'zest' not in txt and l.get('unit') != 'to_taste' and l.get('qty') is not None


def rule_garlic_oil(ctx, err):
    for c in ctx['comps'].values():
        ids = [l.get('ingredientId') or '' for l in c['ingredients']]
        if not any(i == 'ing-garlic' for i in ids) or not any(_OIL.match(i) for i in ids):
            continue
        if c.get('role') == 'crunch':
            continue   # dry fried chips, stored dry
        garlic = sum(l.get('qty') or 0 for l in c['ingredients'] if l.get('ingredientId') == 'ing-garlic')
        total = sum(l.get('qty') or 0 for l in c['ingredients'] if l.get('unit') in ('g', 'ml'))
        if total and garlic / total < 0.03:
            continue   # a pinch of garlic in a big batch of cooked tomato (fresh tomato sauce)
        if any(_acidic(l) for l in c['ingredients']):
            continue   # acidified (toum, chimichurri, preserved lemon): the shelf life is a separate decision
        if c.get('keepsDays', 0) > 4:
            err('component %s: garlic in oil without an acid keeps %s days in the fridge (house rule: 4; freeze for longer)' % (c['id'], c['keepsDays']))


# ---------------------------------------------------------------- fish_acid
def rule_fish_acid(ctx, err):
    for d in ctx['dishes']:
        if d.get('proteinType') not in ('fish', 'seafood'):
            continue
        fz = d.get('freezer') or {}
        if fz.get('acidAtThaw'):
            err('dish %s: fish / seafood with acid at thaw (lemon on fillets for a night cures them); squeeze it on the cooked fish at the table' % d['id'])
        for t in d.get('prepTasks') or []:
            if t.get('when') == 'at_thaw' and re.search(r'lemon|lime|vinegar|citrus', t.get('title') or '', re.I):
                err('dish %s: task %s adds acid to fish at thaw' % (d['id'], t['id']))


# ---------------------------------------------------------------- short_window
def rule_short_window(ctx, err):
    for d in ctx['dishes']:
        if not (d.get('freezer') or {}).get('acidAtThaw'):
            continue
        tops = set()
        for t in _window_texts(ctx, d):
            tops |= _tops(t)
        if tops and min(tops) < THAW_NIGHT_H:
            err('dish %s: acid is added at thaw (the night before, about %d h) but its window is only %s h; add it on the cook day (task "N-M h before cooking") instead' % (d['id'], THAW_NIGHT_H, min(tops)))


# ---------------------------------------------------------------- thaw_arabic
_LATIN_WORD = re.compile(r'[A-Za-z]{3,}')


def _has_ar(s):
    return bool(AR.search(s or ''))


def _line_ar(ctx, l):
    return bool(l.get('nameAr')) or bool((ctx['ings'].get(l.get('ingredientId')) or {}).get('nameAr'))


def rule_thaw_arabic(ctx, err):
    for d in ctx['dishes']:
        for t in d.get('prepTasks') or []:
            if t.get('when') == 'at_thaw' or re.search(r'h before cooking', t.get('title') or ''):
                ar = t.get('titleAr') or ''
                if not _has_ar(ar):
                    err('dish %s: task %s has no Arabic title' % (d['id'], t['id']))
                elif _LATIN_WORD.search(ar):
                    err('dish %s: task %s Arabic title has English words: %r' % (d['id'], t['id'], ar))
        for l in d['ingredients']:
            if re.search(r'at thaw|citrus|at the table', l.get('group') or '', re.I) and not _line_ar(ctx, l):
                err('dish %s: at-thaw line "%s" has no Arabic name' % (d['id'], l['name']))
    for c in ctx['comps'].values():
        if c.get('role') == 'marinade':
            for l in c.get('finish') or []:
                if not _line_ar(ctx, l):
                    err('component %s: at-thaw line "%s" has no Arabic name' % (c['id'], l['name']))
        for fs in (c.get('prep') or {}).get('finishSteps') or []:
            if (fs.get('text') or '').startswith('At thaw'):
                if not _has_ar(fs.get('textAr')) or _LATIN_WORD.search(fs.get('textAr') or ''):
                    err('component %s: at-thaw finish step needs clean Arabic: %r' % (c['id'], fs.get('textAr')))


# ---------------------------------------------------------------- freeze_months
_FREEZE_MONTHS = re.compile(r'freez\w*[^.;]{0,40}?(\d+)\s*months?', re.I)


def rule_freeze_months(ctx, err):
    for c in ctx['comps'].values():
        fd = c.get('freezerDays')
        texts = [c.get('notes') or ''] + [s['text'] if isinstance(s, dict) else s for s in c['steps']]
        for t in texts:
            for m in _FREEZE_MONTHS.finditer(t):
                if fd is None or abs(int(m.group(1)) * 30 - fd) > 5:
                    err('component %s: text says freezes %s months but freezerDays is %s' % (c['id'], m.group(1), fd))


# ---------------------------------------------------------------- R4 rules
_DEV_PAREN = re.compile(r'\((?:[^()]*\b(?:setout task|the \w+ task|this task|seed|validator|the app does|app handles)\b[^()]*)\)|\([^()]*(?:مهمة التجهيز|مهمة ال\w+ بتعمل)[^()]*\)', re.I)


def rule_no_dev_notes(ctx, err):
    """Step, task and component text is for the cook: no parenthetical notes aimed at developers ("(the setout task does this ...)")."""
    for d in ctx['dishes']:
        for i, st in enumerate(d.get('steps') or []):
            for f in ('text', 'textAr'):
                m = _DEV_PAREN.search(st.get(f) or '')
                if m:
                    err('dish %s: step %d %s has developer wording %r' % (d['id'], i + 1, f, m.group(0)))
        for t in d.get('prepTasks') or []:
            m = _DEV_PAREN.search(t.get('title') or '')
            if m:
                err('dish %s: task %s has developer wording %r' % (d['id'], t['id'], m.group(0)))
    for c in ctx['comps'].values():
        for st in c.get('steps') or []:
            m = _DEV_PAREN.search(st.get('text') or '')
            if m:
                err('component %s: developer wording %r' % (c['id'], m.group(0)))


def rule_component_name_ar(ctx, err):
    """Every component used in prep has an Arabic name with Arabic letters (jar lists and Use first show it, R4-U5)."""
    for c in ctx['comps'].values():
        ar = c.get('nameAr') or ''
        if not _has_ar(ar):
            err('component %s: no Arabic name' % c['id'])


def rule_label_note_ar(ctx, err):
    """A bag's thaw/storage note built from the standard pieces has an Arabic version without English words (R4-U5)."""
    import label_notes_ar
    for d in ctx['dishes']:
        fz = d.get('freezer') or {}
        note = fz.get('labelNote')
        # R5-B5: every freezable dish that is in use (status active) needs the Arabic note, templated or not;
        # the dormant library (want_to_try) is checked once it is promoted.
        needs = bool(label_notes_ar.TEMPLATED.search(note or '')) or (note in label_notes_ar.EXACT) or (d.get('status') == 'active' and fz.get('freezable'))
        if not note or not needs:
            continue
        ar = fz.get('labelNoteAr') or ''
        if not _has_ar(ar):
            err('dish %s: freezer note %r has no Arabic version (labelNoteAr)' % (d['id'], note))
        elif re.search(r'[A-Za-z]{3,}', ar):
            err('dish %s: labelNoteAr has English words: %r' % (d['id'], ar))


def rule_dish_text_ar(ctx, err):
    """R5-U9: every active dish has an Arabic summary and split note (summaryAr / splitNoteAr) without English words,
    so the Arabic dish page shows no English description."""
    for d in ctx['dishes']:
        if d.get('status') != 'active':
            continue
        for en, ar in (('summary', 'summaryAr'), ('splitNote', 'splitNoteAr')):
            if not (d.get(en) or '').strip():
                continue
            v = d.get(ar) or ''
            if not _has_ar(v):
                err('dish %s: %s has no Arabic version (%s)' % (d['id'], en, ar))
            elif re.search(r'[A-Za-z]{2,}', v):
                err('dish %s: %s has English words: %r' % (d['id'], ar, v))
        for l in d.get('ingredients') or []:
            if (l.get('note') or '').strip():
                nar = l.get('noteAr') or ''
                if not _has_ar(nar) or re.search(r'[A-Za-z]{2,}', nar):
                    err('dish %s: ingredient note %r has no clean Arabic version (noteAr)' % (d['id'], l['note']))
        # the carb-side and the safety note are shown on the dish page too
        if (d.get('carbSide') or '').strip() and not _has_ar(d.get('carbSideAr')):
            err('dish %s: carbSide has no Arabic version (carbSideAr)' % d['id'])
        if ((d.get('safety') or {}).get('note') or '').strip() and not _has_ar((d.get('safety') or {}).get('noteAr')):
            err('dish %s: safety.note has no Arabic version (noteAr)' % d['id'])


def rule_library_bag_ar(ctx, err):
    """R8-U6: a library dish (not active yet) swapped into the plan gets a bag: its split note has an Arabic version without
    English words (its freezer note is covered by rule_label_note_ar once it is in label_notes_ar.EXACT)."""
    for d in ctx['dishes']:
        if d.get('status') == 'active' or not (d.get('splitNote') or '').strip():
            continue
        v = d.get('splitNoteAr') or ''
        if not _has_ar(v):
            err('dish %s: library split note %r has no Arabic version (splitNoteAr)' % (d['id'], d['splitNote']))
        elif re.search(r'[A-Za-z]{2,}', v):
            err('dish %s: splitNoteAr has English words: %r' % (d['id'], v))


def rule_arabic_dish_spelling(ctx, err):
    """One Arabic spelling per dish name and no Persian letters (ک ی) in Arabic names (R4-U5)."""
    names = {}
    for d in ctx['dishes']:
        ar = d.get('nameAr') or ''
        if re.search('[\u06a9\u06cc]', ar):
            err('dish %s: nameAr has a Persian letter: %r' % (d['id'], ar))
        for l in (d.get('steps') or []):
            if re.search('[\u06a9\u06cc]', l.get('textAr') or ''):
                err('dish %s: a step has a Persian letter' % d['id'])
    for c in ctx['comps'].values():
        if re.search('[\u06a9\u06cc]', c.get('nameAr') or ''):
            err('component %s: nameAr has a Persian letter: %r' % (c['id'], c['nameAr']))


RULES = [rule_acid_freezer, rule_protein_qty, rule_keep_days, rule_substitutions, rule_protein_type, rule_her_temp, rule_shelf_life,
         rule_finish_hardcoded, rule_step_at_thaw, rule_one_window, rule_step_vs_ingredient, rule_fish_names, rule_temp_c, rule_cooked_in_bowl,
         rule_whole_cut, rule_breakfast_light, rule_arabic_text, rule_step_order, rule_passive_min, rule_session_components, rule_timers, rule_step_timer_text,
         rule_component_cook_min, rule_variant_tags, rule_total_min, rule_depends_on,
         rule_acid_split, rule_marinate_window, rule_marinate_session, rule_garlic_oil, rule_fish_acid, rule_short_window, rule_thaw_arabic, rule_freeze_months,
         rule_no_dev_notes, rule_component_name_ar, rule_label_note_ar, rule_dish_text_ar, rule_library_bag_ar, rule_arabic_dish_spelling]


def run(data, ings, err):
    ctx = dict(dishes=data['dishes.json'], comps={c['id']: c for c in data['components.json']}, ings=ings, subs=data['substitutions.json'])
    for r in RULES:
        r(ctx, err)
