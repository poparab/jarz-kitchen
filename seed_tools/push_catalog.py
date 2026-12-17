# -*- coding: utf-8 -*-
"""Push dish / component changes from the seed files to the live backend, with NO app release.

    python seed_tools/push_catalog.py --dry-run          # diff summary only
    python seed_tools/push_catalog.py                    # push changed / new rows
    python seed_tools/push_catalog.py --only dish-c-beef-burger --only cmp-tare
    python seed_tools/push_catalog.py --status-id dish-x   # also push the seed status of that dish
    python seed_tools/push_catalog.py --force-id dish-lib-main-004   # content of a library/manual dish

How it works
  1. Runs seed_tools/validate_seed.py; refuses to continue if it fails.
  2. Reads the server's dishes + components over ssh (`docker exec jk-db psql`, read-only SELECT).
  3. Compares every seed row with the server row (semantically: JSON is parsed, numbers compared as numbers).
  4. Writes only changed / new rows, with updated_at = now() (UTC, whole seconds), in ONE transaction. Existing rows
     keep their household_id, status, tweak notes, photo and source (like the app's own seed refresh does).
     Never touches plan, ratings, freezer, or any other table.
  5. Records the push time as `stamp` in assets/seed/catalog_meta.json; the app's seeder uses it so a bundled seed can
     never overwrite a row that is newer than the stamp (see seeder.dart).

Skipped, with a report: a dish saved in the app's editor (service_json.userEdited) or with status 'keep'; a dish that is
not seed-owned (source other than sprint01 / scout / dish-bf-*; library_v5 and manual dishes) unless --force-id;
a component the server changed after the last push in the local log (unless --force-id). A concurrent change of a row
between our read and write also makes that row be skipped (optimistic check on updated_at; the whole push is rolled back).

Transport: SQL on stdin of one ssh call. All values travel as JSON inside random-tag dollar quotes (a tag that does not
occur in the payload), loaded with jsonb_populate_recordset: no value is ever spliced into SQL by string building.
Env: HOST (ubuntu@13.36.132.13), KEY (path to the pem), DB_CONTAINER (jk-db).
"""
import argparse
import json
import os
import secrets
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent / 'jarz_kitchen'
SEED = ROOT / 'assets' / 'seed'
LOG = HERE / 'push_catalog.log.jsonl'

HOST = os.environ.get('HOST', 'ubuntu@13.36.132.13')
KEY = os.environ.get('KEY', 'C:/ERPNext/jarz_pos_mobile/ERPNext-stg.pem')
DB = os.environ.get('DB_CONTAINER', 'jk-db')

# column spec: seed key -> (column, kind). kind: s text (null when absent), sd text (absent = keep), i/in int, d/dn float, b bool, j json
DISH = {
    'name': ('name', 'sd'), 'nameAr': ('name_ar', 's'), 'mealType': ('meal_type', 'sd'), 'proteinType': ('protein_type', 's'),
    'tradition': ('tradition', 's'), 'heat': ('heat', 'i'), 'difficulty': ('difficulty', 'sd'), 'activeMin': ('active_min', 'n'),
    'totalMin': ('total_min', 'n'), 'status': ('status', 'sd'), 'source': ('source', 'sd'), 'sourceUrl': ('source_url', 's'),
    'equipment': ('equipment', 's'), 'summary': ('summary', 's'), 'components': ('components_json', 'j'),
    'ingredients': ('ingredients_json', 'j'), 'steps': ('steps_json', 'j'), 'prepTasks': ('prep_tasks_json', 'j'),
    'freezer': ('freezer_json', 'j'), 'safety': ('safety_json', 'j'), 'splitNote': ('split_note', 's'), 'carbSide': ('carb_side', 's'),
    'kcalPerPortion': ('kcal_per_portion', 'f'), 'proteinPerPortion': ('protein_per_portion', 'f'),
    'carbsPerPortion': ('carbs_per_portion', 'f'), 'fiberPerPortion': ('fiber_per_portion', 'f'), 'costNote': ('cost_note', 's'),
    'photoUrl': ('photo_url', 's'), 'tags': ('tags_json', 'j'), 'tweakNotes': ('tweak_notes', 's'),
}
DISH_DEFAULTS = {'heat': 1, 'difficulty': 'easy', 'status': 'active', 'source': 'manual', 'components_json': '[]',
                 'ingredients_json': '[]', 'steps_json': '[]', 'prep_tasks_json': '[]', 'freezer_json': '{}',
                 'safety_json': '{}', 'tags_json': '[]', 'service_json': '{}'}
# the app's seed refresh never overwrites these on an existing dish
DISH_KEEP = {'status', 'tweak_notes', 'photo_url', 'source', 'source_url'}
COMP = {
    'name': ('name', 'sd'), 'nameAr': ('name_ar', 's'), 'role': ('role', 'sd'), 'ingredients': ('ingredients_json', 'j'),
    'steps': ('steps_json', 'j'), 'keepsDays': ('keeps_days', 'n'), 'freezable': ('freezable', 'b'), 'heat': ('heat', 'i'),
    'notes': ('notes', 's'), 'freezerDays': ('freezer_days', 'n'), 'yieldQty': ('yield_qty', 'f'), 'yieldUnit': ('yield_unit', 's'),
    'finish': ('finish_json', 'j'), 'prep': ('prep_json', 'j'),
}
COMP_DEFAULTS = {'role': 'sauce', 'ingredients_json': '[]', 'steps_json': '[]', 'freezable': False, 'heat': 0,
                 'finish_json': '[]', 'prep_json': '{}'}
NULLABLE_KINDS = ('s', 'n', 'f')


def jtext(v):
    return json.dumps(v, ensure_ascii=False, separators=(',', ':'))


def service_of(m):
    """Seed dish -> service_json value (Arabic summary / split / carb notes folded in, like the seeder)."""
    extra = {k: m[k] for k in ('summaryAr', 'splitNoteAr', 'carbSideAr') if isinstance(m.get(k), str) and m[k].strip()}
    if 'service' not in m and not extra:
        return None
    base = dict(m['service']) if isinstance(m.get('service'), dict) else {}
    base.update(extra)
    return base


def seed_row(table, m):
    """Seed JSON -> {column: value} for the columns the seed sets (absent keys are missing, like the seeder's Value.absent)."""
    spec = DISH if table == 'dishes' else COMP
    out = {}
    for key, (col, kind) in spec.items():
        v = m.get(key)
        if kind in NULLABLE_KINDS:
            out[col] = None if v is None else (float(v) if kind == 'f' else (int(round(v)) if kind == 'n' else str(v)))
        elif v is None:
            continue
        elif kind == 'j':
            out[col] = jtext(v)
        elif kind in ('i',):
            out[col] = int(round(v))
        else:
            out[col] = v
    if table == 'dishes':
        svc = service_of(m)
        if svc is not None:
            out['service_json'] = jtext(svc)
    return out


def same(kind_col, a, b):
    if a is None or b is None:
        return a is None and b is None
    if kind_col.endswith('_json'):
        try:
            return json.loads(a) == json.loads(b)
        except (TypeError, ValueError):
            return a == b
    if isinstance(a, (int, float)) and isinstance(b, (int, float)) and not isinstance(a, bool):
        return abs(float(a) - float(b)) < 1e-9
    return a == b


def ssh(args, stdin=None, timeout=300):
    cmd = ['ssh', '-i', KEY, '-o', 'StrictHostKeyChecking=no', '-o', 'BatchMode=yes', HOST] + args
    r = subprocess.run(cmd, input=stdin, capture_output=True, text=True, encoding='utf-8', timeout=timeout)
    if r.returncode != 0:
        raise SystemExit('ssh/psql failed (exit %d): %s' % (r.returncode, r.stderr.strip()[:600]))
    return r.stdout


def psql(sql_stdin, tuples=True):
    flags = ['-v', 'ON_ERROR_STOP=1', '-U', 'postgres', '-d', 'postgres', '-X'] + (['-At'] if tuples else [])
    return ssh(['docker', 'exec', '-i', DB, 'psql'] + flags, stdin=sql_stdin)


def fetch_server(table):
    out = psql("select coalesce(json_agg(to_jsonb(t)),'[]'::json) from public.%s t;\n" % table)
    rows = json.loads(out.strip().splitlines()[-1])
    return {r['id']: r for r in rows}


def tag_for(payload):
    while True:
        t = 'p' + secrets.token_hex(6)
        if t not in payload:
            return t


def dq(payload):
    t = tag_for(payload)
    return '$%s$%s$%s$' % (t, payload, t)


def is_seed_owned(row):
    return row['source'] in ('sprint01', 'scout') or row['id'].startswith('dish-bf-')


def load_log():
    last = {}
    if LOG.exists():
        for line in LOG.read_text(encoding='utf-8').splitlines():
            try:
                e = json.loads(line)
            except ValueError:
                continue
            last['_at'] = e.get('at')
    return last.get('_at')


def plan(table, seed_rows, server, args, last_push):
    inserts, updates, skipped, same_n = [], [], [], 0
    spec_defaults = DISH_DEFAULTS if table == 'dishes' else COMP_DEFAULTS
    for m in seed_rows:
        rid = m['id']
        if args.only and rid not in args.only:
            continue
        want = seed_row(table, m)
        srv = server.get(rid)
        if srv is None:
            row = dict(spec_defaults)
            row.update(want)
            row['id'] = rid
            inserts.append(row)
            continue
        forced = rid in args.force_id
        keep = DISH_KEEP if table == 'dishes' else set()
        if table == 'dishes' and rid in args.status_id:
            keep = keep - {'status'}
        diff = {c: v for c, v in want.items() if c not in keep and not same(c, v, srv.get(c))}
        if not diff:
            same_n += 1
            continue
        if table == 'dishes':
            try:
                edited = bool(json.loads(srv['service_json'] or '{}').get('userEdited'))
            except ValueError:
                edited = False
            if (edited or srv['status'] == 'keep') and not forced:
                skipped.append((rid, 'edited in the app' if edited else "status 'keep'"))
                continue
            if not is_seed_owned(srv) and not forced:
                skipped.append((rid, 'library/manual dish (use --force-id)'))
                continue
        elif last_push and str(srv['updated_at']) > last_push and not forced:
            skipped.append((rid, 'server row newer than the last push (changed in the app?)'))
            continue
        patch = {'id': rid, 'expect': str(srv['updated_at'])}
        patch.update({c: v for c, v in diff.items()})
        updates.append(patch)
    return inserts, updates, skipped, same_n


def build_script(sections):
    """sections: list of (table, inserts, updates). One transaction; stamp = transaction time truncated to the second."""
    out = ["\\set ON_ERROR_STOP on\nBEGIN;\n",
           "CREATE TEMP TABLE stamp AS SELECT date_trunc('second', now()) AS ts;\n",
           "CREATE TEMP TABLE hh AS SELECT household_id FROM public.dishes GROUP BY household_id;\n",
           "DO $one$ BEGIN IF (SELECT count(*) FROM hh) <> 1 THEN RAISE EXCEPTION 'expected exactly one household'; END IF; END $one$;\n"]
    for table, inserts, updates in sections:
        spec = DISH if table == 'dishes' else COMP
        all_cols = [c for c, _ in spec.values()] + (['service_json'] if table == 'dishes' else [])
        if inserts:
            colist = ', '.join(['id', 'household_id', 'updated_at'] + all_cols)
            sel = ', '.join(['r.id', '(SELECT household_id FROM hh)', '(SELECT ts FROM stamp)'] + ['r.' + c for c in all_cols])
            out.append("INSERT INTO public.%s (%s) SELECT %s FROM jsonb_populate_recordset(null::public.%s, %s::jsonb) r;\n"
                       % (table, colist, sel, table, dq(jtext(inserts))))
        if updates:
            recs = [{k: v for k, v in u.items() if k != 'expect'} for u in updates]
            expect = {u['id']: u['expect'] for u in updates}
            has = {u['id']: sorted(c for c in u if c not in ('id', 'expect')) for u in updates}
            cols = sorted({c for ids in has.values() for c in ids})
            sets = ', '.join("%s = CASE WHEN h.cols ? '%s' THEN u.%s ELSE d.%s END" % (c, c, c, c) for c in cols)
            out.append("CREATE TEMP TABLE u_%s AS SELECT * FROM jsonb_populate_recordset(null::public.%s, %s::jsonb);\n" % (table, table, dq(jtext(recs))))
            out.append("CREATE TEMP TABLE h_%s AS SELECT key AS id, value AS cols FROM jsonb_each(%s::jsonb);\n" % (table, dq(jtext(has))))
            out.append("CREATE TEMP TABLE e_%s AS SELECT key AS id, (value #>> '{}')::timestamptz AS expect FROM jsonb_each(%s::jsonb);\n" % (table, dq(jtext(expect))))
            out.append(
                "DO $upd$ DECLARE n int; BEGIN\n"
                "UPDATE public.%(t)s d SET %(sets)s, updated_at = (SELECT ts FROM stamp)\n"
                "FROM u_%(t)s u JOIN h_%(t)s h ON h.id = u.id JOIN e_%(t)s e ON e.id = u.id\n"
                "WHERE d.id = u.id AND d.updated_at = e.expect;\n"
                "GET DIAGNOSTICS n = ROW_COUNT;\n"
                "IF n <> %(n)d THEN RAISE EXCEPTION 'update count mismatch on %(t)s: %% of %(n)d', n; END IF; END $upd$;\n"
                % {'t': table, 'sets': sets, 'n': len(updates)})
    out.append("SELECT 'STAMP=' || to_char((SELECT ts FROM stamp) AT TIME ZONE 'utc', 'YYYY-MM-DD\"T\"HH24:MI:SS\"Z\"');\n")
    out.append("COMMIT;\n")
    return ''.join(out)


def main():
    sys.stdout.reconfigure(encoding='utf-8', errors='replace')
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--dry-run', action='store_true')
    ap.add_argument('--only', action='append', default=[], help='push only this id (repeatable)')
    ap.add_argument('--status-id', action='append', default=[], help="also push the seed status of this dish")
    ap.add_argument('--force-id', action='append', default=[], help='push this id even if it is skipped by a safety rule')
    ap.add_argument('--stamp-only', action='store_true', help='no DB write: when seed == server, record the server\'s newest updated_at as the stamp')
    ap.add_argument('--no-validate', action='store_true', help='(testing only)')
    ap.add_argument('--seed-dir', default=str(SEED))
    args = ap.parse_args()
    seed_dir = Path(args.seed_dir)
    meta = seed_dir / 'catalog_meta.json'

    if not args.no_validate:
        r = subprocess.run([sys.executable, str(HERE / 'validate_seed.py')], capture_output=True, text=True, encoding='utf-8')
        if r.returncode != 0:
            print(r.stdout[-3000:], r.stderr[-1000:])
            raise SystemExit('validate_seed.py failed: nothing pushed')
        print(r.stdout.strip().splitlines()[-2] if r.stdout.strip() else 'validators ok')

    dishes = json.loads((seed_dir / 'dishes.json').read_text(encoding='utf-8'))
    comps = json.loads((seed_dir / 'components.json').read_text(encoding='utf-8'))
    last_push = load_log()
    sections, total, newest = [], 0, ''
    for table, rows in (('components', comps), ('dishes', dishes)):
        server = fetch_server(table)
        ins, upd, skipped, same_n = plan(table, rows, server, args, last_push)
        newest = max([newest] + [str(r['updated_at']) for r in server.values()])
        print('%s: %d seed rows, %d unchanged, %d new, %d changed, %d skipped' % (table, len(rows), same_n, len(ins), len(upd), len(skipped)))
        for rid, why in skipped:
            print('   skipped %s: %s' % (rid, why))
        for u in upd:
            print('   change %s: %s' % (u['id'], ', '.join(c for c in u if c not in ('id', 'expect'))))
        for i in ins:
            print('   new %s (%s)' % (i['id'], i.get('name')))
        sections.append((table, ins, upd))
        total += len(ins) + len(upd)
    if args.stamp_only:
        if total:
            raise SystemExit('--stamp-only needs seed == server (%d row(s) differ): push first' % total)
        stamp = datetime.fromisoformat(newest).astimezone(timezone.utc).strftime('%Y-%m-%dT%H:%M:%SZ')
        meta.write_text(json.dumps({'stamp': stamp, 'note': 'written by push_catalog.py; the seeder never overwrites a row newer than this'}, indent=1) + '\n', encoding='utf-8')
        print('Seed equals server. Stamp %s written to %s' % (stamp, meta))
        return 0
    if total == 0:
        print('Nothing to push.')
        return 0
    if args.dry_run:
        print('Dry run: %d row(s) would be written; nothing sent.' % total)
        return 0
    out = psql(build_script(sections))
    stamp = next((l.split('=', 1)[1] for l in out.splitlines() if l.startswith('STAMP=')), None)
    if not stamp:
        raise SystemExit('push finished without a stamp; check the server: ' + out[-300:])
    meta.write_text(json.dumps({'stamp': stamp, 'note': 'written by push_catalog.py; the seeder never overwrites a row newer than this'}, indent=1) + '\n', encoding='utf-8')
    entry = {'at': datetime.now(timezone.utc).strftime('%Y-%m-%d %H:%M:%S+00'), 'stamp': stamp, 'rows': total,
             'ids': [r['id'] for _, i, u in sections for r in (i + u)]}
    with LOG.open('a', encoding='utf-8') as f:
        f.write(json.dumps(entry, ensure_ascii=False) + '\n')
    print('Pushed %d row(s) at %s. catalog_meta.json updated: commit it with the seed files.' % (total, stamp))
    return 0


if __name__ == '__main__':
    sys.exit(main())
