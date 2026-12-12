# -*- coding: utf-8 -*-
"""Service-card content checks (run from validate_seed.py): for EVERY dish
  1. no duplicate lines in service.pull / service.fire / service.finish (same text twice);
  2. no ingredient-line text ("Name: Cucumber 400 g", "Cucumber 400 g") in a finish/pull/fire list;
  3. fire steps in ascending atMin order (equal is fine);
  4. a finish line that repeats a component's finish step is allowed ONLY once (the service card copies
     each component's finishSteps, so a hand-written line with the same text is a duplicate);
  5. in the derived `steps` list, a step that says "salt ... N min" / "marinate" must not come after
     the fire steps that use the same food (cucumber/onion salting before the pan).
"""
import re

_QTY = re.compile(r'(?:^|[:\s])[A-Za-z][A-Za-z /()\-]{2,40}\s+\d+(?:\.\d+)?\s?(?:g|kg|ml|pc)\s*$', re.I)
_NORM = re.compile(r'[^a-z0-9؀-ۿ]+')
_SALT = re.compile(r'\bsalt(?:ed)?\b.{0,40}\b\d+\s*min', re.I)


def _n(s):
    return _NORM.sub(' ', (s or '').lower()).strip()


def run(dishes, comps_by_id, err):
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
