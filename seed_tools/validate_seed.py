# -*- coding: utf-8 -*-
"""Validate assets/seed/*.json against lib/core/db/tables.dart and household rules. Exit code 1 on any error."""
import json, re, sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
ROOT = HERE.parent / 'jarz_kitchen'
SEED = ROOT / 'assets' / 'seed'
TABLES = ROOT / 'lib' / 'core' / 'db' / 'tables.dart'

FILES = {'people.json': 'People', 'ingredients.json': 'Ingredients', 'substitutions.json': 'Substitutions', 'components.json': 'Components', 'dishes.json': 'Dishes'}
errors = []


def err(msg):
    errors.append(msg)


def parse_tables():
    src = TABLES.read_text(encoding='utf8')
    tables = {}
    for m in re.finditer(r'class (\w+) extends Table(?: with Synced)? \{(.*?)\n\}', src, re.S):
        name, body = m.group(1), m.group(2)
        synced = 'with Synced' in m.group(0).split('{')[0]
        cols = {}
        for c in re.finditer(r'^\s*(\w+)Column get (\w+) => (.*?);', body, re.M):
            kind, cname, expr = c.groups()
            req = 'nullable()' not in expr and 'withDefault' not in expr and 'autoIncrement' not in expr
            key = cname[:-4] if cname.endswith('Json') else cname
            cols[key] = dict(kind=kind, json=cname.endswith('Json'), required=req)
        if synced:
            cols.update(id=dict(kind='Text', json=False, required=True), updatedAt=dict(kind='DateTime', json=False, required=False), deleted=dict(kind='Bool', json=False, required=False))
        tables[name] = cols
    return tables


ENUM = {
    ('Ingredients', 'category'): {'poultry', 'red_meat', 'seafood', 'dairy_eggs', 'produce', 'herbs', 'legumes', 'grains_carbs', 'nuts_seeds', 'oils_fats', 'spices', 'condiments', 'bakery', 'drinks', 'other'},
    ('Ingredients', 'defaultShop'): {'butcher', 'chicken_shop', 'fish_shop', 'grocery'}, ('Ingredients', 'unit'): {'g', 'ml', 'pc'},
    ('Ingredients', 'nutritionSource'): {'usda', 'off', 'egypt_table', 'approx', 'manual', None},
    ('Components', 'role'): {'protein', 'marinade', 'rub', 'sauce', 'side', 'salad', 'carb', 'garnish', 'base', 'drink', 'dressing', 'pickle', 'crunch', 'oil'},
    ('Dishes', 'mealType'): {'dinner', 'breakfast', 'snack', 'soup', 'side', 'drink'},
    ('Dishes', 'proteinType'): {'chicken', 'beef', 'lamb', 'fish', 'shrimp', 'seafood', 'eggs', 'legumes', 'dairy', 'mixed', 'veg', None},
    ('Dishes', 'difficulty'): {'easy', 'medium', 'hard'}, ('Dishes', 'status'): {'want_to_try', 'active', 'keep', 'tweak', 'drop'},
    ('Dishes', 'source'): {'sprint01', 'library_v5', 'imported', 'scout', 'manual'},
}
LINE_UNITS = {'g', 'ml', 'pc', 'tbsp', 'tsp', 'to_taste', None}
BAD_FLAGS = ('allergen:', 'no_', 'dislike:', 'her_excluded', 'unavailable', 'high_mercury', 'raw_fish')
TYPE_OK = {'Text': str, 'Real': (int, float), 'Int': int, 'Bool': bool, 'DateTime': str}


def load():
    data = {}
    for fn in FILES:
        p = SEED / fn
        try:
            data[fn] = json.loads(p.read_text(encoding='utf8'))
        except Exception as e:
            err('%s: invalid JSON/missing: %s' % (fn, e))
            continue
        if not isinstance(data[fn], list):
            err(fn + ': not a JSON array')
    return data


# R5-U9: Arabic summary / split note are stored inside the dish's service JSON by the seeder (no extra column, no sync schema change)
SEED_ONLY_DISH_KEYS = {'summaryAr', 'splitNoteAr', 'carbSideAr'}


def check_keys(fn, table, rows, cols):
    ids = set()
    for r in rows:
        rid = r.get('id')
        if rid in ids:
            err('%s: duplicate id %s' % (fn, rid))
        ids.add(rid)
        for k, v in r.items():
            if k not in cols:
                if table == 'Dishes' and k in SEED_ONLY_DISH_KEYS:
                    continue
                err('%s %s: key "%s" is not a column of %s' % (fn, rid, k, table))
                continue
            c = cols[k]
            if v is None:
                continue
            if c['json']:
                if not isinstance(v, (list, dict)):
                    err('%s %s: %s must be native JSON' % (fn, rid, k))
            elif not isinstance(v, TYPE_OK[c['kind']]) or (c['kind'] == 'Int' and isinstance(v, bool)):
                err('%s %s: %s has wrong type %r' % (fn, rid, k, type(v).__name__))
        for k, c in cols.items():
            if c['required'] and r.get(k) is None:
                err('%s %s: missing required column %s' % (fn, rid, k))
        for (t, col), allowed in ENUM.items():
            if t == table and col in r and r[col] not in allowed:
                err('%s %s: %s=%r not in enum' % (fn, rid, col, r[col]))
    return ids


def main():
    tables = parse_tables()
    data = load()
    if errors:
        return finish()
    ids = {}
    for fn, tb in FILES.items():
        ids[fn] = check_keys(fn, tb, data[fn], tables[tb])
    ings = {r['id']: r for r in data['ingredients.json']}
    comps = ids['components.json']
    bad_ing = {i for i, r in ings.items() if (not r['approved']) or any(f.startswith(BAD_FLAGS) for f in r.get('flags', []))}

    def check_lines(owner, lines, forbid):
        for l in lines:
            for k in l:
                if k not in ('ingredientId', 'name', 'qty', 'unit', 'note', 'noteAr', 'group', 'finisher', 'nameAr'):
                    err('%s: IngredientLine key %s' % (owner, k))
            if l.get('unit') not in LINE_UNITS:
                err('%s: bad line unit %r (%s)' % (owner, l.get('unit'), l.get('name')))
            iid = l.get('ingredientId')
            if iid is None:
                if not forbid:
                    err('%s: line "%s" has no ingredientId' % (owner, l.get('name')))
                continue
            if iid not in ings:
                err('%s: unknown ingredientId %s' % (owner, iid))
            elif forbid and iid in bad_ing:
                err('%s: contains excluded/unapproved ingredient %s' % (owner, iid))
            if not l.get('name'):
                err('%s: empty line name' % owner)

    for c in data['components.json']:
        check_lines('component ' + c['id'], c['ingredients'], True)
        for s in c['steps']:
            if not (isinstance(s, str) or (isinstance(s, dict) and s.get('text') and s.get('textAr') and set(s) <= {'text', 'textAr'})):
                err('component %s: step must be a string or {text, textAr}' % c['id'])
        check_lines('component ' + c['id'] + ' finish', c.get('finish') or [], True)
    from build_seed import violates
    unresolved = 0
    for d in data['dishes.json']:
        o = 'dish ' + d['id']
        check_lines(o, d['ingredients'], True)  # excluded ids are forbidden for every source (S32), not only library_v5
        if d['source'] == 'library_v5':
            unresolved += sum(1 for l in d['ingredients'] if 'ingredientId' not in l)
        # keyword exclusion scan over everything a cook would read
        scan = ' '.join([d['name'], ' '.join(l['name'] for l in d['ingredients']), ' '.join(s['text'] for s in d['steps'])])
        v = violates(scan)
        if v:
            err('%s: household exclusion keywords found: %s' % (o, v))
        for ref in d['components']:
            if ref['componentId'] not in comps:
                err('%s: unknown componentId %s' % (o, ref['componentId']))
            if not ({'role', 'componentId'} <= set(ref) <= {'role', 'componentId', 'qty', 'unit', 'note', 'noteAr', 'himOnly', 'optional'}):
                err('%s: bad component ref keys %s' % (o, sorted(ref)))
        tids = {t['id'] for t in d['prepTasks']}
        if len(tids) != len(d['prepTasks']):
            err(o + ': duplicate prepTask id')
        for t in d['prepTasks']:
            if t['who'] not in ('him', 'her', 'either') or t['when'] not in ('friday', 'saturday', 'day_before', 'cook_day', 'at_thaw') or t['kind'] not in ('hands', 'oven', 'burner', 'passive'):
                err('%s: bad prepTask enum %s' % (o, t['id']))
            for dep in t.get('dependsOn', []):
                if dep not in tids:
                    err('%s: prepTask %s depends on unknown %s' % (o, t['id'], dep))
        for s in d['steps']:
            if set(s) - {'text', 'textAr', 'minutes', 'timerLabel', 'timerLabelAr', 'tempC', 'makes'}:
                err('%s: bad step keys %s' % (o, set(s)))
            if s.get('timerLabel') and not s.get('timerLabelAr'):
                err('%s: step timer %r has no timerLabelAr' % (o, s['timerLabel']))
        for f in (d.get('service') or {}).get('fire', []):
            if f.get('timerLabel') and not f.get('timerLabelAr'):
                err('%s: fire timer %r has no timerLabelAr' % (o, f['timerLabel']))
        if set(d['freezer']) - {'freezable', 'acidAtThaw', 'labelNote', 'labelNoteAr', 'keepsDaysFridge'}:
            err(o + ': bad freezer keys')
        if set(d['safety']) - {'herTargetTempC', 'note', 'noteAr', 'wholeCut', 'hisMinC', 'hisMaxC'}:
            err(o + ': bad safety keys')
        if d['source'] == 'sprint01' and d['mealType'] == 'dinner' and d['kcalPerPortion'] is None:
            err(o + ': no nutrition')
    for d in data['dishes.json']:
        if d['source'] != 'library_v5':
            o = 'dish ' + d['id']
            if not d.get('nameAr'):
                err(o + ': no nameAr')
            for i, s in enumerate(d['steps']):
                if not s.get('textAr'):
                    err('%s: step %d has no textAr' % (o, i))
            for t in d['prepTasks']:
                if not t.get('titleAr'):
                    err('%s: prepTask %s has no titleAr' % (o, t['id']))
    import validate_service
    validate_service.run(data['dishes.json'], {c['id']: c for c in data['components.json']}, err)
    import validate_mise
    validate_mise.run(data, ings, err, check_lines, violates)
    import validate_audit
    validate_audit.run(data, ings, err)
    for p in data['people.json']:
        if p['id'] not in ('him', 'her'):
            err('people: bad id')
    print('validated: ingredients=%d components=%d dishes=%d (library lines without an ingredient id: %d)' % (len(ings), len(data['components.json']), len(data['dishes.json']), unresolved))
    return finish()


def finish():
    if errors:
        print('ERRORS (%d):' % len(errors))
        for e in errors[:int(__import__('os').environ.get('MAXERR', 80))]:
            print('  -', e)
        return 1
    print('OK: no errors')
    return 0


if __name__ == '__main__':
    sys.exit(main())
