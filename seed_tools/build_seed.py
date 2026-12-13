# -*- coding: utf-8 -*-
"""Build assets/seed/{people,ingredients,substitutions,components,dishes}.json for Jarz Kitchen.

Usage: python build_seed.py   (needs node + python with openpyxl; reads the Diet repo files read-only)
"""
import json, re, subprocess, sys, os, copy
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import catalog
from catalog import CATALOG, BY_KEY, resolve
from lines import mk, parse_segment, parse_group, cap
import content as C
import mise_components, mise_dishes, mise_breakfast, mise_extra, mise_fixes2, arabic_polish, label_notes_ar, dish_text_ar

DIET = HERE.parent.parent
OUT = HERE.parent / 'jarz_kitchen' / 'assets' / 'seed'
OUT.mkdir(parents=True, exist_ok=True)
REPORT = {'skipped': [], 'notes': []}


def run_py(*args):
    r = subprocess.run([sys.executable, '-X', 'utf8', str(DIET / 'scripts' / 'read_data.py'), *args], capture_output=True, text=True, encoding='utf8')
    if r.returncode:
        raise SystemExit(r.stderr)
    return json.loads(r.stdout)


def load_sprint():
    js = r"""
global.window={};global.SPRINT=window.SPRINT={};const fs=require('fs');
for(const f of ['data-dinners-a.js','data-dinners-b.js','data-dinners-x.js','data-plan.js']){(0,eval)(fs.readFileSync(process.argv[1]+'/'+f,'utf8'));}
process.stdout.write(JSON.stringify(window.SPRINT));
"""
    r = subprocess.run(['node', '-e', js, str(DIET / 'sprint')], capture_output=True, text=True, encoding='utf8')
    if r.returncode:
        raise SystemExit(r.stderr)
    return json.loads(r.stdout)


def write(name, data):
    with open(OUT / name, 'w', encoding='utf8') as f:
        json.dump(data, f, ensure_ascii=False, indent=1)
        f.write('\n')


# =============================================================== people
def build_people():
    shared = ['allergen:oats', 'allergen:quinoa', 'allergen:wheat_bran', 'allergen:bulgur', 'no_pork', 'no_alcohol', 'no_cabbage', 'unavailable']
    him = dict(id='him', name='Him', heightCm=182, startKg=148, goalKg=100, kcalMin=2000, kcalMax=2200, proteinMinG=170, proteinMaxG=190, fiberMinG=30,
               portionFactor=2.0, exclusions=shared + ['no_minced_chicken', 'no_salmon', 'dislike:mullet', 'dislike:canned_tuna', 'dislike:chicken_liver'], ttcSafety=False)
    her = dict(id='her', name='Her', heightCm=165, startKg=74, goalKg=69, kcalMin=1650, kcalMax=1750, proteinMinG=90, proteinMaxG=110, fiberMinG=25,
               portionFactor=1.0, exclusions=shared + ['her_excluded', 'high_mercury', 'raw_fish'], ttcSafety=True)
    return [him, her]


# =============================================================== ingredients
def build_ingredients(pantry):
    rows = {}
    for r in pantry:
        rows.setdefault(r['Ingredient'], r)
        # the first item of each pantry block sits in the (merged) Category column
        rows.setdefault(r['Category'], dict(r, Ingredient=r['Category'], Role=r['Role'], Notes=''))
    used = set()
    out = []
    for e in CATALOG:
        prow = None
        for pn in e['pantry']:
            if pn in rows:
                prow = rows[pn]
                used.add(pn)
            else:
                REPORT['notes'].append('pantry name not found: ' + pn)
        flags = list(e['flags'])
        if e['fin']:
            flags.append('finisher')
        notes = e['notes'] or ((prow or {}).get('Notes') or None)
        if e['notes'] and prow and prow.get('Notes'):
            notes = e['notes'] + ' ' + prow['Notes']
        has_n = e['kcal'] is not None
        d = dict(id='ing-' + e['key'], nameEn=e['en'], nameAr=e['ar'], category=e['cat'], defaultShop=e['shop'], unit=e['unit'],
                 gramsPerPiece=e['gpp'], kcal100=e['kcal'], protein100=e['p'], carbs100=e['c'], fat100=e['f'], fiber100=e['fib'],
                 nutritionSource='approx' if has_n else None, role=e['role'] or (prow or {}).get('Role') or ('STAPLE' if e['approved'] else None),
                 approved=e['approved'], notes=notes, flags=flags)
        out.append(d)
    real = {r['Ingredient'] for r in pantry}
    missing = [n for n in real if n not in used]
    if missing:
        raise SystemExit('pantry rows not mapped: %s' % missing)
    return out


# Approved_Pantry_v2.xlsx is not edited (audit round 1, E18): rows whose Substitute offers an excluded or unavailable
# item are overridden here, keyed by the slug of the Original column. validate_audit.rule_substitutions guards the result.
SUB_OVERRIDE = {
    'shirataki-noodles': 'Cauliflower rice or zucchini noodles',
    'leeks': 'Yellow onion + celery (or leave the leek out)',
}


def build_substitutions(subs):
    out = []
    for i, s in enumerate(subs):
        slug = re.sub(r'[^a-z0-9]+', '-', s['Original'].lower()).strip('-')
        note = '; '.join(x for x in [('Status: ' + s['Status']) if s['Status'] else '', s['Why']] if x) or None
        out.append(dict(id='sub-' + slug, fromName=s['Original'], toName=SUB_OVERRIDE.get(slug, s['Substitute']), note=note))
    missing = [k for k in SUB_OVERRIDE if 'sub-' + k not in {o['id'] for o in out}]
    if missing:
        raise SystemExit('SUB_OVERRIDE keys not in the Substitutions sheet: %s' % missing)
    return out


# =============================================================== nutrition
# edible share of bone-in / whole weights (CLAUDE.md: lamb about half bone and fat)
EDIBLE = {'lamb-chops': 0.5, 'lamb-shank': 0.5, 'chicken-thigh-bone-in': 0.65, 'chicken-thigh-bone-in-skin-on': 0.65, 'chicken-leg-quarter': 0.65,
          'chicken-wings': 0.65, 'whole-chicken': 0.65, 'sea-bream': 0.45, 'sea-bass': 0.45}


def nutrition(lines):
    tot = dict(kcal=0.0, p=0.0, c=0.0, fib=0.0)
    seen = 0
    for l in lines:
        iid = l.get('ingredientId')
        if not iid or l.get('qty') is None:
            continue
        e = BY_KEY.get(iid[4:])
        if not e or e['kcal'] is None:
            continue
        u = l.get('unit')
        if u in ('g', 'ml'):
            g = l['qty'] * EDIBLE.get(e['key'], 1.0)
        elif u == 'pc' and e['gpp']:
            g = l['qty'] * e['gpp']
        else:
            continue
        seen += 1
        tot['kcal'] += e['kcal'] * g / 100
        tot['p'] += e['p'] * g / 100
        tot['c'] += e['c'] * g / 100
        tot['fib'] += e['fib'] * g / 100
    return tot, seen


def per_portion(lines):
    t, _ = nutrition(lines)
    return dict(kcalPerPortion=round(t['kcal'] / 3), proteinPerPortion=round(t['p'] / 3, 1), carbsPerPortion=round(t['c'] / 3, 1), fiberPerPortion=round(t['fib'] / 3, 1))


def assembly_nutrition(dish, comps):
    """Per-portion nutrition of an assembly: own lines + each component's share (qty / yieldQty) + its finish lines (per full-table use)."""
    n = dish.pop('_portions', 3)
    # Lines/refs marked _div are shared differently (breakfast salad: 3 shares, her 1 and his 2);
    # everything else is split over the dish's n portions. The per-portion numbers are her plate.
    own_n = [l for l in dish['ingredients'] if '_div' not in l]
    own_d = [l for l in dish['ingredients'] if '_div' in l]
    tot, _ = nutrition(own_n)
    tot = {k: v / n for k, v in tot.items()}
    salad = {k: 0.0 for k in tot}
    for l in own_d:
        t, _ = nutrition([l])
        for k in tot:
            salad[k] += t[k] / l['_div']
        del l['_div']
    for r in dish['components']:
        if r.get('himOnly'):
            continue  # him-only extras are not part of the per-portion (her 1x) numbers
        c = comps[r['componentId']]
        t, _ = nutrition(c['ingredients'])
        share = (r['qty'] / c['yieldQty']) if r.get('qty') and c.get('yieldQty') else 1.0
        tf, _ = nutrition(c.get('finish') or [])
        div = r.pop('_div', None)
        for k in tot:
            # finish lines are per full-table use, i.e. 3 portions, whatever the dish's own split
            if div:
                salad[k] += (t[k] * share + tf[k]) / div
            else:
                tot[k] += t[k] * share / n + tf[k] / 3
    for k in tot:
        tot[k] += salad[k]
    if any(salad.values()):
        dish['_saladShare'] = (salad['kcal'], salad['p'])
    dish.update(kcalPerPortion=round(tot['kcal']), proteinPerPortion=round(tot['p'], 1), carbsPerPortion=round(tot['c'], 1), fiberPerPortion=round(tot['fib'], 1))


# =============================================================== components
COMPONENTS = {}


def add_component(cid, name, ar, role, lines, steps, keeps, freezable, heat, notes=None):
    assert cid not in COMPONENTS, cid
    ing = [{k: v for k, v in l.items() if k != 'group'} for l in lines]
    COMPONENTS[cid] = dict(id=cid, name=name, nameAr=ar, role=role, ingredients=ing, steps=steps, keepsDays=keeps, freezable=freezable, heat=heat, notes=notes)


def tup_lines(tups):
    out = []
    for t in tups:
        name, qty, unit, note = t[:4]
        out.append(mk(name, qty, unit, note))
    return out


def build_static_components():
    for cid, name, ar, keeps, frz, heat, ings, steps, notes in C.SAUCES:
        add_component(cid, name, ar, 'sauce', parse_group(ings, None, C.OVERRIDES), steps, keeps, frz, heat, notes)
    for cid, name, ar, role, keeps, frz, heat, ings, steps, notes in C.EXTRAS:
        add_component(cid, name, ar, role, parse_group(ings, None, C.OVERRIDES), steps, keeps, frz, heat, notes)
    for cid, name, ar, role, keeps, frz, heat, tups, steps, notes in C.BLENDS:
        add_component(cid, name, ar, role, tup_lines(tups), steps, keeps, frz, heat, notes)
    for cid, name, ar, role, keeps, frz, heat, tups, steps, notes in C.DIY:
        add_component(cid, name, ar, role, tup_lines(tups), steps, keeps, frz, heat, notes)


def scaled_component_lines(cid, grams, group='Sauce'):
    comp = COMPONENTS[cid]
    total = sum(l['qty'] for l in comp['ingredients'] if l.get('unit') in ('g', 'ml') and l.get('qty') is not None)
    f = grams / total
    out = []
    for l in comp['ingredients']:
        n = dict(l)
        if n.get('qty') is not None and n.get('unit') in ('g', 'ml', 'pc'):
            q = n['qty'] * f
            n['qty'] = round(q, 1) if q < 10 else round(q)
            if n['qty'] == 0:
                n['qty'] = round(q, 2)
        n['group'] = group
        n['note'] = ((n.get('note') + '; ') if n.get('note') else '') + 'scaled from the %s batch' % comp['name']
        out.append(n)
    return out


# =============================================================== steps
STOP = {'for', 'on', 'in', 'at', 'to', 'the', 'a', 'of', 'and', 'with', 'then', 'until', 'per', 'each', 'about', 'is', 'are', 'be', 'it', 'high', 'low'}


def make_step(text, override=None):
    st = {'text': text}
    m = re.search(r'(\d+)(?:\s*[–-]\s*(\d+))?\s*min', text)
    if m:
        st['minutes'] = int(m.group(2) or m.group(1))
        # clause containing the match
        pos = m.start()
        start = max(text.rfind('. ', 0, pos), text.rfind('; ', 0, pos), text.rfind(': ', 0, pos))
        clause = text[start + 2:pos] if start >= 0 else text[:pos]
        words = [w.strip(',.;:()') for w in clause.split() if w.strip(',.;:()')]
        while words and (words[-1].lower() in STOP or re.match(r'^[\d–.-]+$', words[-1])):
            words.pop()
        if len(words) > 4:
            words = [w for w in words if w.lower() not in STOP][-2:]
        if not words:
            words = [w for w in re.findall(r"[A-Za-z'-]+", text)][:2]
        label = ' '.join(words[-4:])
        st['timerLabel'] = cap(label) if label else 'Timer'
    else:
        ms = re.search(r'(\d+)\s*sec', text)
        if ms:
            st['minutes'] = max(1, round(int(ms.group(1)) / 60))
            cl = re.split(r'[.;:,]', text[:ms.start()])[-1]
            w = [x for x in re.findall(r"[A-Za-z'-]+", cl) if x.lower() not in STOP][-3:] or re.findall(r"[A-Za-z'-]+", text)[:2]
            st['timerLabel'] = cap(' '.join(w))
    for mt in re.finditer(r'(\d+)(?:\s*[–-]\s*\d+)?\s*°C', text):
        # first probe temperature; oven / air-fryer / pan set-points (> 90 C) are not doneness targets
        if int(mt.group(1)) <= 90:
            st['tempC'] = int(mt.group(1))
            break
    if override:
        st.update(override)
    return st


# =============================================================== dinners
def difficulty(active):
    return 'easy' if active <= 20 else ('medium' if active <= 40 else 'hard')


def build_dinners(sprint):
    out = []
    byid = {d['id']: d for d in sprint['dinners']}
    # first pass: components made from groups (so that scaled refs can use them)
    parsed_cache = {}
    for d in sprint['dinners']:
        lines, refs = [], []
        did = d['id']
        for (name, qty, unit, note, key) in C.PROTEIN.get(did, []):
            lines.append(mk(name, qty, unit, note, 'Protein', key))
        for group, items in d['parts']:
            parsed = []
            for item in items:
                m = re.match(r'^(tahini-lemon|chimichurri|toum)\s+—\s+him (\d+) g(?:, her (\d+) g)?', item)
                if m:
                    grams = int(m.group(2)) + int(m.group(3) or 0)
                    cid = C.SAUCE_LINES[m.group(1)]
                    sl = scaled_component_lines(cid, grams)
                    for l in sl:
                        l['group'] = group
                    parsed += sl
                    refs.append(('sauce', cid))
                    continue
                if item.startswith('salata baladi, as in A1'):
                    a1 = [l for l in parsed_cache['A1'] if l.get('group') == 'Salata baladi']
                    parsed += [dict(l, group=group) for l in a1]
                    refs.append(('salad', 'cmp-salata-baladi'))
                    continue
                for seg in item.split(' · '):
                    rep = C.SEG_REPLACE.get((did, seg))
                    if rep:
                        parsed += [mk(n, q, u, nt, group, k) for (n, q, u, nt, k) in rep]
                    else:
                        parsed += parse_segment(seg, group, C.OVERRIDES)
            lines += parsed
            pc = C.PART_CMPS.get((did, group))
            if pc:
                cid, cname, car, role, keeps, frz, heat, steps = pc
                add_component(cid, cname, car, role, parsed, steps, keeps, frz, heat, None)
                refs.append((role if role in ('marinade', 'rub', 'sauce', 'salad', 'side', 'base', 'garnish') else 'side', cid))
        for cid, grams in C.STEP_SAUCES.get(did, []):
            lines += scaled_component_lines(cid, grams)
        for r in C.EXTRA_REFS.get(did, []):
            if r not in refs:
                refs.append(r)
        # B2/A2 sauces referenced via SAUCE_LINES are already in refs; drop duplicates
        seen = set(); refs2 = []
        for r in refs:
            if r[1] not in seen:
                seen.add(r[1]); refs2.append(r)
        parsed_cache[did] = lines
        d['_lines'] = lines
        d['_refs'] = refs2
    for d in sprint['dinners']:
        did = d['id']
        lid = 'dish-' + did.lower()
        steps = [make_step(t, C.STEP_OVERRIDE.get((did, i))) for i, t in enumerate(d['steps'])]
        freezable, acid, label, keeps = C.FREEZER[did]
        freezer = {'freezable': freezable, 'acidAtThaw': acid, 'labelNote': label}
        if keeps:
            freezer['keepsDaysFridge'] = keeps
        temp, snote = C.SAFETY[did]
        safety = {'note': snote}
        if temp:
            safety['herTargetTempC'] = temp
        # prep tasks
        tasks = []
        for (i, title, who, when, kind, minutes, dep, wait) in C.PREP.get(did, []):
            t = {'id': i, 'title': title, 'who': who, 'when': when, 'kind': kind, 'minutes': minutes}
            if dep:
                t['dependsOn'] = dep
            if wait:
                t['maxWaitMin'] = wait
            tasks.append(t)
        if did in C.MOVE_TASKS:
            tasks.append({'id': 'thaw', 'title': C.MOVE_TASKS[did], 'who': 'either', 'when': 'at_thaw' if did in C.ACID_AT_THAW else 'day_before', 'kind': 'hands', 'minutes': 2})
        if did not in C.NO_AUTO_COOK:
            tasks.append({'id': 'setout', 'title': 'Chop the salad veg, take out the protein and set out the grill or air fryer', 'who': 'her', 'when': 'cook_day', 'kind': 'hands', 'minutes': 10})
            kind = 'oven' if re.search(r'air fryer|oven', d['tool'], re.I) else 'burner'
            tasks.append({'id': 'cook', 'title': 'Cook dinner: ' + d['name'], 'who': 'him', 'when': 'cook_day', 'kind': kind, 'minutes': d['active'], 'dependsOn': ['setout']})
        trad = C.TRAD.get(d['origin'], d['origin'])
        tags = ['sprint01', 'week-' + d['week'].lower(), d['day'].lower(), re.sub(r'[^a-z]+', '-', d['slot'].lower()).strip('-'), d['cat'].lower(), trad.lower()]
        dish = dict(id=lid, name=d['name'], nameAr=None, mealType='dinner', proteinType=C.PTYPE[did], tradition=trad, heat=d['heat'],
                    difficulty=difficulty(d['active']), activeMin=d['active'], totalMin=d['total'], status='active', source='sprint01', sourceUrl=None,
                    equipment=d['tool'], summary='%s. Buy: %s' % (d['slot'] if re.search('dinner', d['slot'], re.I) else d['slot'] + ' dinner', d['buy']),
                    components=[{'role': r, 'componentId': c} for r, c in d['_refs']], ingredients=d['_lines'], steps=steps, prepTasks=tasks,
                    freezer=freezer, safety=safety, splitNote=d['split'], carbSide=d['carb'], costNote=d['cost'], photoUrl=None, tags=tags, tweakNotes=None)
        dish.update(per_portion(d['_lines']))
        out.append(dish)
    return out


# =============================================================== breakfasts and snacks
def r_qty(q, unit):
    if unit == 'pc':
        return round(q * 2) / 2
    if q < 10:
        return round(q, 1)
    return int(round(q / 5.0) * 5) if q >= 25 else int(round(q))


def breakfast_safety_note(b):
    """Only the safety sentences that apply to this breakfast's own lines (no cold-chicken sentence on a dish without chicken)."""
    names = ' '.join(t[0] for t in b['lines']).lower()
    parts = []
    if re.search(r'\begg', names):
        parts.append('Eggs fully set for her')
    if 'chicken' in names:
        parts.append('cooked cold chicken within 3 days')
    if re.search(r'feta|labneh|cheese|domiati|halloumi|yogurt', names):
        parts.append('pasteurized dairy only')
    if 'kofta' in names or 'mince' in names:
        parts.append('mince to 71 C')
    return '; '.join(parts).capitalize() + '.' if parts else 'No special safety note.'


def build_breakfasts():
    out = []
    for b in C.BREAKFASTS:
        mult = 1 + b['ratio']
        lines = []
        for t in b['lines']:
            name, qty, unit, note = t[:4]
            key = t[4] if len(t) > 4 else None
            lines.append(mk(name, r_qty(qty * mult, unit), unit, note, None, key))
        tasks = []
        for p in b['prep']:
            i, title, who, when, kind, minutes = p[:6]
            dep = p[6] if len(p) > 6 else []
            wait = p[7] if len(p) > 7 else None
            t = {'id': i, 'title': title, 'who': who, 'when': when, 'kind': kind, 'minutes': minutes}
            if dep:
                t['dependsOn'] = dep
            if wait:
                t['maxWaitMin'] = wait
            tasks.append(t)
        steps = [make_step(s) for s in b['steps']]
        freezer = {'freezable': b['id'] == 'BR4', 'acidAtThaw': False}
        if b['id'] == 'BR4':
            freezer.update(labelNote='Egg muffins · 12 · date', keepsDaysFridge=4)
        dish = dict(id='dish-' + b['id'].lower(), name=b['name'], nameAr=b['ar'], mealType='breakfast', proteinType=b['ptype'], tradition=b['tradition'], heat=b['heat'],
                    difficulty='easy', activeMin=b['mins'], totalMin=b['mins'], status='active', source='sprint01', sourceUrl=None,
                    equipment=None, summary=b['note'], components=[], ingredients=lines, steps=steps, prepTasks=tasks, freezer=freezer,
                    safety={'note': breakfast_safety_note(b), **({'herTargetTempC': 71} if b['id'] == 'BR7' else {})},
                    splitNote=('Him: 5 muffins and 150 g yogurt. Her: 3 muffins and 100 g yogurt. 4 muffins spare.' if b['id'] == 'BR4' else 'Him: %s. Her: %s.' % ('full portion', b['her'])), carbSide=('Ful counts as one of his measured carb days.' if b['id'] == 'BR6' else None),
                    costNote=None, photoUrl=None, tags=['sprint01', 'breakfast', b['where']], tweakNotes=None)
        dish.update(per_portion(lines))
        out.append(dish)
    return out


def build_snacks():
    out = []
    for s in C.SNACKS:
        lines = []
        for t in s['lines']:
            name, qty, unit, note = t[:4]
            key = t[4] if len(t) > 4 else None
            lines.append(mk(name, None if qty is None else r_qty(qty * 1.5, unit), unit, note, None, key))
        dish = dict(id='dish-' + s['id'].lower(), name=s['name'], nameAr=s['ar'], mealType='snack', proteinType={'SN1': 'dairy', 'SN2': 'eggs', 'SN3': 'chicken', 'SN4': 'legumes', 'SN5': 'veg', 'SN6': 'dairy'}[s['id']], tradition=s['tradition'], heat=0, difficulty='easy',
                    activeMin=2, totalMin=2, status='active', source='sprint01', sourceUrl=None, equipment=None, summary=s['note'], components=[], ingredients=lines,
                    steps=[make_step(x) for x in s['steps']], prepTasks=[], freezer={'freezable': False, 'acidAtThaw': False}, safety={}, splitNote='Him 1 serving (as described), her half. Quantities are for the table.',
                    carbSide=None, costNote=None, photoUrl=None, tags=['sprint01', 'snack'], tweakNotes=None)
        dish.update(per_portion(lines))
        out.append(dish)
    return out


# =============================================================== library v5
EXCL = [
    ('oats', r'\boats?\b|oatmeal|granola|muesli'), ('quinoa', r'quinoa'), ('bulgur', r'bulgu?r|bulgar|burghul|freekeh|tabbou?l[ei]h?|tabouli|kibbeh|kisir'),
    ('wheat bran', r'\bbran\b|whole[- ]?wheat|wholemeal|ردة'), ('pork', r'\bpork\b|bacon|\bham\b|prosciutto|pancetta|\blard\b|chorizo|pepperoni|salami|guanciale|\bspeck\b|mortadella|jamon|serrano|carnitas|char siu|tonkatsu'),
    ('alcohol', r'\bwine\b(?! vinegar)|\bmirin\b|\bsake\b|\bbeer\b|\brum\b|vodka|brandy|bourbon|whisk(?:e)?y|sherry|marsala|liqueur|cognac|champagne|prosecco|vermouth|\bcider\b(?! vinegar)'),
    ('cabbage', r'cabbage|coleslaw|\bslaw\b|sauerkraut|(?<!cucumber )(?<!cucumber quick-)kimchi|bok choy|pak choi|\bnapa\b'),
    ('salmon', r'salmon|\blox\b|gravlax'), ('minced chicken', r'minced chicken|chicken mince|ground chicken|chicken kofta|chicken meatball|chicken burger|chicken patt|chicken nugget'),
    ('tuna/sardines', r'\btuna\b|sardine'), ('mullet', r'mullet|bouri|بوري'), ('liver', r'\bliver\b|kebda|كبدة'),
    ('her-excluded veg', r'molokhia|mulukhiyah|\bokra\b|bamya|bamia|mushroom|portobello|cremini|shiitake|porcini'),
    ('raw fish/meat', r'ceviche|tataki|sashimi|sushi|\bpoke\b|raw fish|tartare|carpaccio'),
    ('high-mercury fish', r'swordfish|\bshark\b|mackerel|marlin'), ('unavailable', r'\bcapers?\b|scallion|spring onion|green onion'),
]
EXCL_RE = [(n, re.compile(p, re.I)) for n, p in EXCL]


def violates(text):
    return [n for n, r in EXCL_RE if r.search(text)]


_PTYPES = [('shrimp', r'shrimp|prawn'), ('seafood', r'calamari|squid|octopus|crab|mussel|clam|seafood|scallop|lobster'),
           ('fish', r'\bfish\b|sea bass|sea bream|denis|bolti|tilapia|cod\b|hamour|grouper|halibut|sole\b|snapper|trout|barramundi|branzino|pandora|red mullet'),
           ('lamb', r'\blamb\b|mutton'), ('beef', r'\bbeef\b|steak|tenderloin|brisket|short rib|veal|kofta|kafta|kefta|meatball|burger|pastrami|sirloin|ribeye|\bmince\b'),
           ('chicken', r'chicken|tawook|shawarma|turkey|\bwings?\b|\bduck\b'), ('eggs', r'\beggs?\b|omelette|frittata|shakshuka|menemen'),
           ('legumes', r'lentil|chickpea|hummus|ful\b|fava|bean|falafel|dal\b'), ('dairy', r'yogurt|labneh|cheese|halloumi|feta|cottage')]


def _ptype_of(t):
    t = re.sub(r'fish[- ]sauce', '', t.lower())
    for ptype, pat in _PTYPES:
        if re.search(pat, t):
            return ptype
    return None


def lib_ptype(name, comps=''):
    """The protein named in the dish name wins; the component list is only the fallback (so 'Eggplant parmigiana' with a
    little roast chicken stays veg, and 'Beef pho' with fish sauce stays beef)."""
    return _ptype_of(name) or _ptype_of(comps) or 'veg'


def parse_minutes(s):
    s = str(s or '')
    m = re.search(r'(\d+)\s*(?:–|-)?\s*(\d+)?\s*(min|hr|hour)', s)
    if not m:
        return None
    v = int(m.group(2) or m.group(1))
    return v * 60 if m.group(3) != 'min' else v


# audit round 1 (S20): 6-15 min egg plates and bowls that are breakfasts, not snacks
LIGHT_BREAKFAST = {8, 12, 13, 16, 18, 20, 21, 24, 30}


def lib_dish(r, cat):
    num = r['#']
    name = r['Name']
    comps = r.get('Components', '') or ''
    recipe = r.get('Recipe (Steps)') or r.get('Recipe') or ''
    text = ' '.join(str(r.get(k, '') or '') for k in ('Name', 'Components', 'Recipe (Steps)', 'Recipe', 'Note', 'Salad Pairing', 'Pair With', 'Prep'))
    bad = violates(text)
    grade = r.get('Your Grade', r.get('Grade', ''))
    if bad:
        REPORT['skipped'].append((cat, num, name, ','.join(bad)))
        return None
    if grade == 'NO':
        REPORT['skipped'].append((cat, num, name, 'graded NO'))
        return None
    mt = {'main': 'dinner', 'soup': 'soup', 'snack': 'snack'}.get(cat)
    if cat == 'light':
        bu = str(r.get('Breakfast Use', ''))
        mt = 'breakfast' if re.match(r'[🟢🟡]', bu) or int(num) in LIGHT_BREAKFAST else 'snack'
    items, seen = [], set()
    for part in re.split(r'\s*·\s*', comps):
        part = part.strip().rstrip('.')
        if not part:
            continue
        key = resolve(part)
        line = mk(part, None, 'to_taste', None, None, key)
        sig = (line.get('ingredientId'), line['name'].lower())
        if sig in seen:
            continue
        seen.add(sig)
        items.append(line)
    # any resolved ingredient that is unapproved/excluded -> skip
    for l in items:
        k = l.get('ingredientId')
        if k and (not BY_KEY[k[4:]]['approved']):
            REPORT['skipped'].append((cat, num, name, 'ingredient not approved: ' + k))
            return None
    time = parse_minutes(r.get('Time'))
    diff = {'🟢': 'easy', '🟡': 'medium', '🔴': 'hard'}.get(str(r.get('Difficulty', ''))[:1], 'easy')
    heat = 2 if re.search(r'chili|chilli|harissa|cayenne|spicy|peri-peri|shatta|jalape|sriracha|gochujang|sambal|pul biber|curry|tandoori', text, re.I) else 1
    if cat == 'snack' or mt == 'snack':
        heat = 0 if heat == 1 else heat
    steps = [make_step(s.strip()) for s in recipe.split('\n') if s.strip()]
    prep = str(r.get('Prep', '') or '')
    summ = comps
    extra = []
    if prep:
        extra.append('Prep: ' + prep)
    if r.get('Note'):
        extra.append(str(r['Note']))
    if r.get('Pair With'):
        extra.append(str(r['Pair With']))
    if extra:
        summ += ' | ' + ' | '.join(extra)
    tags = ['library-v5', cat, 'anti-inflam-' + str(r.get('Anti-Inflam', '')).lower().replace(' ', '-')]
    if r.get('Protein'):
        tags.append('protein-' + str(r['Protein']).lower())
    dish = dict(id='dish-lib-%s-%s' % (cat, str(num).zfill(3)), name=name, nameAr=None, mealType=mt, proteinType=lib_ptype(name, comps),
                tradition=(r.get('Cuisine') or None), heat=heat, difficulty=diff, activeMin=time, totalMin=time, status='want_to_try', source='library_v5',
                sourceUrl=None, equipment=r.get('Appliance') or None, summary=summ, components=[], ingredients=items, steps=steps, prepTasks=[],
                freezer={'freezable': False, 'acidAtThaw': False}, safety={'note': 'Library idea, not yet cooked: apply the household food-safety temperatures (her: chicken 74, mince 71, whole beef/lamb 63, fish 63).'},
                splitNote=None, carbSide=None, kcalPerPortion=None, proteinPerPortion=None, carbsPerPortion=None, fiberPerPortion=None, costNote=r.get('Cost') or None, photoUrl=None,
                tags=tags, tweakNotes=None)
    if re.search(r'hot chocolate', name, re.I):  # a drink: no protein type, so it never shows in the dinner-protein lists
        dish['proteinType'] = None
        dish['tags'] = dish['tags'] + ['drink']
    return dish


def build_library():
    out = []
    for cat, args in [('main', ('meals', 'main')), ('light', ('meals', 'light')), ('soup', ('meals', 'soup')), ('snack', ('meals', 'snack'))]:
        rows = run_py(*args)
        for r in rows:
            d = lib_dish(r, cat)
            if d:
                out.append(d)
        REPORT.setdefault('lib_counts', {})[cat] = (len(rows), sum(1 for d in out if d['id'].startswith('dish-lib-' + cat)))
    return out


# =============================================================== scouted dishes (seed_tools/scout_*.json)
def load_scout_ingredients():
    """Register extra ingredients from scout_ingredients.json and mise_ingredients.json in the catalog (keys: see catalog.I)."""
    items = []
    for fn in ('scout_ingredients.json', 'mise_ingredients.json'):
        p = HERE / fn
        if p.exists():
            items += json.loads(p.read_text(encoding='utf8'))
    for e in items:
        if e['key'] in BY_KEY:
            continue
        catalog.I(e['key'], e['en'], e['ar'], e['cat'], e['shop'], e['unit'], e['kcal'], e['p'], e['c'], e['f'], e['fib'], e.get('kws', []),
                  role=e.get('role'), gpp=e.get('gpp'), fin=e.get('fin', False), flags=e.get('flags', ()), approved=e.get('approved', True),
                  notes=e.get('notes'), pantry=e.get('pantry', ()))
        BY_KEY[e['key']] = catalog.CATALOG[-1]


def build_scout():
    p = HERE / 'scout_dishes.json'
    if not p.exists():
        return []
    out = []
    for d in json.loads(p.read_text(encoding='utf8')):
        lines = []
        for l in d['ingredients']:
            e = BY_KEY[l['ingredientId'][4:]]
            n = dict(l)
            n.setdefault('name', e['en'])
            if e['fin']:
                n['finisher'] = True
            lines.append(n)
        d['ingredients'] = lines
        d['steps'] = [make_step(t) if isinstance(t, str) else t for t in d['steps']]
        for st in d['steps']:  # oven set-points are not her target temperature
            if re.match(r'Heat the (oven|air fryer)', st['text']):
                st.pop('tempC', None)
        tasks = d['prepTasks']
        tasks.append({'id': 'setout', 'title': 'Chop the salad veg, take out the protein and set out the grill or air fryer', 'who': 'her', 'when': 'cook_day', 'kind': 'hands', 'minutes': 10})
        kind = 'oven' if re.search(r'air fryer|oven', d.get('equipment') or '', re.I) else 'burner'
        tasks.append({'id': 'cook', 'title': 'Cook dinner: ' + d['name'], 'who': 'him', 'when': 'cook_day', 'kind': kind, 'minutes': d['activeMin'], 'dependsOn': ['setout']})
        d['difficulty'] = difficulty(d['activeMin'])
        d.setdefault('components', [])
        d.update(photoUrl=None, tweakNotes=None, costNote=None)
        d.update(per_portion(lines))
        out.append(d)
    return out


# =============================================================== library detail parts (library_detail_part*.json)
DETAIL_FIELDS = {'ingredients', 'steps', 'prepTasks', 'freezer', 'safety', 'splitNote', 'carbSide', 'activeMin', 'totalMin', 'difficulty', 'heat', 'tags',
                 'summary', 'nameAr', 'proteinType', 'tradition', 'equipment', 'costNote', 'name', 'components', 'status'}


def load_library_ingredients():
    """Merge library_ingredients_part*.json (same shape as scout_ingredients.json); skip existing keys."""
    for p in sorted(HERE.glob('library_ingredients_part*.json')):
        for e in json.loads(p.read_text(encoding='utf8')):
            if 'key' not in e and 'id' in e:
                # ingredients.json shape (id/nameEn/...) → catalog shape (key/en/...)
                e = dict(key=e['id'][4:] if e['id'].startswith('ing-') else e['id'], en=e['nameEn'], ar=e.get('nameAr') or e['nameEn'],
                         cat=e['category'], shop=e.get('defaultShop', 'grocery'), unit=e.get('unit', 'g'),
                         kcal=e.get('kcal100') or 0, p=e.get('protein100') or 0, c=e.get('carbs100') or 0, f=e.get('fat100') or 0,
                         fib=e.get('fiber100') or 0, kws=[e['nameEn'].lower()], role=e.get('role'), gpp=e.get('gramsPerPiece'),
                         flags=e.get('flags', ()), approved=e.get('approved', True), notes=e.get('notes'))
            if e['key'] in BY_KEY:
                continue
            catalog.I(e['key'], e['en'], e['ar'], e['cat'], e['shop'], e['unit'], e['kcal'], e['p'], e['c'], e['f'], e['fib'], e.get('kws', []),
                      role=e.get('role'), gpp=e.get('gpp'), fin=e.get('fin', False), flags=e.get('flags', ()), approved=e.get('approved', True),
                      notes=e.get('notes'), pantry=e.get('pantry', ()))
            BY_KEY[e['key']] = catalog.CATALOG[-1]


def merge_library_details(dishes):
    byid = {d['id']: d for d in dishes}
    n = 0
    for p in sorted(HERE.glob('library_detail_part*.json')):
        for part in json.loads(p.read_text(encoding='utf8')):
            d = byid.get(part.get('id'))
            if d is None:
                print('  WARNING: %s: unknown dish id %r' % (p.name, part.get('id')))
                continue
            for k, v in part.items():
                if k == 'id':
                    continue
                if k not in DETAIL_FIELDS:
                    print('  WARNING: %s %s: ignored field %s' % (p.name, d['id'], k))
                    continue
                if k == 'ingredients':
                    lines = []
                    for l in v:
                        l = dict(l)
                        e = BY_KEY.get((l.get('ingredientId') or 'ing-')[4:])
                        if e is None:
                            print('  WARNING: %s %s: unknown ingredientId %s' % (p.name, d['id'], l.get('ingredientId')))
                        else:
                            l.setdefault('name', e['en'])
                            if e['fin']:
                                l.setdefault('finisher', True)
                        lines.append(l)
                    v = lines
                elif k == 'steps':
                    v = [make_step(t) if isinstance(t, str) else t for t in v]
                    for st in v:
                        if re.match(r'Heat the (oven|air fryer)', st['text']):
                            st.pop('tempC', None)
                d[k] = v
            if 'ingredients' in part:
                d.update(per_portion(d['ingredients']))
            if d.get('status') == 'want_to_try' and 'steps' in part:
                pass
            n += 1
    for did, extra in EXTRA_TAGS.items():
        byid[did]['tags'] = list(dict.fromkeys(byid[did]['tags'] + extra))
    return n


# Tags added after the detail parts replaced the tag list (audit round 1): near-duplicate variant groups (the planner never
# puts two dishes of one variant group in the same week; the library lists both) and Friday-only long roasts.
EXTRA_TAGS = {
    'dish-lib-main-114': ['variant:beef-pho'], 'dish-lib-soup-153': ['variant:beef-pho'],
    'dish-lib-main-035': ['variant:avgolemono'], 'dish-lib-soup-149': ['variant:avgolemono'],
    'dish-lib-main-038': ['variant:adana-kebab'],
    'dish-lib-main-093': ['variant:chimichurri-steak'], 'dish-lib-main-094': ['variant:chimichurri-steak'],
    'dish-lib-main-084': ['variant:fajita-bowl'], 'dish-lib-main-085': ['variant:fajita-bowl'],
    'dish-lib-main-043': ['friday_only'], 'dish-lib-main-052': ['friday_only'],
}


# =============================================================== Arabic (translations_ar.json)
_COOK_DAY = re.compile(r'^cook (?:day|next day|mon|tue|wed|thu|fri|sat|sun)\w*\s*(?:\((.*)\))?$', re.I)


def clean_label_notes(dishes):
    """freezer.labelNote is a plain note (thaw/storage hints). The app writes the real cook day and date
    itself, so fixed 'cook Tue' / 'cook day' / 'date' fragments are removed here."""
    for d in dishes:
        fz = d.get('freezer') or {}
        note = fz.get('labelNote')
        if not note:
            continue
        keep = []
        for seg in [x.strip() for x in note.split(' · ')]:
            if seg.lower() == 'date':
                continue
            m = _COOK_DAY.match(seg)
            if m:
                if m.group(1):
                    keep.append(m.group(1))
                continue
            seg = re.sub(r'^date;\s*', '', seg, flags=re.I)
            seg = re.sub(r'\s*;?\s*cook day\s*·?\s*date$', '', seg, flags=re.I)
            keep.append(seg)
        fz['labelNote'] = ' · '.join(k for k in keep if k)


def apply_arabic(dishes):
    """translations_ar.json: {dishId: {nameAr, steps: [str|null...], tasks: {taskId: str}}} -> textAr / titleAr / nameAr."""
    p = HERE / 'translations_ar.json'
    if not p.exists():
        return
    tr = json.loads(p.read_text(encoding='utf8'))
    for d in dishes:
        t = tr.get(d['id'])
        if not t:
            continue
        if t.get('nameAr') and not d.get('nameAr'):
            d['nameAr'] = t['nameAr']
        for i, s in enumerate(t.get('steps', [])):
            if s and i < len(d['steps']):
                d['steps'][i]['textAr'] = s
        tasks = dict(t.get('tasks', {}))
        tasks.setdefault('setout', 'قطّع خضار السلطة، وطلّع البروتين، وجهّز الشواية أو القلاية الهوائية')
        tasks.setdefault('cook', 'اطبخ العشا: ' + (d.get('nameAr') or d['name']))
        for task in d['prepTasks']:
            if task['id'] in tasks:
                task['titleAr'] = tasks[task['id']]


# =============================================================== main
def main():
    load_scout_ingredients()
    load_library_ingredients()
    sprint = load_sprint()
    pantry = run_py('pantry')
    subs = run_py('substitutions')
    people = build_people()
    ingredients = build_ingredients(pantry)
    substitutions = build_substitutions(subs)
    build_static_components()
    dinners = build_dinners(sprint)
    breakfasts = build_breakfasts()
    snacks = build_snacks()
    library = build_library()
    dishes = dinners + breakfasts + snacks + library
    merged = merge_library_details(library)
    print('library detail parts merged:', merged)
    for d in dishes:
        t = d['tags']
        eq = d.get('equipment') or ''
        if d['id'] in ('dish-a1', 'dish-b1', 'dish-x1', 'dish-br4') or (re.search(r'air fryer|oven', eq, re.I) and d['id'] != 'dish-b2' and d['source'] == 'sprint01'):
            pass
        if (re.search(r'air fryer|oven', eq, re.I) and d['id'] != 'dish-b2') or d['id'] == 'dish-br4':
            t.append('oven')
        if d['id'] in ('dish-a1', 'dish-b1', 'dish-x1', 'dish-br4'):
            t.append('passive')
        if re.search(r'kebab|kabab(?!gy)|kofta|kefta|joojeh|tawook|shish', d['name'], re.I) or d['id'] in ('dish-a6', 'dish-br7'):
            t.append('kebab')
        d['tags'] = list(dict.fromkeys(t))
    scouts = build_scout()
    ids = {d['id'] for d in dishes}
    for d in scouts:
        assert d['id'] not in ids, d['id']
    dishes += scouts
    apply_arabic(dishes)
    mise_components.apply(COMPONENTS)
    n_asm = mise_dishes.apply(dishes, COMPONENTS, nutrition, make_step)
    n_bf = mise_breakfast.apply(dishes, COMPONENTS, make_step)
    for d in dishes:
        if 'assembly' in d['tags']:
            assembly_nutrition(d, COMPONENTS)
    egg_report = mise_breakfast.add_eggs(dishes, COMPONENTS)
    mise_extra.apply(dishes, COMPONENTS, per_portion)
    mise_fixes2.apply(dishes, COMPONENTS, per_portion)
    arabic_polish.apply(dishes, list(COMPONENTS.values()))
    # R4-B14: cooked broth / vegetable bases that only carry a seafood label are not raw seafood (1 day, "freeze it today")
    for d in dishes:
        if d['id'] in ('dish-lib-main-063', 'dish-lib-main-070'):
            d['proteinType'] = 'mixed'
    # R8-U6: the three Adana kebabs are one variant group (the picker lists one, the planner never puts two in a week)
    for d in dishes:
        if d['id'] in ('dish-a6', 'dish-scout-adana-kebab') and 'variant:adana-kebab' not in d['tags']:
            d['tags'] = d['tags'] + ['variant:adana-kebab']
    clean_label_notes(dishes)
    label_notes_ar.apply(dishes)
    dish_text_ar.apply(dishes)
    print('assembly dishes:', n_asm, '| breakfasts:', n_bf)
    for k, v in egg_report.items():
        print('  BF', k, 'her P %.1f | him P %.1f | eggs %d' % v)
    comps = list(COMPONENTS.values())
    write('people.json', people)
    write('ingredients.json', ingredients)
    write('substitutions.json', substitutions)
    write('components.json', comps)
    write('dishes.json', dishes)
    print('people', len(people), '| ingredients', len(ingredients), '| substitutions', len(substitutions), '| components', len(comps), '| dishes', len(dishes),
          '(dinners %d, breakfasts %d, snacks %d, library %d, scout %d)' % (len(dinners), len(breakfasts), len(snacks), len(library), len(scouts)))
    print('library (rows, kept):', REPORT.get('lib_counts'))
    print('skipped library entries:', len(REPORT['skipped']))
    for s in REPORT['skipped']:
        print('  SKIP', s)
    for n in REPORT['notes']:
        print('  NOTE', n)


if __name__ == '__main__':
    main()
