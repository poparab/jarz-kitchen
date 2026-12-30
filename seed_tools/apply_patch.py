# -*- coding: utf-8 -*-
"""Merge catalog patch files into the seed, recompute nutrition, and validate on a COPY first.

    python seed_tools/apply_patch.py --check a.json b.json     # validate only, seed untouched
    python seed_tools/apply_patch.py --write a.json b.json     # validate on a copy, then write the seed

Patch file: {"dishes": [full dish objects], "components": [full component objects], "drop": ["dish-id", ...]}
A dish / component with a known id replaces the old one; a new id is appended. `drop` sets status 'drop'.

Nutrition: ingredient values of bone-in and whole items are already per 100 g AS PURCHASED (catalog.py), so no edible
share is applied here. Dinners and soups are split over 3 portions and are always recomputed, unless the dish id is in
MANUAL (fat is trimmed or skimmed off, so the raw sum is too high). Breakfast numbers are kept as written in the patch
(her plate); the plain sum over 2 portions is printed as a cross-check.
"""
import json
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
SEED = HERE.parent / 'jarz_kitchen' / 'assets' / 'seed'
MANUAL = {'dish-c-short-ribs', 'dish-lib-main-043', 'dish-lib-main-025', 'dish-c-kabab-halla'}
VALIDATORS = ('validate_seed.py', 'validate_service.py')  # validate_seed also runs the audit and mise rules


def load(p):
    return json.loads(Path(p).read_text(encoding='utf-8'))


def totals(lines, ings):
    t = dict(kcal=0.0, p=0.0, c=0.0, f=0.0)
    for l in lines or []:
        i, q = ings.get(l.get('ingredientId')), l.get('qty')
        if not i or q is None or i.get('kcal100') is None:
            continue
        g = q if l.get('unit') in ('g', 'ml') else q * i['gramsPerPiece'] if l.get('unit') == 'pc' and i.get('gramsPerPiece') else 0
        for k, col in (('kcal', 'kcal100'), ('p', 'protein100'), ('c', 'carbs100'), ('f', 'fiber100')):
            t[k] += (i.get(col) or 0) * g / 100
    return t


def per_portion(d, comps, ings, n):
    t = totals(d.get('ingredients'), ings)
    for r in d.get('components') or []:
        if r.get('himOnly'):
            continue
        c = comps[r['componentId']]
        share = r['qty'] / c['yieldQty'] if r.get('qty') and c.get('yieldQty') else 1.0
        a, b = totals(c.get('ingredients'), ings), totals(c.get('finish'), ings)
        for k in t:
            t[k] += a[k] * share + b[k]
    return {k: v / n for k, v in t.items()}


def merge(patches):
    dishes, comps = load(SEED / 'dishes.json'), load(SEED / 'components.json')
    ings = {i['id']: i for i in load(SEED / 'ingredients.json')}
    touched = []
    for p in patches:
        for key, rows in (('dishes', dishes), ('components', comps)):
            at = {r['id']: i for i, r in enumerate(rows)}
            for new in p.get(key) or []:
                if new['id'] in at:
                    rows[at[new['id']]] = new
                else:
                    at[new['id']] = len(rows)
                    rows.append(new)
                if key == 'dishes':
                    touched.append(new['id'])
        for i in p.get('drop') or []:
            hit = [d for d in dishes if d['id'] == i]
            if not hit:
                raise SystemExit('drop: unknown dish ' + i)
            hit[0]['status'] = 'drop'
    by = {c['id']: c for c in comps}
    for d in dishes:
        if d['status'] == 'drop':
            continue
        if d['mealType'] in ('dinner', 'soup') and d['id'] not in MANUAL:
            n = per_portion(d, by, ings, 3)
            old = d.get('kcalPerPortion')
            d.update(kcalPerPortion=round(n['kcal']), proteinPerPortion=round(n['p'], 1), carbsPerPortion=round(n['c'], 1), fiberPerPortion=round(n['f'], 1))
            if old != d['kcalPerPortion']:
                print('  kcal %s: %s -> %s' % (d['id'], old, d['kcalPerPortion']))
        elif d['id'] in touched:
            n = per_portion(d, by, ings, 2 if d['mealType'] == 'breakfast' else 3)
            print('  check %s: written %s kcal / %s g, plain sum %d / %d' % (d['id'], d.get('kcalPerPortion'), d.get('proteinPerPortion'), n['kcal'], n['p']))
    return dishes, comps


def dump(path, rows, like):
    raw = like.read_text(encoding='utf-8')
    ind = len(raw.split('\n', 2)[1]) - len(raw.split('\n', 2)[1].lstrip()) if '\n' in raw else None
    path.write_text(json.dumps(rows, ensure_ascii=False, indent=ind or None) + ('\n' if raw.endswith('\n') else ''), encoding='utf-8', newline='\n')


def main():
    mode, files = sys.argv[1], sys.argv[2:]
    if mode not in ('--check', '--write'):
        raise SystemExit(__doc__)
    dishes, comps = merge([load(f) for f in files])
    bad = False
    with tempfile.TemporaryDirectory() as td:
        t = Path(td)
        shutil.copytree(HERE, t / 'seed_tools', ignore=shutil.ignore_patterns('__pycache__', '.pytest_cache'))
        shutil.copytree(SEED, t / 'jarz_kitchen' / 'assets' / 'seed')
        shutil.copytree(HERE.parent / 'jarz_kitchen' / 'lib' / 'core' / 'db', t / 'jarz_kitchen' / 'lib' / 'core' / 'db')
        s = t / 'jarz_kitchen' / 'assets' / 'seed'
        dump(s / 'dishes.json', dishes, SEED / 'dishes.json')
        dump(s / 'components.json', comps, SEED / 'components.json')
        for v in VALIDATORS:
            r = subprocess.run([sys.executable, str(t / 'seed_tools' / v)], capture_output=True, text=True, encoding='utf-8', errors='replace')
            out = (r.stdout + r.stderr).strip()
            print('== %s exit %d' % (v, r.returncode))
            if r.returncode:
                bad = True
                print(out[-6000:])
    if bad:
        raise SystemExit('NOT VALID: seed untouched')
    if mode == '--write':
        dump(SEED / 'dishes.json', dishes, SEED / 'dishes.json')
        dump(SEED / 'components.json', comps, SEED / 'components.json')
        print('written')


if __name__ == '__main__':
    sys.stdout.reconfigure(encoding='utf-8')
    main()
