# -*- coding: utf-8 -*-
"""Arabic version of freezer.labelNote (R4-U5): the thaw/storage note on a bag card must not stay English in the
Arabic app. Notes built from the standard pieces ("<lead> · 750 g · him 2/3, her 1/3 · add 30 g lemon juice at thaw")
are translated piece by piece; a lead or piece that is not in the tables makes the whole note fall back to no
labelNoteAr, and validate_audit.rule_label_note_ar then names the dish."""
import re

LEADS = {
    'Peeled shrimp': 'جمبري مقشّر', 'Adana logs': 'أصابع أضنة', 'Adana logs on skewers': 'أصابع أضنة على أسياخ',
    'Thigh skewers': 'أسياخ وراك فراخ', 'Yakitori pieces, salted': 'قطع ياكيتوري متبّلة بالملح',
    'Aleppo lamb kebab': 'كباب حلبي ضاني', 'Lamb kofta fingers': 'أصابع كفتة ضاني', 'Syrian kafta': 'كفتة سورية',
    'Beef kofta': 'كفتة بقري', 'Adana lamb': 'أضنة ضاني', 'Kofta logs on skewers': 'أصابع كفتة على أسياخ',
    'Koobideh logs on skewers': 'أصابع كوبيدة على أسياخ',
    'Tenderloin medallions · salted'.split(' · ')[0]: 'ميدالية تندرلوين',
    'Tawook cubes in yogurt marinade (no lemon)': 'مكعبات شيش طاووق في تتبيلة الزبادي (من غير ليمون)',
    'Peri-peri thighs': 'وراك بيري بيري', 'Brasa leg quarters': 'أوراك براسا', 'Lamb chops': 'ريش ضاني',
    'Joojeh in saffron marinade (no lemon)': 'جوجه في تتبيلة الزعفران (من غير ليمون)',
    'Joojeh in saffron yogurt (no lemon)': 'جوجه في زبادي بالزعفران (من غير ليمون)',
    'Sea bass + chermoula (no lemon)': 'قاروص مع الشرمولة (من غير ليمون)', 'Bulgogi beef': 'لحمة بولجوجي',
    'Bulgogi beef slices': 'شرائح لحمة بولجوجي', 'Tandoori thighs': 'وراك تندوري', 'Pollo asado thighs': 'وراك بوجو أسادو',
    'Tavuk sis cubes': 'مكعبات طاووق سيش', 'Chicken in yogurt marinade (no lemon)': 'فراخ في تتبيلة زبادي (من غير ليمون)',
    'Tenderloin steaks, plain': 'ستيك تندرلوين سادة', 'Thighs in brasa marinade': 'وراك في تتبيلة براسا',
    'Anticucho cubes': 'مكعبات أنتيكوتشو', 'Piri-piri thighs': 'وراك بيري بيري', 'Dry-brined wings': 'أجنحة متمّلحة جاف',
    'Gai yang thighs': 'وراك جاي يانج', 'Crying tiger steaks': 'ستيك النمر الباكي', 'Churrasco steaks plain': 'ستيك شوراسكو سادة',
    'Chermoula chops': 'ريش بالشرمولة', 'Ras el hanout chops': 'ريش براس الحانوت', 'Butterflied sea bass': 'قاروص مفتوح',
    'Steaks in the spice paste, frozen flat': 'ستيك في معجون التوابل، متجمد مسطّح',
    'Mtsvadi cubes in pomegranate-onion paste': 'مكعبات مسفادي في معجون الرمان والبصل',
    'Tenderloin medallions': 'ميدالية تندرلوين', 'Bulgogi beef': 'لحمة بولجوجي', 'Joojeh in saffron yogurt (no lemon)': 'جوجه في زبادي بالزعفران (من غير ليمون)',
    'Chicken shish tawook': 'شيش طاووق', 'Raw seafood tubs (fish, shrimp, calamari)': 'علب مأكولات بحرية نيّة (سمك وجمبري وكاليماري)',
    'Pulled beef': 'لحمة مسحّبة', 'Egg muffins': 'مافن البيض', 'Burritos': 'بوريتو', 'Mini kofta': 'كفتة صغيرة',
    "Ta'meya patties": 'أقراص الطعمية', 'Hawawshi': 'حواوشي',
}
TAILS = [
    (r'^plain, frozen$', 'سادة، متجمد'),
    (r'^uncooked on skewers$', 'نيّة على أسياخ'),
    (r'^him 2/3, her 1/3$', 'هو ثلثين، هي ثلث'),
    (r'^him 4, her 2$', 'هو 4، هي 2'),
    (r'^him 2, her 1$', 'هو 2، هي 1'),
    (r'^Friday or Saturday dinner: fridge, 1 day; any later day: frozen flat, thawed the night before$', 'عشا الجمعة أو السبت: في التلاجة، يوم واحد؛ أي يوم بعده: متجمد مسطّح ويتفك ليلة قبلها'),
    (r'^500 g him / 250 g her$', '500 جم له / 250 جم لها'),
    (r'^reheat steaming hot$', 'يتسخّن لحد ما يطلع بخار'),
    (r'^raw$', 'نيّ'), (r'^raw in bread$', 'نيّ في العيش'),
    (r'^beef$', 'لحمة'), (r'^chicken$', 'فراخ'),
    (r'^salted$', 'متمّلح'),
    (r'^750 g sliced$', '750 جم شرائح'),
    (r'^Saturday dinner: uncovered in the fridge; any other day: frozen flat$', 'عشا السبت: مكشوف في التلاجة؛ أي يوم تاني: متجمد مسطّح'),
    (r'^Saturday or Sunday dinner: uncovered in the fridge; any other day: frozen flat$', 'عشا السبت أو الأحد: مكشوف في التلاجة؛ أي يوم تاني: متجمد مسطّح'),
    (r'^Saturday dinner: marinated overnight in the fridge, up to 24 h; any other day: frozen plain, marinade mixed at thaw$', 'عشا السبت: متتبّل ليلة في التلاجة، لحد 24 ساعة؛ أي يوم تاني: متجمد سادة والتتبيلة بتتخلط وقت الفك'),
    (r'^squeeze 25 g lemon juice over the cooked fish at the table$', 'اعصر 25 جم ليمون على السمك المطبوخ على السفرة'),
    (r'^add (\d+) g lemon juice at thaw \(up to 24 h in the lemon\)$', r'ضيف \1 جم عصير ليمون وقت الفك (لحد 24 ساعة في الليمون)'),
    (r'^add orange juice, lime juice and vinegar at thaw \(up to 24 h in the citrus\)$', 'ضيف عصير البرتقال والليمون الأخضر والخل وقت الفك (لحد 24 ساعة في الحمضيات)'),
    (r'^add the citrus 2-4 h before cooking \(cook-day afternoon\), not at thaw$', 'ضيف الحمضيات قبل الطبخ بساعتين لـ 4 ساعات (عصر يوم الطبخ)، مش وقت الفك'),
    (r'^no lemon$', 'من غير ليمون'),
    (r'^salted$', 'متمّلح'),
    (r'^add (\d+) g lemon juice at thaw$', r'ضيف \1 جم عصير ليمون وقت الفك'),
    (r'^add (\d+) g lime juice at thaw$', r'ضيف \1 جم عصير ليمون أخضر وقت الفك'),
    (r'^add lemon at thaw$', 'ضيف الليمون وقت الفك'),
    (r'^add lime at thaw$', 'ضيف الليمون الأخضر وقت الفك'),
    (r'^add vinegar at thaw$', 'ضيف الخل وقت الفك'),
    (r'^add pomegranate juice at thaw$', 'ضيف عصير الرمان وقت الفك'),
    (r'^add lime to the sauce on the day$', 'ضيف الليمون الأخضر للصوص يوم الطبخ'),
    (r'^add 30 g lemon juice at thaw, up to 24 h in the lemon$', 'ضيف 30 جم عصير ليمون وقت الفك، لحد 24 ساعة في الليمون'),
]
_NUM = re.compile(r'^(\d+(?:\.\d+)?) ?(g|kg)$')
_COUNT = re.compile(r'^(\d+) × (\d+) g$')


def _piece(p):
    p = p.strip()
    if p in LEADS:
        return LEADS[p]
    m = _NUM.match(p)
    if m:
        return m.group(1) + (' جم' if m.group(2) == 'g' else ' كجم')
    m = re.match(r'^(\d+(?:\.\d+)?) kg bone-in$', p)
    if m:
        return m.group(1) + ' كجم بالعضم'
    m = re.match(r'^(\d+) \+ (\d+) g$', p)
    if m:
        return '%s + %s جم' % (m.group(1), m.group(2))
    m = _COUNT.match(p)
    if m:
        return '%s × %s جم' % (m.group(1), m.group(2))
    m = re.match(r'^(\d+)$', p)
    if m:
        return p
    for rx, rep in TAILS:
        if re.match(rx, p):
            return re.sub(rx, rep, p)
    return None


# R5-U9: the notes the library dishes share (a library dish swapped into the plan gets a bag with this note)
EXACT = {
    'Acid (lemon/vinegar) added at thaw.': 'الحموضة (ليمون أو خل) بتتضاف وقت الفك.',
    'Steak bagged with salt only; sauce separate.': 'الستيك في الكيس بملح بس؛ والصوص لوحده.',
    'Whole cut, bag with salt only; thaw in fridge.': 'القطعة كاملة، في كيس بملح بس؛ تتفك في التلاجة.',
    'Marinade without lime; add lime at thaw.': 'التتبيلة من غير ليمون أخضر؛ ضيف الليمون الأخضر وقت الفك.',
    'Marinade freezes in.': 'التتبيلة بتتجمد مع اللحمة.',
    'Cook fresh on prep night; no bag.': 'يتطبخ طازة ليلة التجهيز؛ من غير كيس.',
    'Chili paste jar · mix Friday, toss with calamari on cook day': 'برطمان معجون الشطة · اخلطه الجمعة وقلّب به الكاليماري يوم الطبخ',
    'Paste jar · coat the shrimp on cook day, 30 min': 'برطمان المعجون · غطّي به الجمبري يوم الطبخ، 30 دقيقة',
}


# R8-U6: the library dishes' own notes
from library_bag_ar import LABEL as _LIB_LABEL
EXACT.update(_LIB_LABEL)


def translate(note):
    if note in EXACT:
        return EXACT[note]
    parts = [x for x in re.split(r' · | \| ', note)]
    out = [_piece(p) for p in parts]
    if any(o is None for o in out):
        return None
    return ' · '.join(out)


TEMPLATED = re.compile(r' · \d.* · him |uncooked on skewers|Burritos|Mini kofta|Hawawshi|Ta.meya|Egg muffins · \d|Adana logs · ')


def apply(dishes):
    """Adds freezer.labelNoteAr to every dish whose note is built from the standard pieces."""
    for d in dishes:
        fz = d.get('freezer') or {}
        note = fz.get('labelNote')
        # R5-B5: every ACTIVE freezable dish has one (the validator requires it), templated or not
        if not note or not (note in EXACT or TEMPLATED.search(note) or (d.get('status') == 'active' and fz.get('freezable'))):
            fz.pop('labelNoteAr', None)
            continue
        ar = translate(note)
        if ar:
            fz['labelNoteAr'] = ar
