# -*- coding: utf-8 -*-
"""Parser for the free-text ingredient strings of the Sprint 01 data files -> IngredientLine dicts."""
import re
from catalog import resolve, BY_KEY

FR = {'½': 0.5, '¼': 0.25, '¾': 0.75}


def _n(s):
    s = s.strip()
    return FR.get(s, None) if s in FR else float(s)


def cap(s):
    s = s.strip()
    return s[:1].upper() + s[1:] if s else s


def mk(name, qty=None, unit=None, note=None, group=None, key=None):
    """Build an IngredientLine dict. key = catalog key (auto-resolved from name when None)."""
    if key is None:
        key = resolve(name)
    d = {}
    if key:
        d['ingredientId'] = 'ing-' + key
    d['name'] = cap(name)
    if qty is not None:
        q = round(qty, 2)
        d['qty'] = int(q) if q == int(q) else q
    if unit:
        d['unit'] = unit
    if note:
        d['note'] = note
    if group:
        d['group'] = group
    if key and BY_KEY[key]['fin']:
        d['finisher'] = True
    return d


NUM = r'(\d+(?:\.\d+)?|[½¼¾])'


def parse_q(q):
    """Quantity text -> (qty, unit, note)."""
    q = q.strip().lstrip('≈').strip()
    bold = re.search(r'(\d+(?:\.\d+)?)\s*(g|ml)\s*(?:for\s+|is properly\s+)?bold', q)
    m = re.match(NUM + r'(?:\s*[–-]\s*' + NUM + r')?\s*(kg|g|ml|l\b)?\s*(head|heads)?', q)
    if not m:
        if re.match(r'a pinch', q):
            return None, 'to_taste', q
        return None, None, q
    lo, hi, unit, headw = m.group(1), m.group(2), m.group(3), m.group(4)
    qty = _n(hi) if hi else _n(lo)
    rest = q[m.end():].strip()
    if bold:
        qty = float(bold.group(1))
        rest = ('medium ' + str(lo) + ' g; ' if hi is None else '') + rest
        rest = re.sub(r'\s*\(?\s*\d+(?:\.\d+)?\s*g\s*(?:for\s+|is properly\s+)?bold\)?', '', rest).strip(' /;')
        rest = ('bold amount' + ('; ' + rest if rest else ''))
    if unit == 'kg':
        qty, unit = qty * 1000, 'g'
    if unit == 'l':
        qty, unit = qty * 1000, 'ml'
    if headw:
        unit = 'pc'
    if unit is None:
        unit = 'pc'
    rest = rest.strip(' ,;')
    return qty, unit, (rest or None)


SKIP = re.compile(r'^(ready in|reduces to|keeps )', re.I)


def parse_segment(seg, group=None, overrides=None):
    seg = seg.strip()
    if overrides and seg in overrides:
        return [dict(l, **({'group': group} if group and 'group' not in l else {})) for l in overrides[seg]]
    if SKIP.match(seg):
        return []
    # two items joined with ' + ' where both carry quantities
    if seg.count(' — ') >= 2 and ' + ' in seg:
        out = []
        for part in seg.split(' + '):
            out += parse_segment(part, group, overrides)
        return out
    m0 = re.match(r'^pinch of (.*)$', seg)
    if m0:
        return [mk(m0.group(1), None, 'to_taste', 'a pinch', group)]
    if ' — ' in seg:
        name, q = seg.split(' — ', 1)
        qty, unit, note = parse_q(q)
    else:
        m = re.match(r'^(.*?[a-z\)])\s+' + NUM + r'\s*(g|ml)\b(.*)$', seg)
        if m:
            name, qty, unit, note = m.group(1), _n(m.group(2)), m.group(3), m.group(4).strip(' ,;') or None
        else:
            name, qty, unit, note = seg, None, 'to_taste', None
    # name cleanup: "garlic, grated" -> name garlic + note
    nm_note = None
    if ',' in name:
        name, nm_note = name.split(',', 1)
        nm_note = nm_note.strip()
    # parentheses in name
    pm = re.search(r'\s*\(([^)]*)\)', name)
    if pm and not resolve(name.replace(pm.group(0), '')) is None:
        nm_note = (nm_note + '; ' if nm_note else '') + pm.group(1)
        name = name.replace(pm.group(0), '')
    key = resolve(name)
    note = '; '.join(x for x in [nm_note, note] if x) or None
    if unit == 'to_taste' and qty is None:
        pass
    return [mk(name.strip(), qty, unit, note, group, key)]


def parse_group(items, group, overrides=None):
    out = []
    for it in items:
        for seg in it.split(' · '):
            out += parse_segment(seg, group, overrides)
    return out
