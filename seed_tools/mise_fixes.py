# -*- coding: utf-8 -*-
"""Audit round 1 (W1-08, 20, 22, 30, 31): one shelf life per component, Arabic on every component step, honest notes.

apply(COMPS) runs at the end of mise_components.apply(), after every component exists. Every table is checked
against the live component (asserts), so a renamed component or a changed step count fails the build loudly.
"""
import re
from lines import mk
from catalog import BY_KEY

# cid -> Arabic text for each step (same count as the steps). Plain-string steps become {text, textAr}.
STEPS_AR = {
    'cmp-tahini-lemon': ['اخفق الطحينة مع عصير الليمون والثوم؛ هتتجمّد وتتقل.', 'اخفق معاها مية متلجة لحد ما تفتح في اللون وتبقى سايلة.', 'تبّلها بالكمون والملح.'],
    'cmp-smoky-yogurt': ['قلّب كل حاجة مع بعض بالراحة؛ من غير ما تخفق.', 'برّده 20 دقيقة؛ والملح في الآخر.'],
    'cmp-garlic-herb-butter-coins': ['اخلط الزبدة اللينة مع الثوم والبقدونس والقشر والملح.', 'لفّها على شكل أسطوانة وجمّدها وقطّعها قطع 10 جم. قطعة لكل ستيك.'],
    'cmp-shatta': ['قطّع كل حاجة ناعم جداً (أو اضرب بالنبض).', 'احفظها في برطمان في التلاجة.'],
    'cmp-roasted-spiced-chickpeas': ['نشّف الحمص كويس جداً.', 'قلّبه بالزيت والتوابل.', 'قلاية هوائية أو فرن 190 درجة، من 15 لـ 18 دقيقة مع رجّة مرة.', 'عبّيه في أكياس 40 جم.'],
    'cmp-zaatar': ['اخلط واحفظه في علبة محكمة.'],
    'cmp-baharat': ['اطحن كل حاجة مع بعض.', 'احفظه في علبة محكمة.'],
    'cmp-shawarma-spice': ['اخلط واحفظه في علبة محكمة.'],
    'cmp-five-spice': ['اطحن أجزاء متساوية.'],
    'cmp-curry-blend': ['اطحن الكمون والكزبرة والكركم والشطة مع بعض؛ تلات بهارات والشطة بس.'],
    'cmp-labneh': ['اخلط الزبادي والملح.', 'بطّن مصفاة بشاش وحط الزبادي وسيبه في التلاجة 24 ساعة.', 'اختياري: شكّلها كور وغطّيها بزيت الزيتون.'],
    'cmp-greek-yogurt-from-milk': ['سخّن اللبن لحد 82 درجة وبرّده لحد 45 درجة.', 'اخفق معاه الزبادي الحي.', 'سيبه دافي من 6 لـ 8 ساعات (القدر البطيء مطفي وبغطاه، أو الفرن بنوّره بس).', 'صفّيه في شاش ساعتين عشان يبقى يوناني.'],
    'cmp-ricotta': ['سخّن اللبن مع عصير الليمون لحد 85 درجة.', 'قلّب مرة واحدة وسيبه 10 دقايق وصفّيه.'],
    'cmp-fresh-tomato-sauce': ['اشوي الطماطم مع الثوم والزيت على 200 درجة 45 دقيقة.', 'اضرب في الخلاط.', 'جمّدها في أكياس 300 مل (6 شهور).'],
    'cmp-harissa': ['انقع الشطة 20 دقيقة.', 'اضربها مع الثوم والتوابل والزيت والملح.', 'احفظها تحت طبقة زيت.'],
    'cmp-pomegranate-molasses': ['سيّح كل حاجة حوالي ساعة لحد ما تتقلّص لحوالي 250 مل.'],
    'cmp-mixed-pickles': ['حط الخضار المقطعة في برطمان.', 'غطّيها بمية وخل بنسبة 1:1 وملح وثوم وورق غار.', 'تبقى جاهزة بعد يومين في التلاجة؛ كُلها خلال 3 أسابيع.'],
    'cmp-preserved-lemons': ['قطّع الليمون أرباع من غير ما توصل للآخر.', 'رصّه مع الملح في برطمان وغطّيه بعصير ليمون.', 'رجّه كل يوم لمدة 3 أسابيع.'],
    'cmp-ful-medames': ['انقع الفول بالليل.', 'استوي الفول في حلة الضغط 30 دقيقة مع المية والثوم والكمون والملح.', 'قسّمه علب 150 جم؛ التلاجة 4 أيام والفريزر 3 شهور.'],
    'cmp-chickpeas-batch': ['انقعه بالليل.', 'استوّيه في حلة الضغط 25 دقيقة مع ورق الغار والملح.'],
    'cmp-roast-chicken': ['تبّلها كويس.', 'فرن 200 درجة ساعة؛ افحص 74 درجة عند الفخدة.', 'فتّتها لأكتر من طبق.'],
    'cmp-poached-chicken-breast': ['سيّح الصدور في مية مع ورق الغار والملح 12 دقيقة؛ افحص 74 درجة.', 'سيبها ترتاح وبعدين قطّعها.'],
    'cmp-bone-broth': ['القدر البطيء 12 ساعة أو حلة الضغط ساعتين.', 'صفّيه وجمّده في أكياس (6 شهور).'],
    'cmp-hummus': ['اضرب كل حاجة مع مكعب تلج لحد ما تبقى ناعمة جداً.'],
    'cmp-tatbeela-rub': ['اخلط كل حاجة معجون؛ من غير ردة.', 'افرك جوه البطن والشقوق وسيبه 10 دقايق.'],
    'cmp-shish-tawook-marinade': ['اخفق كل حاجة وحط مكعبات الفراخ؛ في التلاجة لحد 40 ساعة.'],
    'cmp-garlic-yogurt': ['قلّب الثوم المبشور والملح في الزبادي.'],
    'cmp-brasa-marinade': ['اخلط كل حاجة (من غير حمض)؛ بتتجمّد مسطّحة.', 'ضيف 30 جم عصير ليمون أخضر وقت الفك.'],
    'cmp-kababgy-lamb-marinade': ['اخلط كل حاجة؛ التتبيلة بتفضل ليلة في التلاجة (لحد 24 ساعة).', 'الملح عند الشوي.'],
    'cmp-baba-ghanoug': ['اشوي الباذنجان كله في القلاية الهوائية 200 درجة 25 دقيقة.', 'افرغه واهرسه مع الطحينة والثوم والليمون والملح؛ وفوقه بقدونس.'],
    'cmp-alexandrian-soup-base': ['حمّر الخضار العطرية في الزيت.', 'ضيف المعجون والتوابل وبعدين الطماطم والمرق.', 'سيّحها 20 دقيقة.'],
    'cmp-joojeh-marinade': ['فتّح الزعفران في مية سخنة.', 'اخلطه مع الباقي وتبّل الفراخ؛ في التلاجة لحد 40 ساعة.'],
    'cmp-bulgogi-marinade': ['اخلط كل حاجة.'],
    'cmp-bulgogi-wrap-sauce': ['اخفق كل حاجة.'],
    'cmp-tandoori-marinade': ['اخلط كل حاجة (من غير ليمون).', 'ضيف عصير الليمون وقت الفك.'],
    'cmp-tare': ['سيّحه 6 دقايق لحد ما يبقى زي الشربات (بيقل لحوالي 80 جم).', 'استخدم 50 جم على السفرة؛ وبيتدهن بيه الأجنحة أو القاروص كمان.'],
}
# (cid, step index) -> corrected English text (the Arabic above is written for the corrected text)
STEPS_EN = {
    ('cmp-roasted-spiced-chickpeas', 2): 'Air fryer or oven 190 °C, 15–18 min, shaking once.',
    ('cmp-curry-blend', 0): 'Grind the cumin, coriander, turmeric and cayenne together; three spices plus heat, no 10-spice walls.',
    ('cmp-labneh', 2): 'Optional: roll into balls and cover with olive oil.',
    ('cmp-ful-medames', 2): 'Portion into 150 g tubs; fridge 4 days, freezer 3 months.',
    ('cmp-mixed-pickles', 2): 'Ready after 2 days in the fridge; eat within 3 weeks.',
    ('cmp-shish-tawook-marinade', 0): 'Whisk everything; add the cubed chicken; fridge up to 40 h.',
    ('cmp-joojeh-marinade', 1): 'Mix with the rest; marinate the chicken; fridge up to 40 h.',
}
# cid -> notes (None removes). One shelf life: keepsDays is the number, a note repeats it or says nothing.
NOTES = {
    'cmp-zaatar': 'Keeps 2 months airtight.', 'cmp-baharat': 'Keeps 2 months airtight.', 'cmp-shawarma-spice': 'Keeps 2 months airtight.',
    'cmp-five-spice': 'Keeps 2 months airtight.', 'cmp-curry-blend': 'Keeps 2 months airtight.',
    'cmp-fresh-tomato-sauce': 'Fridge 5 days; freeze in portions for longer.',
    'cmp-harissa': 'Fridge 14 days under a layer of oil; 5–10 g on the side.',
    'cmp-pomegranate-molasses': 'Keeps 1 month in the fridge.',
    'cmp-garlic-confit': 'Fridge 4 days only; freeze in cubes for longer.',
    'cmp-mixed-pickles': 'Keeps 3 weeks in the fridge.',
    'cmp-sun-dried-tomatoes': 'Oil-packed: fridge 7 days, or freeze.',
    'cmp-ful-medames': 'Fridge 4 days.',
    'cmp-chickpeas-batch': 'Fridge 4 days, freezer 3 months.',
    'cmp-boiled-eggs': 'Him only, optional: the extra protein on the side. The breakfast plates themselves are egg-free.',
    'cmp-toum': 'Very calorie-dense: stretch his portion with 2 parts Greek yogurt. Serving: 10 g. Keeps 14 days only because the lemon acidifies it (plain garlic in oil is a 4 day food).',
    'cmp-shish-tawook-marinade': 'Marinate the chicken in it up to 40 h in the fridge, never longer.',
}
JUNK_NOTE = 'Quantities as in the dish it came from (full table).'
# cid -> {key: value} for prep fields
PREP = {'cmp-shawarma-chicken': {'passiveMin': 120}}
STEP_TEXT = {  # equipment wording that matches prep.resource 'oven' (oven or air fryer)
    ('cmp-shawarma-chicken', r'Air fryer 200 °C', 'Oven or air fryer 200 °C'),
    ('cmp-crispy-onions', r'Air fryer 170 °C', 'Oven or air fryer 170 °C'),
}
STEP_TEXT_AR = {
    ('cmp-shawarma-chicken', 'قلاية هوائية 200 درجة', 'فرن أو قلاية هوائية 200 درجة'),
    ('cmp-crispy-onions', 'قلاية هوائية 170 درجة', 'فرن أو قلاية هوائية 170 درجة'),
}


def apply(COMPS):
    for cid, ar in STEPS_AR.items():
        c = COMPS[cid]
        assert len(c['steps']) == len(ar), (cid, len(c['steps']), len(ar))
        new = []
        for i, (s, a) in enumerate(zip(c['steps'], ar)):
            text = s['text'] if isinstance(s, dict) else s
            text = STEPS_EN.get((cid, i), text)
            new.append({'text': text, 'textAr': a})
        c['steps'] = new
    for (cid, i), en in STEPS_EN.items():
        assert COMPS[cid]['steps'][i]['text'] == en
    for cid, n in NOTES.items():
        COMPS[cid]['notes'] = n
    for c in COMPS.values():
        if c.get('notes') == JUNK_NOTE:
            c['notes'] = None
    for cid, kv in PREP.items():
        COMPS[cid]['prep'].update(kv)
    for cid, old, new in STEP_TEXT:
        hit = [s for s in COMPS[cid]['steps'] if old in s['text']]
        assert len(hit) == 1, (cid, old)
        hit[0]['text'] = hit[0]['text'].replace(old, new)
    for cid, old, new in STEP_TEXT_AR:
        hit = [s for s in COMPS[cid]['steps'] if old in s.get('textAr', '')]
        assert len(hit) == 1, (cid, old)
        hit[0]['textAr'] = hit[0]['textAr'].replace(old, new)
    # unpasteurized-cheese guard: the cheese lines of these sauces say so (parmesan in the aji verde, labneh in the smoky yogurt)
    for cid, key in (('cmp-aji-verde', 'ing-parmesan'), ('cmp-smoky-yogurt', 'ing-labneh')):
        hit = [l for l in COMPS[cid]['ingredients'] if l.get('ingredientId') == key]
        assert len(hit) == 1, (cid, key)
        if 'pasteurized' not in hit[0]['name'].lower():
            hit[0]['name'] += ' (pasteurized)'
    # cucumber yogurt: the finish step offers a pinch of cumin for the raita, so cumin is in the finish list
    c = COMPS['cmp-mast-o-khiar']
    if not any(l.get('ingredientId') == 'ing-cumin' for l in c['finish']):
        c['finish'].append(mk('Cumin (ground)', 1, 'g', 'raita only', None, 'cumin'))
