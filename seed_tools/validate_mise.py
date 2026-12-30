# -*- coding: utf-8 -*-
"""CONTRACT_mise.md checks (sections 1, 2, 5, 6), called from validate_seed.main()."""
import re

FRESH_HERBS = {'ing-parsley', 'ing-cilantro', 'ing-mint', 'ing-dill', 'ing-basil', 'ing-chives', 'ing-oregano-fresh', 'ing-thyme', 'ing-rosemary'}
YOGURT = {'ing-greek-yogurt', 'ing-plain-yogurt', 'ing-labneh'}
STAPLES = {'ing-salt', 'ing-olive-oil', 'ing-water', 'ing-black-pepper', 'ing-garlic', 'ing-lemon-juice', 'ing-lime-juice', 'ing-onion', 'ing-avocado-oil', 'ing-cumin'}
ROLES = {'sauce', 'dressing', 'pickle', 'rub', 'marinade', 'garnish', 'crunch', 'oil', 'base', 'salad', 'side', 'protein', 'carb', 'drink'}
RESOURCES = {'hands', 'burner', 'oven', 'passive'}
WHO = {'him', 'her', 'either'}
MODES = {'grab', 'set_and_forget', 'fresh'}
APPLIANCES = {'oven', 'none', 'microwave', 'air_fryer', 'toaster', 'electric_grill', 'stove'}
GARLIC_OIL_IDS = ('chermoula', 'brasa-marinade', 'peri-peri-paste', 'garlic-confit', 'zhoug', 'chili-garlic', 'herb-oil', 'garlic-herb-butter')
COOKED_CHICKEN = ('roast-chicken', 'poached-chicken', 'shawarma-chicken', 'burrito-chicken')
LEGUME_BROTH = ('ful-medames', 'chickpeas-batch', 'hummus', 'bone-broth', 'soup-base')
CHILI_COOKED = ('peri-peri-sauce', 'shatta', 'harissa', 'cmp-tare')


def bound(c):
    """Max fridge days for the component as made, per contract section 5 (None = not bounded)."""
    cid, role = c['id'], c['role']
    ids = {l.get('ingredientId') for l in c['ingredients']}
    b = []
    if 'toum' in cid:
        b.append(14)
    if role == 'oil' or any(g in cid for g in GARLIC_OIL_IDS):
        b.append(4)
    if 'tahini' in cid and role in ('sauce', 'dressing') or cid in ('cmp-bulgogi-wrap-sauce', 'cmp-sesame-spinach'):
        b.append(5)
    if role in ('sauce', 'dressing') and ids & YOGURT:
        b.append(4)
    if any(x in cid for x in CHILI_COOKED):
        b.append(14)
    if role == 'pickle' and cid != 'cmp-preserved-lemons':
        b.append(21)
    if role == 'rub':
        b.append(60)
    if any(x in cid for x in LEGUME_BROTH):
        b.append(4)
    if any(x in cid for x in COOKED_CHICKEN):
        b.append(3)
    if role in ('dressing', 'sauce', 'marinade') and ids & FRESH_HERBS:
        b.append(3)
    if role == 'dressing' and 'toum' not in cid:
        b.append(7)
    if cid == 'cmp-greens-kit':
        b.append(5)
    if cid == 'cmp-cut-veg-kit':
        b.append(4)
    return min(b) if b else None


def run(data, ings, err, check_lines, violates):
    comps = {c['id']: c for c in data['components.json']}
    for c in comps.values():
        o = 'component ' + c['id']
        if not c.get('nameAr'):
            err(o + ': no nameAr')
        if c['role'] not in ROLES:
            err('%s: role %s' % (o, c['role']))
        for k in ('yieldQty', 'yieldUnit', 'prep', 'finish'):
            if c.get(k) is None:
                err('%s: missing %s' % (o, k))
        if c.get('yieldUnit') not in ('g', 'ml', 'pc') or not (isinstance(c.get('yieldQty'), (int, float)) and c['yieldQty'] > 0):
            err('%s: bad yield %r %r' % (o, c.get('yieldQty'), c.get('yieldUnit')))
        if c['freezable'] != (c.get('freezerDays') is not None):
            err('%s: freezable and freezerDays disagree' % o)
        fd = c.get('freezerDays')
        if fd is not None and not (isinstance(fd, int) and 7 <= fd <= 365):
            err('%s: freezerDays %r' % (o, fd))
        p = c.get('prep') or {}
        if set(p) - {'session', 'soakBefore'} != {'activeMin', 'passiveMin', 'resource', 'who', 'finishSteps', 'container', 'containerAr'}:
            err('%s: prep keys %s' % (o, sorted(p)))
        else:
            if p['resource'] not in RESOURCES or p['who'] not in WHO:
                err('%s: prep resource/who' % o)
            if not (isinstance(p['activeMin'], int) and isinstance(p['passiveMin'], int)) or p['activeMin'] < 1:
                err('%s: prep minutes' % o)
            if not p['container'] or not p['containerAr']:
                err('%s: container text' % o)
            if p.get('soakBefore') and (p['passiveMin'] < 240 or not any('soak' in (l.get('note') or '').lower() for l in c['ingredients'])):
                err('%s: soakBefore needs a soak of 4 h or more in passiveMin and a "soaked" ingredient note' % o)
            for fs in p['finishSteps']:
                if not fs.get('text') or not fs.get('textAr'):
                    err('%s: finishStep without Arabic' % o)
        if c.get('finish') and not p.get('finishSteps'):
            err('%s: finish lines but no finishSteps' % o)
        for l in c.get('finish') or []:
            if l.get('qty') is None:
                err('%s: finish line %s without qty' % (o, l.get('name')))
        mx = bound(c)
        if mx is not None and c['keepsDays'] > mx:
            err('%s: keepsDays %s exceeds the contract bound %s' % (o, c['keepsDays'], mx))
        if violates(' '.join([c['name']] + [l['name'] for l in c['ingredients']] + [l['name'] for l in c.get('finish') or []])):
            err(o + ': exclusion keyword')
    outliers = []
    for d in data['dishes.json']:
        tags = d['tags']
        if 'assembly' not in tags:
            continue
        o = 'dish ' + d['id']
        sv = d.get('service') or {}
        bf = 'breakfast_v2' in tags
        for k in ('activeMin', 'pull', 'fire', 'finish', 'herNote', 'herNoteAr'):
            if k not in sv:
                err('%s: service.%s missing' % (o, k))
        if set(sv) - {'activeMin', 'pull', 'fire', 'finish', 'herNote', 'herNoteAr', 'mode', 'appliance', 'waitMin', 'nightBefore', 'himPlate'}:
            err('%s: unknown service keys %s' % (o, sorted(sv)))
        hp = sv.get('himPlate')
        if hp is not None:
            if not bf:
                err(o + ': himPlate is for breakfasts only')
            elif not (isinstance(hp, dict) and hp.get('portions') in (1, 1.5, 2) and 0 <= hp.get('extraKcal', 0) <= 400):
                err(o + ': himPlate needs portions 1/1.5/2 and extraKcal 0-400')
        am = sv.get('activeMin')
        if not isinstance(am, int):
            err(o + ': service.activeMin')
        elif bf:
            if am > 3 and sv.get('mode') in ('grab', 'set_and_forget', 'fresh'):
                err('%s: breakfast activeMin %s > 3' % (o, am))
        elif am > 20 and 'chef_night' not in tags:
            err('%s: service.activeMin %s > 20 and not tagged chef_night' % (o, am))
        last = -1
        for s in sv.get('fire', []):
            if not isinstance(s.get('atMin'), int) or s['atMin'] < last:
                err('%s: fire atMin order' % o)
            last = s.get('atMin', last)
            if not s.get('text') or not s.get('textAr'):
                err('%s: fire step without Arabic' % o)
        for grp in ('pull', 'finish'):
            for s in sv.get(grp, []):
                if not s.get('text') or not s.get('textAr'):
                    err('%s: %s item without Arabic' % (o, grp))
                if s.get('componentId') and s['componentId'] not in comps:
                    err('%s: %s unknown componentId' % (o, grp))
        if not sv.get('fire'):
            err(o + ': empty fire')
        if bf:
            if sv.get('mode') not in MODES or sv.get('appliance') not in APPLIANCES or not isinstance(sv.get('waitMin'), int):
                err(o + ': breakfast mode/appliance/waitMin')
            if not isinstance(sv.get('nightBefore'), list) or any(not (x.get('text') and x.get('textAr')) for x in sv.get('nightBefore', [])):
                err(o + ': nightBefore')
            if d['mealType'] != 'breakfast' or not d['id'].startswith('dish-bf-'):
                err(o + ': breakfast id/mealType')
            for l in d['ingredients']:
                if l.get('ingredientId') == 'ing-egg':
                    err(o + ': egg in own ingredients (breakfasts are egg-free)')
            for r in d['components']:
                if r['componentId'] == 'cmp-boiled-eggs':
                    if not (r.get('himOnly') and 1 <= r.get('qty', 0) <= 3):
                        err(o + ': boiled eggs must be himOnly, 1-3')
                elif r.get('himOnly'):
                    err(o + ': himOnly on a non-egg ref')
            has_bread = any(l.get('ingredientId') in ('ing-tortilla', 'ing-saj-bread') for l in d['ingredients'])
            if has_bread != ('carb_day' in tags):
                err(o + ': carb_day tag must match bread/wrap/tortilla')
            if 'yogurt-bowl' in d['id'] and 'him_only' not in tags:
                err(o + ': yogurt bowl must be him_only')
            hp = 2 * d['proteinPerPortion'] + sum(6.3 * r['qty'] for r in d['components'] if r.get('himOnly'))
            if hp < 44:
                err('%s: his breakfast protein %.1f g < 45' % (o, hp))
            if not (22 <= d['proteinPerPortion'] <= 36):
                err('%s: her breakfast protein %.1f g outside 22-36' % (o, d['proteinPerPortion']))
        if not d.get('nameAr'):
            err(o + ': no nameAr')
        own_ids = {l.get('ingredientId') for l in d['ingredients']}
        for r in d['components']:
            c = comps.get(r['componentId'])
            if c is None:
                continue
            if 'qty' in r and r.get('unit') != c['yieldUnit']:
                err('%s: ref %s unit %s != yieldUnit %s' % (o, c['id'], r.get('unit'), c['yieldUnit']))
            if r.get('qty') is not None and r['qty'] <= 0:
                err('%s: ref qty' % o)
            if r.get('note') and not r.get('noteAr'):
                err('%s: ref note without noteAr' % o)
            distinct = {l.get('ingredientId') for l in c['ingredients']} - STAPLES - {None}
            if len(distinct) >= 3 and len(distinct & own_ids) >= max(3, int(0.6 * len(distinct))):
                err('%s: own ingredients repeat component %s' % (o, c['id']))
        for l in d['ingredients']:
            if (l.get('note') or '').startswith('scaled from'):
                err('%s: own line carries a scaled-from-component note' % o)
        for t in d['prepTasks']:
            if re.search(r'\b(make|mix|blend|whisk|chop) (the )?(chimichurri|toum|sauce|pickle|aji|chutney|tahini|salata|raita)', t['title'], re.I):
                err('%s: prep task makes a component: %s' % (o, t['title']))
        k = d.get('kcalPerPortion')
        if not bf and d['mealType'] == 'dinner' and k and not (400 <= k <= 850):
            outliers.append((d['id'], k, d.get('proteinPerPortion')))
        if bf and d['proteinPerPortion'] and (d['kcalPerPortion'] or 0) > 800:
            outliers.append((d['id'], d['kcalPerPortion'], d['proteinPerPortion']))
    for ol in outliers:
        print('  NOTE nutrition outlier (kcal per 1x portion outside 400-850): %s kcal=%s protein=%s' % ol)
    # coverage: all 15 sprint01 dinners + 25 scouts are assemblies
    asm = {d['id'] for d in data['dishes.json'] if 'assembly' in d['tags']}
    for d in data['dishes.json']:
        if d['mealType'] == 'dinner' and d['source'] in ('sprint01', 'scout') and d['id'] not in asm:
            err('dish %s: sprint01/scout dinner is not an assembly' % d['id'])
