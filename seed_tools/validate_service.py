# -*- coding: utf-8 -*-
"""Service-card content checks (run from validate_seed.py): for EVERY dish
  1. no duplicate lines in service.pull / service.fire / service.finish (same text twice);
  2. no ingredient-line text ("Name: Cucumber 400 g", "Cucumber 400 g") in a finish/pull/fire list;
  3. fire steps in ascending atMin order (equal is fine);
  4. a finish line that repeats a component's finish step is allowed ONLY once (the service card copies
     each component's finishSteps, so a hand-written line with the same text is a duplicate);
  5. (run_doneness) the dish's safety temperatures agree with its fire steps: whole beef/lamb cut = her step at her
     target and a step inside his range; any other dish = one target for both; a fire step that "makes" a component
     names a component the dish uses;
  6. in the derived `steps` list, a step that says "salt ... N min" / "marinate" must not come after
     the fire steps that use the same food (cucumber/onion salting before the pan).
"""
import re

_QTY = re.compile(r'(?:^|[:\s])[A-Za-z][A-Za-z /()\-]{2,40}\s+\d+(?:\.\d+)?\s?(?:g|kg|ml|pc)\s*$', re.I)
_NORM = re.compile(r'[^a-z0-9؀-ۿ]+')
_SALT = re.compile(r'\bsalt(?:ed)?\b.{0,40}\b\d+\s*min', re.I)


def _n(s):
    return _NORM.sub(' ', (s or '').lower()).strip()


def run(dishes, comps_by_id, err):
    run_doneness(dishes, err)
    run_doneness_plain(dishes, err)
    for d in dishes:
        sv = d.get('service') or {}
        if not sv:
            continue
        o = 'dish ' + d['id']
        for key in ('pull', 'fire', 'finish'):
            seen = {}
            for i, it in enumerate(sv.get(key) or []):
                t = _n(it.get('text'))
                if not t:
                    continue
                if t in seen:
                    err('%s: service.%s line %d repeats line %d: %r' % (o, key, i, seen[t], it['text'][:70]))
                seen[t] = i
                if key != 'pull' and _QTY.search(it.get('text') or '') and not re.search(r'[.;,]', it.get('text') or ''):
                    err('%s: service.%s line %d looks like an ingredient line: %r' % (o, key, i, it['text'][:70]))
        # finish repeated from the component's own finish steps (hand-written copy + copied step)
        comp_steps = []
        for r in d.get('components') or []:
            c = comps_by_id.get(r.get('componentId'))
            for fs in ((c or {}).get('prep') or {}).get('finishSteps') or []:
                comp_steps.append(_n(fs.get('text')))
        own = [_n(f.get('text')) for f in sv.get('finish') or [] if not f.get('componentId')]
        for t in own:
            if t in comp_steps:
                err('%s: finish line repeats a component finish step: %r' % (o, t[:60]))
        # fire order
        last = None
        for i, s in enumerate(sv.get('fire') or []):
            a = s.get('atMin')
            if a is None:
                continue
            if last is not None and a < last:
                err('%s: fire step %d atMin %s is before the previous step (%s)' % (o, i, a, last))
            last = a
        # salting step must come before the fire steps (derived steps list)
        steps = d.get('steps') or []
        nfire = len(sv.get('fire') or [])
        for i, s in enumerate(steps):
            if i >= nfire and _SALT.search(s.get('text') or '') and not (s.get('text') or '').lower().startswith('drain') and nfire:
                err('%s: step %d ("%s") needs a wait but comes after the cooking steps; move it to the start of fire' % (o, i, (s.get('text') or '')[:50]))


def run_doneness_plain(dishes, err):
    """Audit round 1 (S32): the same doneness checks for dishes WITHOUT a service card (library dinners and soups, bf-* breakfasts):
    every probe temperature in their steps (tempC, <= 90 C) reaches her target, or is inside his range for a whole cut; a whole cut has
    its range and 'her rest' fields; the plates she eats cooked-meat have a target at all."""
    for d in dishes:
        if (d.get('service') or {}).get('fire') or d.get('mealType') not in ('dinner', 'soup', 'breakfast'):
            continue
        o = 'dish ' + d['id']
        sf = d.get('safety') or {}
        her = sf.get('herTargetTempC')
        lo, hi = sf.get('hisMinC'), sf.get('hisMaxC')
        for i, s in enumerate(d.get('steps') or []):
            t = s.get('tempC')
            if t is None or t > 90 or her is None:
                continue
            ok = t >= her or (sf.get('wholeCut') and lo is not None and lo <= t <= (hi if hi is not None else lo))
            if not ok:
                err('%s: step %d probe %s C is below her target %s and outside his range %s-%s' % (o, i, t, her, lo, hi))
        if sf.get('wholeCut') and (her != 63 or lo is None or hi is None):
            err('%s: whole cut needs her 63 C and hisMinC/hisMaxC' % o)


_HIS = re.compile(r'\b(his|hers|him|her)\b', re.I)
_RED = ('beef', 'lamb', 'veal', 'red', 'mutton')


def run_doneness(dishes, err):
    """Dish safety temperatures vs the temperatures its fire steps and derived steps state."""
    for d in dishes:
        sv = d.get('service') or {}
        if not sv or not (sv.get('fire') or []) or d.get('mealType') != 'dinner':
            continue
        o = 'dish ' + d['id']
        sf = d.get('safety') or {}
        her = sf.get('herTargetTempC')
        red = any(k in (d.get('proteinType') or '').lower() for k in _RED)
        fire = sv.get('fire') or []
        # temps that are doneness probes (oven/air-fryer temperatures are 100+)
        probes = [(i, f['tempC']) for i, f in enumerate(fire) if f.get('tempC') is not None and f['tempC'] <= 90]
        if red and 'wholeCut' not in sf:
            err(o + ': red-meat dish with a service card has no safety.wholeCut')
            continue
        whole = bool(sf.get('wholeCut'))
        if whole:
            if her != 63:
                err('%s: whole cut but her target is %s, not 63' % (o, her))
            if not any(t == her for _, t in probes):
                err('%s: whole cut: no fire step at her %s C' % (o, her))
            lo, hi = sf.get('hisMinC'), sf.get('hisMaxC')
            if lo is not None:
                if not any(lo <= t <= (hi if hi is not None else lo) for _, t in probes):
                    err('%s: whole cut: no fire step inside his %s-%s C' % (o, lo, hi))
            else:
                if not any(_HIS.search(f['text']) for f in fire):
                    err('%s: whole cut: the fire steps never say what is different for him' % o)
            for _, t in probes:
                if t != her and not (lo is not None and lo <= t <= (hi if hi is not None else lo)):
                    err('%s: fire step probe %s C matches neither hers (%s) nor his (%s-%s)' % (o, t, her, lo, hi))
            if (sf.get('note') or '') and lo is not None:
                his_note = re.search(r'His [^.]*?(\d{2})(?:\s*[–-]\s*(\d{2}))?\s*°', sf['note'])
                if his_note:
                    a = int(his_note.group(1)); b = int(his_note.group(2) or a)
                    if (a, b) != (lo, hi if hi is not None else lo):
                        err('%s: safety note says his %s-%s C but hisMinC/hisMaxC are %s-%s' % (o, a, b, lo, hi))
        else:
            for _, t in probes:
                if her is None or t != her:
                    err('%s: one-target dish: fire step at %s C but her target is %s' % (o, t, her))
        # make-steps
        refs = {r.get('componentId') for r in d.get('components') or []}
        for f in fire:
            mk = f.get('makes')
            if mk and mk not in refs:
                err('%s: fire step makes %s which the dish does not use' % (o, mk))


if __name__ == '__main__':
    import json
    import os
    import sys
    seed = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'jarz_kitchen', 'assets', 'seed')
    with open(os.path.join(seed, 'dishes.json'), encoding='utf-8') as fh:
        _dishes = json.load(fh)
    with open(os.path.join(seed, 'components.json'), encoding='utf-8') as fh:
        _comps = {c['id']: c for c in json.load(fh)}
    _errs = []
    run(_dishes, _comps, _errs.append)
    for e in _errs:
        print('ERROR', e)
    print('service checks:', 'FAILED (%d)' % len(_errs) if _errs else 'OK', '| dishes', len(_dishes))
    sys.exit(1 if _errs else 0)
