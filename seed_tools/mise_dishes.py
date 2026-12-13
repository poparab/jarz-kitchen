# -*- coding: utf-8 -*-
"""Weekly mise en place: the 15 sprint01 dinners + 25 scout dishes rebuilt as assemblies (CONTRACT_mise.md section 2).

apply(dishes, components) runs inside build_seed.main() after Arabic names were applied. Nothing here edits the generated seed JSON by hand.
"""
import copy
import re
import mise_components as MC
from catalog import BY_KEY
from mise_components import LL

SPEC = {}


def f(at, en, ar, m=None, lab=None, t=None, mk=None):
    """One fire step. mk = id of the component this step makes (hidden/replaced by "from the fridge" when a batch is in stock)."""
    return (at, en, ar, m, lab, t, mk)


# Whole beef / lamb cuts: his plate comes off earlier than hers (safety.wholeCut). Value = his pull range in C
# (min, max) as the steps state it, or None when the steps only say "his earlier". Every other red-meat assembly
# (mince, thin strips, pulled beef) is written with wholeCut False so the Cook card says "same for both".
WHOLE_CUT = {
    'dish-a2': (54, 56),
    'dish-b2': (56, 58),
    'dish-scout-chimichurri-steak': (54, 56),
    'dish-scout-carne-asada': None,
    'dish-scout-chermoula-lamb-chops': None,
    'dish-scout-ras-el-hanout-lamb': None,
    'dish-scout-crying-tiger-beef': None,
    'dish-scout-churrasco-na-brasa': None,
    'dish-scout-anticuchos-de-lomo': None,
}
RED = ('beef', 'lamb', 'veal', 'red', 'mutton')

# Elapsed minutes that the sprint data / step sums did not cover (long preheat, marinade on cook day, ...)
TOTAL_MIN = {'dish-a1': 45, 'dish-b6': 40, 'dish-scout-tandoori-prawns': 40}
CARB_OVERRIDE = {'dish-a3': 'Carb night option (him): 150 g cooked legumes with the plate; the hummus on the side can come out of that 150 g.'}
LINE_RENAME = {('dish-b1', 'Fish cubes'): 'Sea bass or tilapia fillet (قاروص / بلطي), cubed'}
# groups of a dish's own ingredient list that are not pulled as vegetables (protein, mince mixes, at-thaw items, the braise batch)
PULL_SKIP = re.compile(r'(Protein|Steak|Shrimp|Fish|Beef|Kebab|Kofta|Seafood|Braise|At thaw|Marinade|Rub|Paste|Skewers)', re.I)
PULL_GROUP = {'Grill alongside': ('Grill alongside', 'للشوي جنب البروتين'), 'Grilled veg': ('Grilled veg', 'خضار مشوي'), 'Same-pan veg': ('Same-pan veg', 'خضار نفس المقلاة'),
              'Salad': ('Salad veg', 'خضار السلطة'), 'Veg': ('Veg', 'خضار'), 'Veg + salad': ('Veg and salad', 'خضار وسلطة'), 'Plate': ('For the plate', 'للطبق'),
              'Roast veg': ('Roast veg', 'خضار الفرن'), 'Wraps': ('Wraps and veg', 'للّفّ والخضار'), 'Wraps + veg': ('Wraps and veg', 'للّفّ والخضار'),
              'Kachumber + veg': ('Veg', 'خضار'), 'Side': ('Side', 'جنب الطبق'), 'Topping': ('Topping', 'للتزيين'), 'Finish': ('Finish', 'للتقديم'),
              'Bowl base (per dinner)': ('Bowl base', 'قاعدة البول'),
              'Citrus, added 2-4 h before cooking (not frozen)': ('Citrus for the steaks (add 2-4 h before cooking)', 'الحمضيات للستيك (تتضاف قبل الطبخ من ساعتين لـ 4 ساعات)'),
              'At the table': ('Lemon for the table', 'ليمون للسفرة'), 'Bowl toppings': ('Bowl toppings', 'فوق الأطباق'), 'His carb night (optional)': ('His carb night (optional)', 'ليلة الكارب بتاعه (اختياري)')}
GROUP_AR = {'Salad (cut at service)': 'سلطة (تتقطع وقت التقديم)', 'Tray bed': 'فرشة الصينية', 'Paste': 'معجون الزبادي'}
GROUP_EN = {'Salad (cut at service)': 'Salad (cut at service)', 'Tray bed': 'Tray bed', 'Paste': 'Yogurt paste'}


def _ar_name(l):
    e = BY_KEY.get((l.get('ingredientId') or 'ing-')[4:])
    return (e['ar'] if e else None) or l['name']


def _amt(l):
    q = l['qty']
    q = round(q) if q >= 10 or q == int(q) else round(q, 1)
    u = l.get('unit')
    return '%s %s' % (q, {'g': 'g', 'ml': 'ml', 'pc': 'pc'}.get(u, '')), '%s %s' % (q, {'g': 'جم', 'ml': 'مل', 'pc': 'حبة'}.get(u, ''))


def _pull_group(label_en, label_ar, lines):
    en = '%s: ' % label_en + ', '.join('%s %s' % (l['name'].split(' (')[0].lower() if i else l['name'].split(' (')[0], _amt(l)[0]) for i, l in enumerate(lines))
    ar = '%s: ' % label_ar + '، '.join('%s %s' % (_ar_name(l), _amt(l)[1]) for l in lines)
    return {'text': en, 'textAr': ar}


# Components whose finish step is a storage-recovery note ("loosen it if it has set"): it stays in the
# service Finish list (once) but is not a numbered step of the dish recipe.
NOTE_ONLY_FINISH = {'cmp-tahini-lemon'}


def D(did, *, half=(), prot, refs, fire, her, drop=(), dropi=(), add=(), tasks=(), keep=('thaw', 'setout', 'cook'), active=None, tags=(), finish=(), own=None, early=(), pull_groups=()):
    SPEC['dish-' + did] = dict(early=set(early), pull_groups=tuple(pull_groups), half=half, prot=prot, refs=refs, fire=fire, her=her, drop=set(drop), dropi=set(dropi), add=list(add), tasks=list(tasks),
                               keep=set(keep), active=active, tags=list(tags), finish=list(finish), own=own)


def T(i, en, ar, who='him', when='friday', kind='hands', m=10, dep=None):
    t = {'id': i, 'title': en, 'titleAr': ar, 'who': who, 'when': when, 'kind': kind, 'minutes': m}
    if dep:
        t['dependsOn'] = dep
    return t


# ============================================================ SPRINT 01 DINNERS
D('a1', prot=('Whole sea bream (دنيس), 1.7 kg, scored', 'دنيس كامل 1.7 كجم، مشرّط'),
  pull_groups=['Tray bed'], drop=['Tatbeela rub', 'Salata baladi', 'Sauce'],
  refs=[('rub', 'cmp-tatbeela-rub', 150, 'Rub into the cavity and slashes', 'افرك بيها جوه البطن والشقوق'),
        ('salad', 'cmp-salata-baladi', 40, None, None), ('sauce', 'cmp-tahini-lemon', 60, 'Spoon over the fish', 'ملعقة فوق السمك')],
  tasks=[T('rubfish', 'Rub the bream with the tatbeela and rest it in the fridge', 'افرك الدنيس بالتتبيلة وسيّبه في التلاجة', 'him', 'friday', 'hands', 5)],
  fire=[f(0, 'Oven 230 °C fan, 10 min to heat; spread the onion, pepper and tomato on a lined tray and let it go in cold', 'فرن 230 درجة بالمروحة 10 دقايق للتسخين؛ افرد البصل والفلفل والطماطم على صينية مبطّنة وادخلها الفرن', 10, 'Heat the oven'),
        f(10, 'Lay the fish on the vegetable bed and roast 28-32 min (one 1.7 kg fish; two smaller fish take 22-25)', 'حط السمكة على فرشة الخضار واشويها من 28 لـ 32 دقيقة (سمكة واحدة 1.7 كجم؛ لو سمكتين أصغر من 22 لـ 25)', 30, 'Roast the bream'),
        f(40, 'Two minutes under the grill for char; thickest part to 63 °C', 'دقيقتين تحت الشواية للتحمير؛ أسمك جزء لحد 63 درجة', 2, 'Grill char', 63)],
  her=('Her fillet from the thick part: 63 °C and opaque to the bone. Pull bones for her.', 'فيليه هي من الجزء السميك: 63 درجة ومعتم لحد العضم. شيل لها الشوك.'),
  finish=[('Serve with the roasted onions and peppers and lemon wedges.', 'قدّم مع البصل والفلفل المشوي وحتت الليمون.')], active=15)

D('a2', prot=('Tenderloin medallions, dry-brined, 750 g', 'ميداليات تندرلوين متمّلحة جاف 750 جم'),
  drop=['Ensalada criolla', 'Sauce'], tags=['chef_night', 'variant:chimichurri-steak'], early=['cmp-chimichurri'],
  refs=[('sauce', 'cmp-chimichurri', 40, 'Spoon over the sliced steak', 'ملعقة فوق الستيك المقطع'),
        ('salad', 'cmp-ensalada-criolla', 25, None, None), ('garnish', 'cmp-garlic-herb-butter-coins', 30, 'One coin per steak while resting', 'قطعة لكل ستيك وهو بيرتاح')],
  tasks=[T('trim', 'Trim the tenderloin into 3 cm medallions, salt them and rest on a rack, uncovered in the fridge for 1 h, then bag flat and freeze (a Saturday dinner stays uncovered in the fridge instead)', 'قطّع التندرلوين ميداليات 3 سم وملّحها واتركها على رف من غير غطا في التلاجة ساعة، وبعدين كيّسها مسطّحة وجمّدها (عشا السبت بيفضل من غير غطا في التلاجة بدل الفريزر)', 'him', 'friday', 'hands', 15)],
  fire=[f(0, 'Electric grill on max: peppers and onion first', 'الشواية الكهربا على أعلى درجة: الفلفل والبصل الأول', 10, 'Peppers and onion'),
        f(4, 'Heavy pan smoking hot with the oil; sear the medallions 2-3 min per side (his to 54-56 °C)', 'المقلاة التقيلة تدخّن مع الزيت؛ حمّر الميداليات من 2 لـ 3 دقايق على كل وش (بتاعك لحد 54-56 درجة)', 6, 'Sear his', 55),
        f(10, 'Hers 1-2 min more per side, to 63 °C; rest all steaks 5 min with a butter coin on each', 'بتاعت هي دقيقة لدقيقتين زيادة على كل وش لحد 63 درجة؛ سيّب كل الستيك يرتاح 5 دقايق وعلى كل واحد قطعة زبدة', 5, 'Rest the steaks', 63)],
  her=('Her medallions to 63 °C plus a 3 min rest; no pink centre.', 'ميداليات هي لحد 63 درجة مع 3 دقايق راحة؛ من غير نص وردي.'),
  finish=[('Plate with the grilled veg and criolla; flaky salt on top, last.', 'قدّم مع الخضار المشوي والكريوليا؛ وملح فلاكس فوق في الآخر.')], active=18)

D('a3', prot=('Chicken breast, cubed, in the shish tawook marinade', 'صدور فراخ مكعبات في تتبيلة شيش طاووق'),
  drop=['Marinade', 'Fattoush (no bread)', 'Sauce'],
  refs=[('marinade', 'cmp-shish-tawook-marinade', 160, 'Frozen flat on the chicken; the lemon goes in at thaw', 'متجمّدة مسطّحة على الفراخ؛ الليمون بيتضاف وقت الفك'),
        ('salad', 'cmp-fattoush', 50, None, None), ('sauce', 'cmp-toum', 40, 'Him 25 g, her 15 g', 'هو 25 جم، هي 15 جم'),
        ('pickle', 'cmp-pickled-turnips', 80, 'On the side', 'على الجنب')],
  add=[('At thaw (add to bag)', 'lemon-juice 30')], keep=('setout', 'cook'),
  tasks=[T('thaw', 'Move the bag to the fridge and add 30 g lemon juice (up to 24 h in the lemon)', 'انقل الكيس للتلاجة وضيف 30 جم عصير ليمون (لحد 24 ساعة في الليمون)', 'either', 'at_thaw', 'hands', 2),
         T('marinate', 'Cube the chicken, coat it in the tawook marinade (no lemon), bag flat and freeze', 'قطّع الفراخ مكعبات وغطّيها بتتبيلة الشيش طاووق (من غير ليمون) وكيّس وجمّد مسطّح', 'him', 'friday', 'hands', 10)],
  fire=[f(0, 'Electric grill on max 5 min; thread the chicken onto skewers', 'الشواية الكهربا على أعلى درجة 5 دقايق؛ رصّ الفراخ على أسياخ', 5, 'Heat the grill'),
        f(5, 'Grill 10-12 min, turning every 3 min, with the tomatoes and peppers alongside', 'اشوي من 10 لـ 12 دقيقة مع التقليب كل 3 دقايق ومعاها الطماطم والفلفل', 12, 'Grill the chicken'),
        f(17, 'Check the chicken: 74 °C at the centre of a thick cube', 'افحص الفراخ: 74 درجة في نص مكعب سميك', None, None, 74)],
  her=('Chicken to 74 °C, same for both; pasteurized toum is fine.', 'الفراخ لحد 74 درجة للاتنين؛ الثومية مصنوعة بالليمون وآمنة.'), active=15)

D('a4', prot=('Shrimp, peeled, 750 g, patted very dry', 'جمبري مقشر 750 جم، متنشف كويس'),
  own=[('Shrimp', 'shrimp 750; smoked-paprika 3; salt 5; olive-oil 15; red-pepper-flakes 3'), ('Same-pan veg', 'spinach 400; tomato 300'), ('Salad', 'arugula 120; cucumber 200')],
  refs=[('garnish', 'cmp-garlic-herb-butter-coins', 25, 'Garlic, parsley and butter in one coin', 'ثوم وبقدونس وزبدة في قطعة واحدة'),
        ('oil', 'cmp-chili-garlic-crisp-oil', 15, 'Heat for whoever wants more', 'للي عايز شطة زيادة'), ('dressing', 'cmp-lemon-vinaigrette', 20, None, None)],
  tasks=[T('bag', 'Season the shrimp with paprika and salt, bag and freeze flat', 'تبّل الجمبري بالبابريكا والملح وكيّسه وجمّده مسطّح', 'him', 'friday', 'hands', 8)],
  fire=[f(0, 'Pan smoking hot with the oil; shrimp in one layer, two batches, 1.5-2 min a side', 'المقلاة تدخّن مع الزيت؛ الجمبري طبقة واحدة على دفعتين، من دقيقة ونص لدقيقتين على كل وش', 5, 'Sear the shrimp'),
        f(5, 'Lower the heat: butter coins and the crisp oil in the pan 30 seconds, shrimp back in, toss', 'خفّض النار: قطع الزبدة وزيت الشطة في المقلاة 30 ثانية، رجّع الجمبري وقلّب', 1),
        f(6, 'Same pan, do not wash it: tomatoes and spinach 3 min until just wilted', 'نفس المقلاة من غير غسيل: الطماطم والسبانخ 3 دقايق لحد ما يدبلوا', 3, 'Wilt the spinach')],
  her=('Her shrimp fully opaque and firm (about 63 °C).', 'جمبري هي معتم وتقيل تماماً (حوالي 63 درجة).'),
  finish=[('Dress the arugula and cucumber with 20 g vinaigrette (garlic grated in) and plate beside the shrimp.', 'تبّل الجرجير والخيار بـ 20 جم فينيجريت وقدّمهم جنب الجمبري.')], active=12)

D('a5', prot=('Chicken thighs with bone, skin removed, 1.4 kg, in peri-peri paste (thawed)', 'فخاد فراخ بالعضم من غير جلد 1.4 كجم في معجون بيري بيري (متفلّجة)'),
  drop=['Peri-peri paste', 'Salada mista (Portuguese mixed salad)'],
  refs=[('marinade', 'cmp-peri-peri-paste', 118, 'Frozen flat on the chicken', 'متجمّد مسطّح على الفراخ'),
        ('sauce', 'cmp-peri-peri-sauce', 70, 'Side sauce for heat', 'صوص جنب للشطة'), ('salad', 'cmp-salada-mista', 20, None, None)],
  tasks=[T('bag', 'Coat the thighs in the peri-peri paste, bag, freeze flat', 'غطّي الفخاد بمعجون البيري بيري وكيّس وجمّد مسطّح', 'him', 'friday', 'hands', 10)],
  fire=[f(0, 'Air fryer 200 °C; thighs in one layer (two batches if needed), 22-25 min', 'قلاية هوائية 200 درجة؛ الفخاد طبقة واحدة (دفعتين لو لازم) من 22 لـ 25 دقيقة', 25, 'Air-fry the thighs', 74),
        f(14, 'Zucchini in with the thighs for the last 10 min', 'الكوسة تدخل مع الفخاد في آخر 10 دقايق', 10, 'Zucchini'),
        f(25, 'Thighs 74 °C minimum (80 °C is more tender)', 'الفخاد 74 درجة على الأقل (80 درجة أطرى)', None, None, 74)],
  her=('Thigh to 74 °C minimum, same for both; peri-peri sauce for her on the side.', 'الفخدة 74 درجة على الأقل للاتنين؛ صوص البيري بيري جنب.'),
  finish=[('Serve with the zucchini and the peri-peri sauce on the side for whoever wants more heat.', 'قدّم مع الكوسة وصوص البيري بيري على الجنب للي عايز شطة زيادة.')], active=12)

D('a6', prot=('Kebab mince (lamb + beef) shaped on skewers, thawed', 'كفتة مفرومة (ضاني + بقري) على أسياخ، متفلّجة'),
  tags=['variant:adana-kebab'], early=['cmp-ezme'], drop=['Ezme', 'Sumac onions', 'Garlic yogurt'], dropi=['Kebab mix:ing-sweet-paprika', 'Kebab mix:ing-cumin', 'Kebab mix:ing-black-pepper'],
  refs=[('rub', 'cmp-kebab-spice', 14, 'Mixed into the kebab', 'متخلطة في الكباب'), ('salad', 'cmp-ezme', 45, None, None),
        ('pickle', 'cmp-sumac-onions', 150, 'Serve the kebab on top', 'قدّم الكباب فوقه'), ('sauce', 'cmp-garlic-yogurt', 150, None, None)],
  tasks=[T('mix', 'Knead the kebab mix with the kebab spice, shape on skewers, freeze flat', 'اعجن خلطة الكباب مع بهارات الكباب وشكّلها على أسياخ وجمّدها مسطّحة', 'him', 'friday', 'hands', 20)],
  fire=[f(0, 'Electric grill on max; kebabs 8-10 min, turning at 4 min, peppers and tomatoes alongside', 'الشواية الكهربا على أعلى درجة؛ الكباب من 8 لـ 10 دقايق مع القلب عند 4 دقايق ومعاه الفلفل والطماطم', 10, 'Grill the kebab'),
        f(8, 'Mince must reach 71 °C; rest 2 min', 'اللحمة المفرومة لازم توصل 71 درجة؛ سيّبها دقيقتين', 2, 'Rest', 71)],
  her=('Her kebab to 71 °C (mince), no pink.', 'كباب هي لحد 71 درجة (مفروم) من غير وردي.'), active=15)

D('a7', prot=('Chicken leg quarters, skinless, 1.4 kg, in brasa marinade (thawed)', 'أوراك فراخ من غير جلد 1.4 كجم في تتبيلة براسا (متفلّجة)'),
  tags=['variant:pollo-a-la-brasa'], drop=['Marinade', 'Aji verde'], dropi=['Veg + salad:ing-lime-juice', 'Veg + salad:ing-cilantro'],
  refs=[('marinade', 'cmp-brasa-marinade', 100, None, None), ('sauce', 'cmp-aji-verde', 80, 'Him 40 g, her 20 g', 'هو 40 جم، هي 20 جم'), ('dressing', 'cmp-lime-chili-dressing', 30, 'On the tomato-cucumber salad', 'على سلطة الطماطم والخيار')],
  tasks=[T('marinate', 'Coat the leg quarters in the brasa marinade, bag, freeze flat', 'غطّي الأوراك بتتبيلة البراسا وكيّس وجمّد مسطّح', 'him', 'friday', 'hands', 10)],
  fire=[f(0, 'Air fryer 200 °C; leg quarters 24-28 min, flipping at 12', 'قلاية هوائية 200 درجة؛ الأوراك من 24 لـ 28 دقيقة مع القلب عند 12', 26, 'Air-fry the legs', 74),
        f(26, 'Green beans in 8 min after the chicken comes out (or alongside)', 'الفاصوليا 8 دقايق بعد خروج الفراخ (أو جنبها)', 8, 'Green beans'),
        f(26, 'Check 74 °C at the bone (80 °C is juicier); rest 3 min', 'افحص 74 درجة عند العضم (80 أطرى)؛ سيّب 3 دقايق', 3, 'Rest', 74)],
  her=('Leg quarter to 74 °C at the bone, same for both.', 'الورك لحد 74 درجة عند العضم للاتنين.'),
  finish=[('Serve with the green beans, the aji verde and the tomato-cucumber salad.', 'قدّم مع الفاصوليا الخضرا وصوص أجي فيردي وسلطة الطماطم والخيار.')], active=12)

D('b2', prot=('Lamb chops (ريش), bone-in, 1.5 kg, in kababgy marinade', 'ريش ضاني بالعضم 1.5 كجم في تتبيلة كبابجي'),
  drop=['Marinade', 'Baba ghanoug', 'Salad + sauce'], tags=['chef_night'],
  refs=[('marinade', 'cmp-kababgy-lamb-marinade', 155, 'Overnight, up to 24 h', 'ليلة كاملة، لحد 24 ساعة'), ('side', 'cmp-baba-ghanoug', 640, None, None),
        ('salad', 'cmp-salata-baladi', 40, None, None), ('sauce', 'cmp-tahini-lemon', 60, None, None)],
  tasks=[T('marinate', 'Coat the chops in the kababgy marinade, fridge (up to 24 h)', 'غطّي الريش بتتبيلة الكبابجي في التلاجة (لحد 24 ساعة)', 'him', 'friday', 'hands', 10)],  # any later day: the engine splits it (plain chops frozen, marinade at thaw)
  fire=[f(0, 'Air-fry the whole eggplant at 200 °C for 25 min if the baba ghanoug is not made yet', 'اشوي الباذنجان كله في القلاية 200 درجة 25 دقيقة لو البابا غنوج لسه مش جاهز', 25, 'Eggplant', mk='cmp-baba-ghanoug'),
        f(4, 'Electric grill on max 6 min; onions, tomatoes and peppers on first', 'الشواية الكهربا على أعلى درجة 6 دقايق؛ البصل والطماطم والفلفل الأول', 6, 'Grill veg'),
        f(10, 'Wipe off excess marinade, salt the chops, grill 3-4 min per side: his pink at 56-58 °C', 'امسح التتبيلة الزيادة وملّح الريش واشويها من 3 لـ 4 دقايق على كل وش: بتاعك وردي عند 56-58 درجة', 8, 'Grill the chops', 57),
        f(18, 'Hers 1-2 min more per side to 63 °C; rest everything 5 min', 'بتاعت هي دقيقة لدقيقتين زيادة على كل وش لحد 63 درجة؛ سيّب كله 5 دقايق', 5, 'Rest the chops', 63)],
  her=('Her chops to 63 °C plus a 3 min rest.', 'ريش هي لحد 63 درجة مع 3 دقايق راحة.'),
  finish=[('Plate with the grilled veg, baba ghanoug, tahini and the baladi salad.', 'قدّم مع الخضار المشوي والبابا غنوج والطحينة وسلطة بلدي.')], active=20)

D('b1', prot=('Fish cubes 300 g, peeled shrimp 300 g, calamari rings 300 g', 'مكعبات سمك 300 جم، جمبري مقشر 300 جم، حلقات كاليماري 300 جم'),
  drop=['Soup base', 'Salad'], dropi=[], tags=['reheat_ok'],
  add=[('Salad (cut at service)', 'romaine 200; cucumber 250; dill 5')],
  refs=[('base', 'cmp-alexandrian-soup-base', 2000, 'Reheat to a simmer', 'سخّنها لحد الغليان الهادي'), ('dressing', 'cmp-lemon-vinaigrette', 30, 'On the salad', 'على السلطة')],
  tasks=[T('stock', 'Peel the shrimp and clean the calamari; simmer the shells for the stock', 'قشّر الجمبري ونضّف الكاليماري؛ واسلق القشر للمرق', 'him', 'friday', 'burner', 30),
         T('seafood', 'Cut the fish to cubes and portion the seafood into tubs', 'قطّع السمك مكعبات وقسّم المأكولات البحرية في علب', 'her', 'friday', 'hands', 10)],
  fire=[f(0, 'Bring the soup base to a gentle simmer', 'وصّل شوربة القاعدة لغليان هادي', 5, 'Heat the base'),
        f(5, 'Fish cubes 3 min, then shrimp 2 min, then calamari for just 90 seconds', 'مكعبات السمك 3 دقايق وبعدين الجمبري دقيقتين وبعدين الكاليماري دقيقة ونص بس', 7, 'Seafood'),
        f(12, 'Off the heat: lemon, herbs and a thread of olive oil; taste for salt', 'بعيد عن النار: ليمون وأعشاب وخيط زيت زيتون؛ دوق الملح', None)],
  her=('Her seafood fully opaque (fish 63 °C, shrimp opaque); calamari firm.', 'المأكولات البحرية عند هي معتمة تماماً (السمك 63 درجة)، والكاليماري متماسك.'),
  finish=[('Serve in deep bowls with the salad beside; the base is also tomorrow\'s office-lunch box.', 'قدّم في أطباق عميقة والسلطة جنبها؛ القاعدة نفسها بتبقى غدا بكرة في المكتب.')], active=15)

D('b3', prot=('Chicken thighs or breast, cubed, in joojeh marinade', 'فخاد أو صدور فراخ مكعبات في تتبيلة جوجة'),
  tags=['variant:joojeh-kabab'], drop=['Marinade', 'Baste', 'Mast-o-khiar'],
  refs=[('marinade', 'cmp-joojeh-marinade', 201, 'Frozen flat on the chicken; the lemon goes in at thaw', 'متجمّدة مسطّحة على الفراخ؛ الليمون بيتضاف وقت الفك'), ('sauce', 'cmp-mast-o-khiar', 205, None, None), ('sauce', 'cmp-saffron-butter', 12, 'Melt and baste in the last 2 min', 'دوّبها وادهن بيها في آخر دقيقتين')],
  add=[('At thaw (add to bag)', 'lemon-juice 30')], keep=('setout', 'cook'),
  tasks=[T('thaw', 'Move the bag to the fridge and add 30 g lemon juice (up to 24 h in the lemon)', 'انقل الكيس للتلاجة وضيف 30 جم عصير ليمون (لحد 24 ساعة في الليمون)', 'either', 'at_thaw', 'hands', 2),
         T('marinate', 'Bloom the saffron, cube the chicken, coat it in the joojeh marinade (no lemon), bag flat and freeze', 'فتّح الزعفران وقطّع الفراخ مكعبات وغطّيها بتتبيلة الجوجه (من غير ليمون) وكيّس وجمّد مسطّح', 'him', 'friday', 'hands', 10)],
  fire=[f(0, 'Electric grill on max; thread the chicken, tomatoes cut-side down alongside', 'الشواية الكهربا على أعلى درجة؛ رصّ الفراخ والطماطم على وشها المقطوع جنبها', 5, 'Heat the grill'),
        f(5, 'Grill 10-12 min, turning; baste with the melted saffron butter in the last 2 min', 'اشوي من 10 لـ 12 دقيقة مع القلب؛ ادهن بزبدة الزعفران المدوّبة في آخر دقيقتين', 12, 'Grill the joojeh', 74)],
  her=('Chicken to 74 °C, same for both.', 'الفراخ لحد 74 درجة للاتنين.'),
  finish=[('Serve with the charred tomatoes, the herb plate (mint, basil, parsley, radish) and the cucumber yogurt.', 'قدّم مع الطماطم المتفحّمة وطبق الأعشاب (نعناع وريحان وبقدونس وفجل) وماست وخيار.')], active=15)

D('b4', prot=('Sea bass fillets, skin-on (فيليه قاروص), 750 g, in chermoula base (thawed)', 'فيليه قاروص بالجلد 750 جم في قاعدة شرمولة (متفلّج)'),
  drop=['Chermoula', 'Heat'], dropi=['Salad:ing-preserved-lemon', 'Salad:ing-lemon-juice', 'Salad:ing-olive-oil', 'Salad:ing-parsley'],
  refs=[('marinade', 'cmp-chermoula', 74, 'On the fish; herbs added at service', 'على السمك؛ الأعشاب وقت التقديم'), ('sauce', 'cmp-harissa', 20, 'On the side for whoever wants more', 'على الجنب للي عايز زيادة'),
        ('dressing', 'cmp-lemon-vinaigrette', 30, 'On the tomato-cucumber salad', 'على سلطة الطماطم والخيار')],
  tasks=[T('bag', 'Coat the fillets in the chermoula base, bag, freeze flat', 'غطّي الفيليه بقاعدة الشرمولة وكيّس وجمّد مسطّح', 'him', 'friday', 'hands', 8)],
  fire=[f(0, 'Air fryer 200 °C: carrots, zucchini and onion first, 15 min, shaking once; keep warm', 'قلاية هوائية 200 درجة: الجزر والكوسة والبصل الأول 15 دقيقة مع رج مرة؛ خليهم دافيين', 15, 'Roast veg'),
        f(15, 'Air fryer 180 °C: fillets skin-side down on parchment, 8-10 min, until 63 °C and flaking', 'قلاية هوائية 180 درجة: الفيليه على وش الجلد على ورق زبدة من 8 لـ 10 دقايق لحد 63 درجة ويتفتت', 9, 'Cook the fish', 63)],
  her=('Her fillet to 63 °C and opaque.', 'فيليه هي لحد 63 درجة ومعتم.'),
  add=[('At the table', 'lemon-juice 25')],
  finish=[('Squeeze 25 g lemon juice over the fish at the table (never earlier: lemon on fillets for hours turns them chalky).', 'اعصر 25 جم عصير ليمون على السمك على السفرة (مش قبل كده: الليمون على الفيليه لساعات بيخليه ناشف وطباشيري).'), ('Harissa on the side, 20 g for the table.', 'والهريسة على الجنب، 20 جم للسفرة.')], active=12)

D('b5', prot=('Beef tenderloin, sliced thin, in bulgogi marinade (thawed)', 'تندرلوين شرايح رفيعة في تتبيلة بلغوجي (متفلّج)'),
  tags=['variant:bulgogi-wraps'], drop=['Marinade', 'Cucumber quick-kimchi', 'Wrap sauce'],
  refs=[('marinade', 'cmp-bulgogi-marinade', 269, None, None), ('salad', 'cmp-cucumber-quick-kimchi', 35, None, None), ('sauce', 'cmp-bulgogi-wrap-sauce', 41, 'A dab in each wrap', 'نقطة في كل لفّة')],
  tasks=[T('slice', 'Firm the tenderloin 30 min in the freezer, slice thin, coat in the marinade, bag, freeze flat', 'جمّد التندرلوين نص ساعة واقطعه شرايح رفيعة وغطّيه بالتتبيلة وكيّس وجمّد مسطّح', 'him', 'friday', 'hands', 20)],
  fire=[f(0, 'Cut the cucumber and salt it now; it sits 10 min while the pan heats', 'قطّع الخيار وملّحه دلوقتي؛ هيفضل 10 دقايق وإنت بتسخّن المقلاة', 10, 'Salt the cucumber'),
        f(0, 'Pan very hot with 8 g oil; cook the beef in two batches, 2-3 min each, until browned', 'مقلاة سخنة جداً بـ 8 جم زيت؛ اطبخ اللحمة على دفعتين من 2 لـ 3 دقايق لكل دفعة لحد التحمير', 6, 'Sear the beef'),
        f(6, 'Same pan: peppers 3-4 min; her beef 1 min more, to 63 °C', 'نفس المقلاة: الفلفل من 3 لـ 4 دقايق؛ لحمة هي دقيقة زيادة لحد 63 درجة', 4, 'Peppers', 63)],
  her=('Her beef to 63 °C, then rest 3 min (cook her portion last, 1 min more).', 'لحمة هي لحد 63 درجة وبعدين ترتاح 3 دقايق (اطبخها آخر واحدة، دقيقة زيادة).'),
  finish=[('Wrap beef, peppers and cucumber kimchi in romaine with a dab of sauce.', 'لفّ اللحمة والفلفل وكيمتشي الخيار في خس رومين مع نقطة صوص.')], active=15)

D('b6', prot=('Chicken thighs with bone, skin removed, 1.4 kg, in tandoori marinade (thawed)', 'فخاد فراخ بالعضم من غير جلد 1.4 كجم في تتبيلة تندوري (متفلّجة)'),
  tags=['variant:tandoori-chicken'], drop=['Marinade', 'Sauce'], dropi=['Kachumber + veg:ing-cucumber', 'Kachumber + veg:ing-tomato', 'Kachumber + veg:ing-red-onion', 'Kachumber + veg:ing-cilantro', 'Kachumber + veg:ing-lemon-juice', 'Kachumber + veg:ing-cumin', 'Kachumber + veg:ing-salt'],
  refs=[('marinade', 'cmp-tandoori-marinade', 220, None, None), ('salad', 'cmp-kachumber', 30, None, None), ('sauce', 'cmp-mint-coriander-chutney', 70, 'Him 45 g, her 25 g', 'هو 45 جم، هي 25 جم')],
  tasks=[T('marinate', 'Coat the thighs in the tandoori marinade, bag, freeze flat', 'غطّي الفخاد بتتبيلة التندوري وكيّس وجمّد مسطّح', 'him', 'friday', 'hands', 10)],
  fire=[f(0, 'Air fryer 200 °C: cauliflower first, 15 min; keep warm', 'قلاية هوائية 200 درجة: القرنبيط الأول 15 دقيقة؛ خليه دافي', 15, 'Cauliflower'),
        f(15, 'Thighs 22-25 min, flipping at 12, until 74-80 °C and charred at the edges', 'الفخاد من 22 لـ 25 دقيقة مع القلب عند 12 لحد 74-80 درجة وأطرافها محمّرة', 24, 'Air-fry the thighs', 74)],
  her=('Thigh to 74 °C minimum, same for both.', 'الفخدة 74 درجة على الأقل للاتنين.'),
  finish=[('Brush with ghee and squeeze a little fresh lemon over the thighs.', 'ادهن بالسمنة واعصر شوية ليمون طازة على الفخاد.')], active=12)

D('b7', prot=('Chicken thighs, boneless skinless, 750 g, on skewers (thawed)', 'فخاد فراخ بدون عضم وجلد 750 جم على أسياخ (متفلّجة)'),
  tags=['variant:momo-yakitori'], drop=['Tare (glaze)', 'Sunomono', 'Sesame spinach'],
  refs=[('sauce', 'cmp-tare', 50, 'Brush 3 times in the last 4 min', 'ادهن 3 مرات في آخر 4 دقايق'), ('salad', 'cmp-sunomono', 30, None, None), ('side', 'cmp-sesame-spinach', 26, None, None)],
  tasks=[T('cut', 'Cut the thighs to cubes and thread on skewers; freeze flat', 'قطّع الفخاد مكعبات ورصّها على أسياخ وجمّدها مسطّحة', 'her', 'friday', 'hands', 15)],
  fire=[f(0, 'Slice the cucumber paper-thin and salt it now; it sits 10 min while the grill heats', 'قطّع الخيار شرايح رفيعة جداً وملّحه دلوقتي؛ هيفضل 10 دقايق وإنت بتسخّن الشواية', 10, 'Salt the cucumber'),
        f(0, 'Electric grill on max 5 min; skewers on', 'الشواية الكهربا على أعلى درجة 5 دقايق؛ حط الأسياخ', 5, 'Heat the grill'),
        f(5, 'Grill 10-12 min, turning; brush with tare 3 times in the last 4 min; peppers and onion alongside', 'اشوي من 10 لـ 12 دقيقة مع القلب؛ ادهن بالتاري 3 مرات في آخر 4 دقايق ومعاها الفلفل والبصل', 12, 'Grill the yakitori', 74)],
  her=('Chicken to 74 °C, same for both.', 'الفراخ لحد 74 درجة للاتنين.'),
  finish=[('Chili flakes on top; serve with sunomono and sesame spinach.', 'شطة مجروشة فوق؛ قدّم مع الصنومونو وسبانخ السمسم.')], active=18)

D('x1', prot=('Beef shoulder 750 g raw (half of the 1.5 kg batch for this dinner)', 'كتف بقري 750 جم نيء (نص دفعة 1.5 كجم لعشاء النهاردة)'),
  drop=['Pico de gallo (per dinner)', 'Pink onions', 'Smoky yogurt sauce (thick)'], dropi=['Beef + rub:ing-salt', 'Beef + rub:ing-black-pepper', 'Beef + rub:ing-cumin', 'Beef + rub:ing-smoked-paprika', 'Beef + rub:ing-dried-oregano', 'Beef + rub:ing-cinnamon', 'Beef + rub:ing-cayenne', 'Bowl base (per dinner):ing-shatta', 'Bowl base (per dinner):ing-red-chili'],
  tags=['reheat_ok'], half=['Beef + rub', 'Braise'],
  refs=[('rub', 'cmp-pulled-beef-rub', 21, 'On the beef the night before', 'على اللحمة الليلة اللي قبلها'), ('salad', 'cmp-pico-de-gallo', 35, None, None), ('sauce', 'cmp-smoky-yogurt', 80, None, None),
        ('pickle', 'cmp-pink-pickled-onions', 100, None, None), ('sauce', 'cmp-shatta', 10, 'For extra heat', 'للشطة الزيادة')],
  tasks=[T('rub', 'Rub the beef shoulder with the pulled-beef rub; uncovered in the fridge overnight', 'افرك كتف اللحمة ببهارات اللحمة المسحبة؛ من غير غطا في التلاجة ليلة', 'him', 'friday', 'hands', 8),
         T('braise', 'Batch braise: sear 12 min, aromatics, pressure 50 min + 15 natural release, shred, defat, reduce the liquid (two dinners from one batch)', 'تسوية الدفعة: تحمير 12 دقيقة والبصل والتوابل وضغط 50 دقيقة + 15 راحة، وبعدين تقطيع وإزالة الدهن وتقليل السايل (عشاءين من دفعة واحدة)', 'him', 'saturday', 'burner', 40),
         T('pack', 'Portion the shredded beef with its reduced sauce: one dinner fridge, one frozen flat', 'قسّم اللحمة المسحبة مع صوصها: عشاء في التلاجة وعشاء في الفريزر مسطّح', 'her', 'saturday', 'hands', 10, ['braise'])],
  fire=[f(0, 'Reheat the shredded beef with a splash of its sauce in a pan on medium, covered, 6 min', 'سخّن اللحمة المسحبة مع شوية من صوصها في مقلاة على نار متوسطة بغطا 6 دقايق', 6, 'Reheat the beef', 74),
        f(6, 'Spread on a tray and crisp under the oven grill (or air fryer 200 °C) 3-4 min', 'افرد على صينية وحمّر تحت شواية الفرن (أو القلاية 200 درجة) من 3 لـ 4 دقايق', 4, 'Crisp the beef')],
  her=('Reheated steaming hot: 74 °C all through.', 'متسخّنة سخنة جداً: 74 درجة في كل حتة.'),
  finish=[('Bowls: romaine, tomato, cucumber, beef, pico, pink onions, smoky yogurt; lime and cilantro on the beef.', 'أطباق: خس وطماطم وخيار ولحمة وبيكو وبصل وردي وزبادي مدخن؛ وليمون وكزبرة فوق اللحمة.')], active=15)

# ============================================================ AUDIT ROUND 1: chicken burrito bowl (dinner)
# The Friday burrito filling (500 g chicken) scaled to the table's 750 g (x1.5 = 840 g of filling); cooked basmati is his measured carb night.
D('chicken-burrito-bowl', prot=('Protein: 750 g chicken, already cooked into the filling below (thawed or from the fridge)', 'البروتين: 750 جم فراخ متطبخة في الحشوة اللي تحت (متفلّجة أو من التلاجة)'),
  own=[('Salad (cut at service)', 'romaine 250; tomato 250; cucumber 150'), ('Bowl toppings', 'avocado 120; cheddar 90; cilantro 15'), ('His carb night (optional)', 'basmati-cooked 150')],
  refs=[('base', 'cmp-burrito-chicken-filling', 840, 'Friday batch, scaled to 750 g of chicken', 'دفعة الجمعة، مكبّرة لـ 750 جم فراخ'), ('salad', 'cmp-pico-de-gallo', 35, None, None),
        ('sauce', 'cmp-shatta', 10, 'Extra heat', 'شطة زيادة'), ('dressing', 'cmp-lime-chili-dressing', 30, 'On the romaine', 'على الخس')],
  tasks=[], keep=('setout', 'cook'), tags=['chicken', 'burrito'],
  fire=[f(0, 'Reheat the filling in a pan on medium with a splash of water, covered, until steaming hot all through (74 °C)', 'سخّن الحشوة في مقلاة على نار متوسطة مع شوية مية وبغطا لحد ما تطلّع بخار في النص (74 درجة)', 8, 'Reheat the filling', 74),
        f(4, 'His carb night only: warm the 150 g cooked basmati 2 min in a pan with a splash of water', 'ليلة الكارب بتاعه بس: سخّن 150 جم أرز بسمتي مطبوخ دقيقتين في مقلاة مع شوية مية', 2, 'Warm the rice')],
  her=('Filling steaming hot all through (74 °C), same for both.', 'الحشوة سخنة جداً في النص (74 درجة) للاتنين.'),
  finish=[('Build the bowls on the romaine: filling, pico de gallo, avocado, cheddar and cilantro; his rice on the side.', 'رتّب الأطباق على الخس: الحشوة والبيكو دي جايو والأفوكادو والشيدر والكزبرة؛ والأرز بتاعه على الجنب.')], active=15)

# ============================================================ SCOUT DISHES
SAL = 'Salad (cut at service)'


def S(did, **kw):
    D('scout-' + did, **kw)


S('kofta-el-hati', prot=('Kofta mix (beef + lamb) shaped on skewers, thawed', 'خلطة كفتة (بقري + ضاني) على أسياخ، متفلّجة'),
  drop=['Sauce', 'Salad'], dropi=['Kofta:ing-allspice', 'Kofta:ing-sumac', 'Kofta:ing-sweet-paprika', 'Kofta:ing-nutmeg', 'Kofta:ing-black-pepper'],
  add=[(SAL, 'tomato 300; red-onion 70; parsley 20')],
  refs=[('rub', 'cmp-kebab-spice', 14, 'Kneaded into the kofta', 'متعجنة في الكفتة'), ('sauce', 'cmp-tahini-lemon', 100, None, None), ('dressing', 'cmp-sumac-lemon-dressing', 40, 'On the tomato-onion salad', 'على سلطة الطماطم والبصل')],
  tasks=[T('shape', 'Knead the kofta with the kebab spice, press on skewers, freeze flat', 'اعجن الكفتة ببهارات الكباب وشكّلها على أسياخ وجمّدها مسطّحة', 'him', 'friday', 'hands', 20)],
  fire=[f(0, 'Electric grill on max 5 min', 'الشواية الكهربا على أعلى درجة 5 دقايق', 5, 'Heat the grill'),
        f(5, 'Grill the kofta 4-5 min per side, 9-10 min in total, until charred and cooked through', 'اشوي الكفتة من 4 لـ 5 دقايق على كل وش، 9 لـ 10 دقايق إجمالي، لحد التحمير والاستواء', 10, 'Grill the kofta', 71)],
  her=('Her kofta to 71 °C at the centre.', 'كفتة هي لحد 71 درجة في النص.'),
  finish=[('Serve the kofta over the tomato-onion salad and spoon the tahini over.', 'قدّم الكفتة فوق سلطة الطماطم والبصل واسكب الطحينة فوقها.')], active=15)

S('singari-sea-bass', prot=('Whole sea bass (قاروص), 1.7 kg, cleaned, rubbed with cumin and salt', 'قاروص كامل 1.7 كجم منضّف ومتتبّل بالكمون والملح'),
  drop=['Sauce', 'Salad'], add=[(SAL, 'romaine 200; cucumber 200; tomato 150')],
  refs=[('sauce', 'cmp-tahini-lemon', 100, None, None), ('dressing', 'cmp-lemon-vinaigrette', 40, 'On the green salad', 'على السلطة الخضرا')],
  tasks=[T('clean', 'Clean and score the sea bass; fridge', 'نضّف القاروص وشرّطه؛ في التلاجة', 'him', 'friday', 'hands', 10), T('topping', 'Make the singari topping (tomato, onion, pepper, garlic, cilantro, chili)', 'جهّز تغطية السنجاري (طماطم وبصل وفلفل وثوم وكزبرة وشطة)', 'her', 'day_before', 'hands', 15)],
  fire=[f(0, 'Oven 220 °C; pile the topping over the fish and fold the foil into a loose tent', 'فرن 220 درجة؛ كوّم التغطية على السمكة واطوي الفويل خيمة مفتوحة', 4, 'Heat the oven'),
        f(4, 'Bake 22 min, open the foil and bake 5 min more; 63 °C at the thickest part', 'اخبز 22 دقيقة وافتح الفويل واخبز 5 دقايق زيادة؛ 63 درجة عند أسمك جزء', 27, 'Bake the fish', 63)],
  her=('Her fish to 63 °C and opaque; bones removed.', 'سمك هي لحد 63 درجة ومعتم؛ من غير شوك.'), active=15)

S('lebanese-lemon-garlic-chicken', prot=('Chicken thighs 400 g + breast 350 g in lemon-garlic marinade (thawed)', 'فخاد 400 جم وصدور 350 جم فراخ في تتبيلة ليمون وثوم (متفلّجة)'),
  drop=['Marinade', 'Sauce', 'Fattoush'], add=[('At thaw (add to bag)', 'lemon-juice 40'), ('Extra heat', 'red-pepper-flakes 3')], keep=('setout', 'cook'),
  refs=[('marinade', 'cmp-lemon-garlic-marinade', 159, 'Frozen flat on the chicken; the lemon goes in at thaw', 'متجمّدة مسطّحة على الفراخ؛ الليمون بيتضاف وقت الفك'), ('sauce', 'cmp-garlic-yogurt', 100, 'Warm gently 2 min with the tahini', 'سخّنه بهدوء دقيقتين مع الطحينة'), ('sauce', 'cmp-tahini-lemon', 50, None, None), ('salad', 'cmp-fattoush', 50, None, None)],
  tasks=[T('thaw', 'Move the chicken bag to the fridge and stir in 40 g lemon juice (up to 24 h in the lemon)', 'انقل كيس الفراخ للتلاجة وقلّب فيه 40 جم عصير ليمون (لحد 24 ساعة في الليمون)', 'either', 'at_thaw', 'hands', 2),
         T('marinate', 'Coat the chicken in the lemon-garlic marinade (no lemon), bag flat and freeze', 'غطّي الفراخ بتتبيلة الليمون والثوم (من غير ليمون) وكيّس وجمّد مسطّح', 'him', 'friday', 'hands', 10)],
  fire=[f(0, 'Electric grill on max 5 min; thread the chicken on skewers', 'الشواية الكهربا على أعلى درجة 5 دقايق؛ رصّ الفراخ على أسياخ', 5, 'Heat the grill'),
        f(5, 'Grill 6 min per side, 12 min in total, until charred in places; 74 °C for both, rest 3 min', 'اشوي 6 دقايق على كل وش، 12 دقيقة إجمالي لحد التحمير؛ 74 درجة للاتنين وسيّب 3 دقايق', 12, 'Grill the chicken', 74),
        f(14, 'Warm the garlic yogurt with the tahini sauce 2 min on low in a small pan', 'سخّن زبادي الثوم مع صوص الطحينة دقيقتين على نار هادية في حلة صغيرة', 2, 'Warm the sauce')],
  her=('Chicken to 74 °C, same for both.', 'الفراخ لحد 74 درجة للاتنين.'),
  finish=[('Finish the plates with a pinch of chili flakes (3 g for the table).', 'رش شطة مجروشة على الأطباق (3 جم للسفرة).')], active=15)

S('tavuk-sis', prot=('Chicken thighs, boneless skinless, 750 g, in red-pepper marinade (thawed)', 'فخاد فراخ بدون عضم وجلد 750 جم في تتبيلة فلفل أحمر (متفلّجة)'),
  drop=['Marinade', 'Cacik', 'Salad'], add=[(SAL, 'romaine 150; tomato 200')],
  refs=[('marinade', 'cmp-red-pepper-marinade', 120, None, None), ('sauce', 'cmp-mast-o-khiar', 205, 'As cacik: add a little olive oil', 'كجاجيك: ضيف شوية زيت زيتون'), ('dressing', 'cmp-lemon-vinaigrette', 30, None, None)],
  tasks=[T('marinate', 'Coat the thighs in the red-pepper marinade (no vinegar yet), thread on skewers, freeze flat', 'غطّي الفخاد بتتبيلة الفلفل الأحمر (من غير خل لسه) ورصّها على أسياخ وجمّدها مسطّحة', 'him', 'friday', 'hands', 15)],
  fire=[f(0, 'Electric grill on max 5 min; skewers on, peppers and onion alongside', 'الشواية الكهربا على أعلى درجة 5 دقايق؛ حط الأسياخ والفلفل والبصل جنبها', 5, 'Heat the grill'),
        f(5, 'Grill 4 min per side, 12-14 min in total; 74 °C for both', 'اشوي 4 دقايق على كل وش، 12 لـ 14 دقيقة إجمالي؛ 74 درجة للاتنين', 13, 'Grill the sis', 74)],
  her=('Chicken to 74 °C, same for both.', 'الفراخ لحد 74 درجة للاتنين.'), active=15)

S('adana-kebab', prot=('Adana mince (lamb + beef) shaped on skewers, thawed', 'خلطة أضنة (ضاني + بقري) على أسياخ، متفلّجة'),
  tags=['variant:adana-kebab'], drop=['Sumac onions'], dropi=['Kebab:ing-sumac', 'Kebab:ing-cumin', 'Kebab:ing-smoked-paprika', 'Side:ing-greek-yogurt'],
  refs=[('rub', 'cmp-kebab-spice', 14, 'Kneaded into the mince', 'متعجنة في اللحمة'), ('pickle', 'cmp-sumac-onions', 150, 'Serve the kebab on top', 'قدّم الكباب فوقه'), ('sauce', 'cmp-garlic-yogurt', 150, None, None)],
  tasks=[T('knead', 'Knead the Adana mix with the kebab spice and shape on skewers; freeze flat', 'اعجن خلطة أضنة ببهارات الكباب وشكّل على أسياخ وجمّد مسطّح', 'him', 'friday', 'hands', 20)],
  fire=[f(0, 'Electric grill on max 5 min; mould the chilled mince on the skewers if not frozen shaped', 'الشواية الكهربا على أعلى درجة 5 دقايق', 5, 'Heat the grill'),
        f(5, 'Grill 4 min per side, 8-10 min in total; tomatoes and chilies alongside', 'اشوي 4 دقايق على كل وش، 8 لـ 10 دقايق إجمالي؛ والطماطم والشطة جنبها', 9, 'Grill the Adana', 71)],
  her=('Her kebab to 71 °C at the centre (mince).', 'كباب هي لحد 71 درجة في النص (مفروم).'), active=15)

S('joojeh-kabab', prot=('Chicken breast 400 g + thigh 350 g in joojeh marinade, on skewers (thawed)', 'صدور 400 جم وفخاد 350 جم في تتبيلة جوجة على أسياخ (متفلّجة)'),
  tags=['variant:joojeh-kabab'], drop=['Marinade', 'Baste', 'Mast-o-khiar', 'Shirazi salad'], add=[('At thaw (add to bag)', 'lemon-juice 30'), (SAL, 'tomato 250; cucumber 250; red-onion 60'), ('Extra heat', 'red-pepper-flakes 2')], keep=('setout', 'cook'),
  refs=[('marinade', 'cmp-joojeh-marinade', 201, 'Frozen flat on the chicken; the lemon goes in at thaw', 'متجمّدة مسطّحة على الفراخ؛ الليمون بيتضاف وقت الفك'), ('sauce', 'cmp-saffron-butter', 15, 'Melt and baste', 'دوّبها وادهن بيها'), ('sauce', 'cmp-mast-o-khiar', 205, None, None), ('dressing', 'cmp-lime-chili-dressing', 30, 'Shirazi salad', 'سلطة شيرازي')],
  tasks=[T('thaw', 'Move the bag to the fridge and stir in 30 g lemon juice (up to 24 h in the lemon)', 'انقل الكيس للتلاجة وقلّب فيه 30 جم عصير ليمون (لحد 24 ساعة في الليمون)', 'either', 'at_thaw', 'hands', 2),
         T('marinate', 'Coat the chicken in the joojeh marinade (no lemon) and thread on skewers; freeze flat', 'غطّي الفراخ بتتبيلة الجوجة (من غير ليمون) ورصّها على أسياخ وجمّدها مسطّحة', 'him', 'friday', 'hands', 15)],
  fire=[f(0, 'Electric grill on max 5 min; skewers on', 'الشواية الكهربا على أعلى درجة 5 دقايق؛ حط الأسياخ', 5, 'Heat the grill'),
        f(5, 'Grill 5 min per side, 10-12 min in total, basting with the melted saffron butter', 'اشوي 5 دقايق على كل وش، 10 لـ 12 دقيقة إجمالي مع الدهان بزبدة الزعفران', 11, 'Grill the joojeh', 74)],
  her=('Chicken to 74 °C, same for both; rest 3 min.', 'الفراخ لحد 74 درجة للاتنين؛ سيّب 3 دقايق.'),
  finish=[('Finish the skewers with a pinch of chili flakes (2 g for the table); the saffron stays the star.', 'رش شطة مجروشة على الأسياخ (2 جم للسفرة)؛ والزعفران يفضل هو النجم.')], active=15)

S('kabab-koobideh', prot=('Koobideh mince (beef + lamb) pressed on skewers, thawed', 'خلطة كوبيده (بقري + ضاني) على أسياخ، متفلّجة'),
  drop=['Baste', 'Mast-o-khiar'], dropi=['Kebab:ing-sweet-paprika', 'Kebab:ing-sumac', 'Kebab:ing-turmeric', 'Kebab:ing-black-pepper'],
  refs=[('rub', 'cmp-kebab-spice', 12, 'Kneaded into the mince', 'متعجنة في اللحمة'), ('sauce', 'cmp-saffron-butter', 30, 'Baste while grilling', 'ادهن بيها وهو بيتشوي'), ('sauce', 'cmp-mast-o-khiar', 205, None, None)],
  tasks=[T('mix', 'Knead the koobideh mix (grated onion squeezed dry) with the kebab spice, press on skewers; freeze flat', 'اعجن خلطة الكوبيده (بصل مبشور معصور) ببهارات الكباب وشكّلها على أسياخ وجمّدها مسطّحة', 'him', 'friday', 'hands', 20)],
  fire=[f(0, 'Electric grill on max 5 min', 'الشواية الكهربا على أعلى درجة 5 دقايق', 5, 'Heat the grill'),
        f(5, 'Grill 4 min per side, 8-10 min in total, basting with saffron butter; tomatoes, peppers and onion alongside 6 min', 'اشوي 4 دقايق على كل وش، 8 لـ 10 دقايق إجمالي مع الدهان بزبدة الزعفران؛ والطماطم والفلفل والبصل جنبها 6 دقايق', 10, 'Grill the koobideh', 71)],
  her=('Her kebab to 71 °C at the centre.', 'كباب هي لحد 71 درجة في النص.'), active=15)

S('chimichurri-steak', prot=('Beef tenderloin steaks, 750 g, salted 20 min ahead', 'ستيك تندرلوين 750 جم متمّلح قبلها بـ 20 دقيقة'),
  tags=['variant:chimichurri-steak'], early=['cmp-chimichurri'], drop=['Chimichurri', 'Salad'], add=[(SAL, 'arugula 100; tomato 250; cucumber 200'), ('Extra heat', 'red-pepper-flakes 2 extra chili flakes for the "extra-chili" version')],
  refs=[('sauce', 'cmp-chimichurri', 45, None, None), ('dressing', 'cmp-lemon-vinaigrette', 35, None, None)],
  tasks=[T('portion', 'Portion the tenderloin into steaks and bag; freeze flat', 'قسّم التندرلوين ستيك وكيّسه وجمّده مسطّح', 'him', 'friday', 'hands', 10)],
  fire=[f(0, 'Steaks out 20 min ahead and salted; heavy pan smoking hot', 'طلّع الستيك قبلها بـ 20 دقيقة وملّحه؛ مقلاة تقيلة تدخّن', 4, 'Heat the pan'),
        f(4, 'Sear 3-4 min per side for medium-rare (his 54-56 °C); hers 5 min per side to 63 °C', 'حمّر من 3 لـ 4 دقايق على كل وش ميديوم رير (بتاعك 54-56 درجة)؛ وبتاعت هي 5 دقايق على كل وش لحد 63 درجة', 8, 'Sear the steaks', 56),
        f(12, 'Hers to 63 °C, then rest all steaks 3 min; slice against the grain', 'بتاعت هي لحد 63 درجة، وبعدين سيّب الستيك 3 دقايق؛ وقطّعه عكس الألياف', 3, 'Rest', 63)],
  her=('Her steak to 63 °C, then rest 3 min.', 'ستيك هي لحد 63 درجة وبعدين يرتاح 3 دقايق.'), active=15)

S('pollo-a-la-brasa', prot=('Chicken thighs, boneless skinless, 750 g, in brasa marinade (thawed)', 'فخاد فراخ بدون عضم وجلد 750 جم في تتبيلة براسا (متفلّجة)'),
  tags=['variant:pollo-a-la-brasa'], drop=['Marinade', 'Aji verde', 'Salad'], add=[('At thaw (add to bag)', 'lime-juice 30'), (SAL, 'romaine 150; tomato 250; cucumber 250; red-onion 50')], keep=('setout', 'cook'),
  refs=[('marinade', 'cmp-brasa-marinade', 76, None, None), ('sauce', 'cmp-aji-verde', 100, None, None), ('dressing', 'cmp-lime-chili-dressing', 35, None, None)],
  tasks=[T('thaw', 'Move the bag to the fridge and add 30 g lime juice', 'انقل الكيس للتلاجة وضيف 30 جم عصير ليمون أخضر (فك التجميد)', 'either', 'at_thaw', 'hands', 2),
         T('marinate', 'Coat the thighs in the brasa marinade, bag, freeze flat', 'غطّي الفخاد بتتبيلة البراسا وكيّس وجمّد مسطّح', 'him', 'friday', 'hands', 10)],
  fire=[f(0, 'Electric grill on max 5 min; thighs flat', 'الشواية الكهربا على أعلى درجة 5 دقايق؛ الفخاد مفرودة', 5, 'Heat the grill'),
        f(5, 'Grill 6 min per side, 12-14 min in total; 74 °C for both, rest 3 min', 'اشوي 6 دقايق على كل وش، 12 لـ 14 دقيقة إجمالي؛ 74 درجة للاتنين وسيّب 3 دقايق', 13, 'Grill the thighs', 74)],
  her=('Thigh to 74 °C, same for both.', 'الفخدة لحد 74 درجة للاتنين.'), active=15)

S('anticuchos-de-lomo', prot=('Beef tenderloin cubes, 750 g, in red-pepper marinade, on skewers (thawed)', 'مكعبات تندرلوين 750 جم في تتبيلة فلفل أحمر على أسياخ (متفلّجة)'),
  drop=['Marinade', 'Sauce', 'Salad'], add=[(SAL, 'romaine 150; tomato 250; cucumber 200; red-onion 50'), ('Finish', 'cilantro 15 chopped')],
  refs=[('marinade', 'cmp-red-pepper-marinade', 120, None, None), ('sauce', 'cmp-harissa-yogurt', 100, 'Chili-yogurt sauce', 'صوص زبادي بالشطة'), ('dressing', 'cmp-lime-chili-dressing', 35, None, None)],
  tasks=[T('marinate', 'Coat the beef cubes in the red-pepper marinade, thread on skewers, freeze flat', 'غطّي مكعبات اللحمة بتتبيلة الفلفل الأحمر ورصّها على أسياخ وجمّدها مسطّحة', 'him', 'friday', 'hands', 15)],
  fire=[f(0, 'Electric grill on max 5 min', 'الشواية الكهربا على أعلى درجة 5 دقايق', 5, 'Heat the grill'),
        f(5, 'Grill 3 min per side, 6-8 min in total; her skewers 2 min more to 63 °C; rest 3 min', 'اشوي 3 دقايق على كل وش، 6 لـ 8 دقايق إجمالي؛ أسياخ هي دقيقتين زيادة لحد 63 درجة؛ سيّب 3 دقايق', 8, 'Grill the anticuchos', 63)],
  her=('Her skewers to 63 °C, then rest 3 min.', 'أسياخ هي لحد 63 درجة وبعدين ترتاح 3 دقايق.'), active=15)

S('frango-piri-piri', prot=('Chicken thighs, boneless skinless, 750 g, in peri-peri paste (thawed)', 'فخاد فراخ بدون عضم وجلد 750 جم في معجون بيري بيري (متفلّجة)'),
  drop=['Marinade', 'Piri-piri sauce', 'Salad'], add=[('At thaw (add to bag)', 'lemon-juice 25'), (SAL, 'cucumber 250; tomato 300; red-onion 50; parsley 15')],
  refs=[('marinade', 'cmp-peri-peri-paste', 90, None, None), ('sauce', 'cmp-peri-peri-sauce', 60, 'Spoon over at the end', 'اسكب فوقها في الآخر'), ('dressing', 'cmp-lemon-vinaigrette', 35, None, None)],
  tasks=[T('marinate', 'Coat the thighs in the peri-peri paste, bag, freeze flat', 'غطّي الفخاد بمعجون البيري بيري وكيّس وجمّد مسطّح', 'him', 'friday', 'hands', 10)],
  fire=[f(0, 'Electric grill on max 5 min; thighs flat', 'الشواية الكهربا على أعلى درجة 5 دقايق؛ الفخاد مفرودة', 5, 'Heat the grill'),
        f(5, 'Grill 6 min per side, 12-14 min in total; 74 °C for both, rest 3 min', 'اشوي 6 دقايق على كل وش، 12 لـ 14 دقيقة إجمالي؛ 74 درجة للاتنين وسيّب 3 دقايق', 13, 'Grill the thighs', 74)],
  her=('Thigh to 74 °C, same for both.', 'الفخدة لحد 74 درجة للاتنين.'), active=15)

S('ojingeo-gui', prot=('Calamari, cleaned, 750 g', 'كاليماري منضّف 750 جم'),
  drop=['Paste'], refs=[('marinade', 'cmp-korean-chili-paste', 145, 'Toss the calamari 30 min before cooking', 'قلّب الكاليماري فيها قبل الطبخ بنص ساعة')],
  tasks=[T('clean', 'Clean the calamari, cut into rings and scored pieces; fridge', 'نضّف الكاليماري وقطّعه حلقات وقطع مشرّطة؛ في التلاجة', 'him', 'day_before', 'hands', 15), T('coat', 'Toss the calamari with the chili paste 30 min before cooking', 'قلّب الكاليماري بمعجون الشطة قبل الطبخ بنص ساعة', 'her', 'cook_day', 'hands', 3)],
  fire=[f(0, 'Heavy pan or grill on max 5 min', 'مقلاة تقيلة أو الشواية على أعلى درجة 5 دقايق', 5, 'Heat the pan'),
        f(5, 'Sear the calamari in two batches, 2-3 min per side, until fully opaque and firm; no longer or it turns rubbery', 'حمّر الكاليماري على دفعتين من 2 لـ 3 دقايق على كل وش لحد ما يبقى معتم وتقيل؛ مش أكتر عشان ما يبقاش مطاط', 6, 'Sear the calamari')],
  her=('Her calamari fully opaque and firm (63 °C).', 'كاليماري هي معتم وتقيل تماماً (63 درجة).'),
  finish=[('Sesame on top; serve in romaine leaves with cucumber and red onion.', 'سمسم فوق؛ قدّم في أوراق خس رومين مع الخيار والبصل الأحمر.')], active=15)

S('bulgogi', prot=('Beef tenderloin, sliced thin, in bulgogi marinade (thawed)', 'تندرلوين شرايح رفيعة في تتبيلة بلغوجي (متفلّج)'),
  tags=['variant:bulgogi-wraps'], drop=['Marinade', 'Cucumber salad'],
  refs=[('marinade', 'cmp-bulgogi-marinade', 269, None, None), ('salad', 'cmp-cucumber-quick-kimchi', 35, None, None)],
  tasks=[T('slice', 'Slice the beef thin, coat in the bulgogi marinade, bag, freeze flat', 'قطّع اللحمة شرايح رفيعة وغطّيها بتتبيلة البلغوجي وكيّس وجمّد مسطّح', 'him', 'friday', 'hands', 20)],
  fire=[f(0, 'Cut the cucumber and salt it now; it sits 10 min while the pan heats', 'قطّع الخيار وملّحه دلوقتي؛ هيفضل 10 دقايق وإنت بتسخّن المقلاة', 10, 'Salt the cucumber'),
        f(0, 'Heavy pan on high 4 min', 'مقلاة تقيلة على أعلى نار 4 دقايق', 4, 'Heat the pan'),
        f(4, 'Sear the beef in 3 batches, 2 min per batch, until browned at the edges', 'حمّر اللحمة على 3 دفعات، دقيقتين للدفعة، لحد ما أطرافها تحمّر', 6, 'Sear the beef'),
        f(10, 'Return all beef to the pan 1 min; her portion to 63 °C, then rest 3 min', 'رجّع كل اللحمة للمقلاة دقيقة؛ ولحمة هي لحد 63 درجة وسيبها ترتاح 3 دقايق', 1, 'Finish the beef', 63)],
  her=('Her beef to 63 °C, then rest 3 min.', 'لحمة هي لحد 63 درجة وبعدين ترتاح 3 دقايق.'),
  finish=[('Sesame on top; serve in romaine leaves with the cucumber kimchi.', 'سمسم فوق؛ قدّم في أوراق خس رومين مع كيمتشي الخيار.')], active=15)

S('teba-shio', prot=('Chicken wings, 1.4 kg, dry-brined', 'أجنحة فراخ 1.4 كجم متمّلحة جاف'),
  drop=['Shichimi mix', 'Salad'], add=[('Salad (cut at service)', 'romaine 150')],
  refs=[('rub', 'cmp-shichimi-mix', 13, 'Dust over at the end', 'رشّها في الآخر'), ('salad', 'cmp-sunomono', 30, None, None)],
  tasks=[T('brine', 'Dry-brine the wings (salt, pepper, ginger) on a rack, uncovered in the fridge for 2 h, then bag flat and freeze (a Saturday or Sunday dinner stays uncovered in the fridge overnight instead)', 'ملّح الأجنحة جاف (ملح وفلفل وجنزبيل) على رف من غير غطا في التلاجة ساعتين وبعدين كيّسها مسطّحة وجمّدها (عشا السبت أو الأحد بيفضل من غير غطا في التلاجة ليلة بدل الفريزر)', 'him', 'friday', 'hands', 8)],
  fire=[f(0, 'Slice the cucumber paper-thin and salt it now; it sits 10 min while the grill heats', 'قطّع الخيار شرايح رفيعة جداً وملّحه دلوقتي؛ هيفضل 10 دقايق وإنت بتسخّن الشواية', 10, 'Salt the cucumber'),
        f(0, 'Heat the air fryer or oven to 200 °C', 'سخّن القلاية الهوائية أو الفرن على 200 درجة', 5, 'Heat the fryer'),
        f(5, 'Cook the wings 20 min, turn, then 10-12 min more until deep gold and crisp', 'اطبخ الأجنحة 20 دقيقة وقلّبها وبعدين 10 لـ 12 دقيقة زيادة لحد ما تبقى دهبي غامق ومقرمشة', 31, 'Crisp the wings', 74)],
  her=('Wings to 74 °C at the thickest joint, same for both.', 'الأجنحة لحد 74 درجة عند أسمك مفصل للاتنين.'),
  finish=[('Dust with the shichimi mix and serve with lemon wedges and the cucumber sunomono.', 'رشّ بخلطة الشيتشيمي وقدّم مع حتت ليمون وصنومونو الخيار.')], active=20)

S('momo-yakitori', prot=('Chicken thighs, boneless skinless, 750 g, on skewers (thawed)', 'فخاد فراخ بدون عضم وجلد 750 جم على أسياخ (متفلّجة)'),
  tags=['variant:momo-yakitori'], drop=['Tare', 'Dust', 'Sunomono'],
  refs=[('sauce', 'cmp-tare', 50, 'Brush each turn', 'ادهن مع كل قلب'), ('rub', 'cmp-shichimi-mix', 13, None, None), ('salad', 'cmp-sunomono', 30, None, None)],
  tasks=[T('skewer', 'Thread the thigh cubes on skewers; freeze flat', 'رصّ مكعبات الفخاد على أسياخ وجمّدها مسطّحة', 'her', 'friday', 'hands', 15)],
  fire=[f(0, 'Slice the cucumber paper-thin and salt it now; it sits 10 min while the grill heats', 'قطّع الخيار شرايح رفيعة جداً وملّحه دلوقتي؛ هيفضل 10 دقايق وإنت بتسخّن الشواية', 10, 'Salt the cucumber'),
        f(0, 'Electric grill on max 5 min; skewers on', 'الشواية الكهربا على أعلى درجة 5 دقايق؛ حط الأسياخ', 5, 'Heat the grill'),
        f(5, 'Grill 4 min per side, 10-12 min in total, brushing with tare at each turn', 'اشوي 4 دقايق على كل وش، 10 لـ 12 دقيقة إجمالي مع الدهان بالتاري كل قلبة', 11, 'Grill the yakitori', 74)],
  her=('Chicken to 74 °C, same for both.', 'الفراخ لحد 74 درجة للاتنين.'),
  finish=[('Dust with the shichimi mix; serve beside the sunomono.', 'رشّ بالشيتشيمي وقدّم جنب الصنومونو.')], active=15)

S('tandoori-prawns', prot=('Shrimp, peeled, 750 g (coated 30 min before cooking)', 'جمبري مقشر 750 جم (متتبّل قبل الطبخ بنص ساعة)'),
  pull_groups=['Paste'], drop=['Salad'], dropi=['Paste:ing-red-pepper-flakes', 'Paste:ing-cumin', 'Paste:ing-coriander-ground', 'Paste:ing-cinnamon', 'Paste:ing-cardamom', 'Paste:ing-black-pepper', 'Chutney:ing-mint', 'Chutney:ing-cilantro', 'Chutney:ing-green-chili', 'Chutney:ing-lemon-juice', 'Chutney:ing-greek-yogurt', 'Chutney:ing-salt'],
  add=[(SAL, 'cucumber 300; red-onion 70; tomato 200')],
  refs=[('rub', 'cmp-tandoori-dry-mix', 14, 'In the yogurt paste', 'في معجون الزبادي'), ('sauce', 'cmp-mint-coriander-chutney', 70, None, None), ('dressing', 'cmp-lemon-vinaigrette', 30, None, None)],
  tasks=[T('coat', 'Toss the shrimp with the yogurt-tandoori paste 30 min before cooking', 'قلّب الجمبري بمعجون الزبادي والتندوري قبل الطبخ بنص ساعة', 'her', 'cook_day', 'hands', 5)],
  fire=[f(0, 'Heavy pan or grill on max 5 min', 'مقلاة تقيلة أو الشواية على أعلى درجة 5 دقايق', 5, 'Heat the pan'),
        f(5, 'Sear the shrimp 2 min per side in two batches until just opaque', 'حمّر الجمبري دقيقتين على كل وش على دفعتين لحد ما يبقى معتم', 8, 'Sear the shrimp')],
  her=('Her shrimp fully opaque; rest 1 min.', 'جمبري هي معتم تماماً؛ سيّب دقيقة.'), active=10)

S('tandoori-chicken', prot=('Chicken thighs, boneless skinless, 750 g, in tandoori marinade (thawed)', 'فخاد فراخ بدون عضم وجلد 750 جم في تتبيلة تندوري (متفلّجة)'),
  tags=['variant:tandoori-chicken'], drop=['Marinade', 'Raita', 'Salad'],
  refs=[('marinade', 'cmp-tandoori-marinade', 220, None, None), ('sauce', 'cmp-mast-o-khiar', 205, 'As raita: add a pinch of cumin', 'كرايتا: ضيف رشة كمون'), ('sauce', 'cmp-mint-coriander-chutney', 70, None, None), ('salad', 'cmp-kachumber', 30, None, None)],
  tasks=[T('marinate', 'Coat the thighs in the tandoori marinade, bag, freeze flat', 'غطّي الفخاد بتتبيلة التندوري وكيّس وجمّد مسطّح', 'him', 'friday', 'hands', 10)],
  fire=[f(0, 'Oven or air fryer to 230 °C', 'فرن أو قلاية هوائية على 230 درجة', 5, 'Heat the oven'),
        f(5, 'Thighs on a rack 14 min, turn, brush with oil, 8-10 min more until charred; 74 °C', 'الفخاد على رف 14 دقيقة وقلّبها وادهنها بالزيت و8 لـ 10 دقايق زيادة لحد التحمير؛ 74 درجة', 24, 'Cook the thighs', 74)],
  her=('Thigh to 74 °C, same for both; rest 3 min.', 'الفخدة لحد 74 درجة للاتنين؛ سيّب 3 دقايق.'), active=18)

S('pollo-asado', prot=('Chicken thighs, boneless skinless, 750 g, in citrus asada marinade (thawed)', 'فخاد فراخ بدون عضم وجلد 750 جم في تتبيلة أسادا بالحمضيات (متفلّجة)'),
  drop=['Marinade', 'Pico de gallo'], keep=('setout', 'cook'),
  refs=[('marinade', 'cmp-citrus-asada-marinade', 69, None, None), ('salad', 'cmp-pico-de-gallo', 35, None, None)],
  tasks=[T('thaw', 'Move the bag to the fridge and add the orange juice, lime juice and vinegar (up to 24 h in the citrus)', 'انقل الكيس للتلاجة وضيف عصير البرتقال وعصير الليمون الأخضر والخل (لحد 24 ساعة في الحمضيات)', 'either', 'at_thaw', 'hands', 2),
         T('marinate', 'Coat the thighs in the asada marinade, bag, freeze flat', 'غطّي الفخاد بتتبيلة الأسادا وكيّس وجمّد مسطّح', 'him', 'friday', 'hands', 10)],
  fire=[f(0, 'Electric grill on max 5 min; thighs flat', 'الشواية الكهربا على أعلى درجة 5 دقايق؛ الفخاد مفرودة', 5, 'Heat the grill'),
        f(5, 'Grill 6 min per side, 12-14 min in total; 74 °C for both, rest 3 min', 'اشوي 6 دقايق على كل وش، 12 لـ 14 دقيقة إجمالي؛ 74 درجة للاتنين وسيّب 3 دقايق', 13, 'Grill the thighs', 74)],
  her=('Thigh to 74 °C, same for both.', 'الفخدة لحد 74 درجة للاتنين.'),
  finish=[('Slice and serve with pico de gallo, avocado, yogurt and romaine.', 'قطّع وقدّم مع بيكو دي جايو وأفوكادو وزبادي وخس.')], active=15)

S('carne-asada', prot=('Beef tenderloin steaks, 750 g, frozen in the spice paste (citrus 2-4 h before cooking)', 'ستيك تندرلوين 750 جم متجمّد في معجون التوابل (الحمضيات قبل الطبخ من ساعتين لـ 4 ساعات)'),
  drop=['Marinade', 'Pico de gallo'], add=[('Citrus, added 2-4 h before cooking (not frozen)', 'orange-juice 50; lime-juice 30; apple-cider-vinegar 15'), ('Finish', 'cilantro 15 chopped')], keep=('setout', 'cook'),
  refs=[('marinade', 'cmp-citrus-steak-marinade', 69, 'Frozen flat on the steaks; the citrus goes on 2-4 h before cooking', 'متجمّد مسطّح على الستيك؛ الحمضيات بتتحط قبل الطبخ من ساعتين لـ 4 ساعات'), ('salad', 'cmp-pico-de-gallo', 35, None, None)],
  tasks=[T('thaw', 'Move the steaks from the freezer to the fridge', 'انقل الستيك من الفريزر للتلاجة', 'either', 'day_before', 'hands', 2),
         T('marinate', 'Add the citrus (50 ml orange juice, 30 g lime juice, 15 g cider vinegar) to the steaks 2-4 h before cooking (cook-day afternoon)', 'ضيف الحمضيات (50 مل عصير برتقال و30 جم عصير ليمون أخضر و15 جم خل تفاح) على الستيك قبل الطبخ من ساعتين لـ 4 ساعات (بعد ضهر يوم الطبخ)', 'her', 'cook_day', 'hands', 5)],
  fire=[f(0, 'Heavy pan or grill on max 5 min', 'مقلاة تقيلة أو الشواية على أعلى درجة 5 دقايق', 5, 'Heat the pan'),
        f(5, 'Sear the steaks 3-4 min per side for his; hers to 63 °C; rest 4 min', 'حمّر الستيك من 3 لـ 4 دقايق على كل وش لبتاعك؛ وبتاعت هي لحد 63 درجة؛ سيّب 4 دقايق', 9, 'Sear the steaks', 63)],
  her=('Her steak to 63 °C, then rest 3-4 min.', 'ستيك هي لحد 63 درجة وبعدين يرتاح من 3 لـ 4 دقايق.'),
  finish=[('Slice thin against the grain over the pico de gallo; avocado and romaine beside.', 'قطّع رفيع عكس الألياف فوق البيكو دي جايو؛ والأفوكادو والخس جنبه.')], active=15)

S('katmis-mtsvadi', prot=('Chicken thighs, boneless skinless, 750 g, in pomegranate marinade, on skewers', 'فخاد فراخ بدون عضم وجلد 750 جم في تتبيلة رمان على أسياخ'),
  drop=['Marinade', 'Sauce', 'Salad'], add=[(SAL, 'romaine 150; tomato 250; cucumber 250'), ('Extra heat', 'red-pepper-flakes 3')],
  refs=[('marinade', 'cmp-pomegranate-marinade', 160, None, None), ('dressing', 'cmp-pomegranate-dressing', 25, 'Drizzle over the skewers', 'رشّها فوق الأسياخ'), ('dressing', 'cmp-sumac-lemon-dressing', 40, 'On the salad', 'على السلطة')],
  tasks=[T('marinate', 'Coat the chicken in the pomegranate-onion paste (no juice yet), thread on skewers, freeze flat', 'غطّي الفراخ بمعجون الرمان والبصل (من غير عصير لسه) ورصّها على أسياخ وجمّدها مسطّحة', 'him', 'friday', 'hands', 15)],
  fire=[f(0, 'Electric grill on max 5 min; skewers on', 'الشواية الكهربا على أعلى درجة 5 دقايق؛ حط الأسياخ', 5, 'Heat the grill'),
        f(5, 'Grill 5 min per side, 10-12 min in total; 74 °C for both', 'اشوي 5 دقايق على كل وش، 10 لـ 12 دقيقة إجمالي؛ 74 درجة للاتنين', 11, 'Grill the skewers', 74)],
  her=('Chicken to 74 °C, same for both.', 'الفراخ لحد 74 درجة للاتنين.'),
  finish=[('Top with red onion, pomegranate seeds and parsley; drizzle the pomegranate dressing and add a pinch of chili flakes (3 g for the table).', 'فوقها بصل أحمر وحب رمان وبقدونس؛ ورشّ صوص دبس الرمان وشطة مجروشة (3 جم للسفرة).')], active=15)

S('chermoula-lamb-chops', prot=('Lamb chops (ريش), bone-in, 1.5 kg, in chermoula base (thawed)', 'ريش ضاني بالعضم 1.5 كجم في قاعدة شرمولة (متفلّجة)'),
  drop=['Chermoula', 'Salad'], add=[(SAL, 'romaine 150; tomato 250; cucumber 200')],
  refs=[('marinade', 'cmp-chermoula', 97, 'On the chops; herbs added at service', 'على الريش؛ الأعشاب وقت التقديم'), ('dressing', 'cmp-lemon-vinaigrette', 35, None, None)],
  tasks=[T('marinate', 'Coat the chops in the chermoula base, bag, freeze flat', 'غطّي الريش بقاعدة الشرمولة وكيّس وجمّد مسطّح', 'him', 'friday', 'hands', 10)],
  fire=[f(0, 'Heavy pan or grill on max 5 min; wipe the excess marinade', 'مقلاة تقيلة أو الشواية على أعلى درجة 5 دقايق؛ امسح التتبيلة الزيادة', 5, 'Heat the pan'),
        f(5, 'Sear the chops 3 min per side for his; hers 2 min more to 63 °C; rest 4 min', 'حمّر الريش 3 دقايق على كل وش لبتاعك؛ وبتاعت هي دقيقتين زيادة لحد 63 درجة؛ سيّب 4 دقايق', 10, 'Sear the chops', 63),
        f(10, 'Char the zucchini 3 min per side in the same pan', 'حمّر الكوسة 3 دقايق على كل وش في نفس المقلاة', 6, 'Char the zucchini')],
  her=('Her chops to 63 °C, then rest 3 min.', 'ريش هي لحد 63 درجة وبعدين ترتاح 3 دقايق.'), active=15)

S('ras-el-hanout-lamb', prot=('Lamb chops (ريش), bone-in, 1.5 kg, rubbed with ras el hanout (thawed)', 'ريش ضاني بالعضم 1.5 كجم متفركة براس الحانوت (متفلّجة)'),
  drop=['Sauce', 'Salad'], dropi=['Rub:ing-cumin', 'Rub:ing-ground-ginger', 'Rub:ing-allspice', 'Rub:ing-black-pepper', 'Rub:ing-cinnamon', 'Rub:ing-turmeric', 'Rub:ing-coriander-ground', 'Rub:ing-salt'],
  add=[(SAL, 'romaine 150; tomato 250; cucumber 200')],
  refs=[('rub', 'cmp-ras-el-hanout-rub', 31, 'With 30 g olive oil, on the chops', 'مع 30 جم زيت زيتون على الريش'), ('sauce', 'cmp-garlic-yogurt', 200, 'Lemon-garlic yogurt', 'زبادي بالثوم والليمون'), ('dressing', 'cmp-lemon-vinaigrette', 35, None, None)],
  tasks=[T('rub', 'Rub the chops with ras el hanout and oil, bag, freeze flat', 'افرك الريش براس الحانوت والزيت وكيّس وجمّد مسطّح', 'him', 'friday', 'hands', 10)],
  fire=[f(0, 'Oven or air fryer 220 °C: green beans 10-12 min', 'فرن أو قلاية هوائية 220 درجة: الفاصوليا من 10 لـ 12 دقيقة', 12, 'Roast the beans'),
        f(2, 'Heavy pan on high 4 min; sear the chops 3 min per side for his', 'مقلاة تقيلة على نار عالية 4 دقايق؛ حمّر الريش 3 دقايق على كل وش لبتاعك', 10, 'Sear the chops'),
        f(12, 'Hers 2 min more to 63 °C; rest all 4 min', 'بتاعت هي دقيقتين زيادة لحد 63 درجة؛ سيّب الكل 4 دقايق', 4, 'Rest', 63)],
  her=('Her chops to 63 °C, then rest 3 min.', 'ريش هي لحد 63 درجة وبعدين ترتاح 3 دقايق.'), active=15)

S('crying-tiger-beef', prot=('Beef tenderloin steaks, 750 g, in soy-pepper marinade (thawed)', 'ستيك تندرلوين 750 جم في تتبيلة صويا وفلفل (متفلّج)'),
  drop=['Marinade', 'Nam jim jaew', 'Salad'], add=[(SAL, 'romaine 200; cucumber 300; tomato 200')],
  refs=[('marinade', 'cmp-crying-tiger-marinade', 69, None, None), ('dressing', 'cmp-nam-jim-jaew', 86, 'Him 55 g, her 30 g', 'هو 55 جم، هي 30 جم'), ('dressing', 'cmp-lime-chili-dressing', 30, None, None)],
  tasks=[T('marinate', 'Coat the steaks in the soy-pepper marinade, bag, freeze flat', 'غطّي الستيك بتتبيلة الصويا والفلفل وكيّس وجمّد مسطّح', 'him', 'friday', 'hands', 8)],
  fire=[f(0, 'Heavy pan or grill on max 5 min', 'مقلاة تقيلة أو الشواية على أعلى درجة 5 دقايق', 5, 'Heat the pan'),
        f(5, 'Sear the steaks 3 min per side for his; 5 min per side for hers (63 °C); rest 4 min', 'حمّر الستيك 3 دقايق على كل وش لبتاعك؛ و5 دقايق على كل وش لبتاعت هي (63 درجة)؛ سيّب 4 دقايق', 10, 'Sear the steaks', 63)],
  her=('Her steak to 63 °C, then rest 3 min.', 'ستيك هي لحد 63 درجة وبعدين يرتاح 3 دقايق.'),
  finish=[('Slice thin and serve with the nam jim jaew and the cucumber-tomato salad.', 'قطّع رفيع وقدّم مع صوص النام جيم جاو وسلطة الخيار والطماطم.')], active=15)

S('gai-yang', prot=('Chicken thighs, boneless skinless, 750 g, in gai yang marinade (thawed)', 'فخاد فراخ بدون عضم وجلد 750 جم في تتبيلة جاي يانج (متفلّجة)'),
  drop=['Marinade', 'Nam jim jaew', 'Salad'], add=[(SAL, 'cucumber 300; tomato 250; romaine 150')],
  refs=[('marinade', 'cmp-gai-yang-marinade', 134, None, None), ('dressing', 'cmp-nam-jim-jaew', 86, None, None), ('dressing', 'cmp-lime-chili-dressing', 30, None, None)],
  tasks=[T('marinate', 'Coat the thighs in the gai yang marinade, bag, freeze flat', 'غطّي الفخاد بتتبيلة جاي يانج وكيّس وجمّد مسطّح', 'him', 'friday', 'hands', 10)],
  fire=[f(0, 'Electric grill on max 5 min; thighs flat', 'الشواية الكهربا على أعلى درجة 5 دقايق؛ الفخاد مفرودة', 5, 'Heat the grill'),
        f(5, 'Grill 6 min per side, 12-14 min in total, until sticky and charred; 74 °C for both', 'اشوي 6 دقايق على كل وش، 12 لـ 14 دقيقة إجمالي لحد ما تلزّق وتتحمّر؛ 74 درجة للاتنين', 13, 'Grill the thighs', 74)],
  her=('Thigh to 74 °C, same for both; rest 3 min.', 'الفخدة لحد 74 درجة للاتنين؛ سيّب 3 دقايق.'),
  finish=[('Slice and serve with the nam jim jaew, cucumber and tomato.', 'قطّع وقدّم مع النام جيم جاو والخيار والطماطم.')], active=15)

S('churrasco-na-brasa', prot=('Beef tenderloin steaks, 750 g, crusted with coarse salt and pepper', 'ستيك تندرلوين 750 جم متغطّي بملح خشن وفلفل'),
  early=['cmp-chimichurri'], drop=['Chimichurri', 'Salad'], add=[(SAL, 'romaine 150; tomato 250; cucumber 200'), ('Extra heat', 'red-pepper-flakes 4 red-pepper style: extra flakes into the chimichurri')],
  refs=[('sauce', 'cmp-chimichurri', 45, 'Red-pepper style: add the extra flakes', 'على الطريقة الحمرا: ضيف الشطة الزيادة'), ('dressing', 'cmp-lime-chili-dressing', 30, None, None)],
  tasks=[T('portion', 'Portion the tenderloin into steaks and bag; freeze flat', 'قسّم التندرلوين ستيك وكيّسه وجمّده مسطّح', 'him', 'friday', 'hands', 10)],
  fire=[f(0, 'Steaks out 20 min ahead, crusted with coarse salt and pepper; pan smoking hot', 'طلّع الستيك قبلها بـ 20 دقيقة وغطّيه بملح خشن وفلفل؛ مقلاة تدخّن', 4, 'Heat the pan'),
        f(4, 'Sear 3-4 min per side for his, 5 min per side for hers (63 °C); rest 4 min', 'حمّر من 3 لـ 4 دقايق على كل وش لبتاعك و5 دقايق لبتاعت هي (63 درجة)؛ سيّب 4 دقايق', 9, 'Sear the steaks', 63),
        f(10, 'Char the zucchini 3 min per side; slice the steaks', 'حمّر الكوسة 3 دقايق على كل وش؛ وقطّع الستيك', 6, 'Char the zucchini')],
  her=('Her steak to 63 °C, then rest 3 min.', 'ستيك هي لحد 63 درجة وبعدين يرتاح 3 دقايق.'), active=15)


# ============================================================ apply
def _sum_nut(lines, nutrition):
    return nutrition(lines)[0]


def _with_amount(en, ar, qty):
    """A component finish step names its dressing amount in grams (the component is used at different sizes by different dishes)."""
    if not qty:
        return en, ar
    q = '%g' % qty
    en = en.replace('Grate a small clove of garlic per 20 g of dressing (about 1 g per 10 g) into the dressing amount in your pull list', 'Grate %g g garlic (a small clove per 20 g of dressing) into the %s g of dressing' % (round(qty / 10, 1), q))
    en = en.replace('the dressing amount in your pull list', 'the %s g of dressing' % q)
    ar = ar.replace('اشرش فص ثوم صغير لكل 20 جم صوص (حوالي 1 جم لكل 10 جم) في كمية الصوص اللي في قايمة السحب', 'اشرش %g جم ثوم (فص صغير لكل 20 جم صوص) في %s جم من الصوص' % (round(qty / 10, 1), q))
    ar = ar.replace('بكمية الصوص اللي في قايمة السحب', 'بـ %s جم من الصوص' % q)
    return en, ar


def apply(dishes, comps, nutrition, make_step):
    """Mutates the matching dishes into assemblies. nutrition(lines) -> (totals, seen) as in build_seed."""
    byid = {d['id']: d for d in dishes}
    done = 0
    if 'dish-chicken-burrito-bowl' not in byid:
        d = copy.deepcopy(byid['dish-scout-tavuk-sis'])
        d.update(id='dish-chicken-burrito-bowl', name='Chicken burrito bowl', nameAr='بول بريتو فراخ', mealType='dinner', proteinType='chicken', tradition='Mexican', heat=2,
                 source='manual', sourceUrl=None, equipment='Pan',
                 summary='The Friday burrito chicken filling (scaled to 750 g of chicken) over crisp romaine with pico, avocado and cheddar; a measured 150 g of cooked basmati or beans is his optional carb night.',
                 splitNote='Him: two-thirds of the filling and a double salad. Her: one-third; her carb side is hers to add.',
                 carbSide='Optional carb night (him): 150 g cooked basmati, or 150 g cooked black beans, in the bowl.', freezer={'freezable': False, 'acidAtThaw': False, 'labelNote': 'Filling is the Friday batch (fridge 3 days, freezer 90).'},
                 safety={'note': 'Chicken filling to 74 °C (cooked on Friday, reheated steaming hot for both). Pasteurized cheese only.', 'herTargetTempC': 74},
                 tags=['scout', 'chicken', 'burrito', 'mexican'], ingredients=[], steps=[], components=[],
                 prepTasks=[{'id': 'setout', 'title': 'Chop the salad veg, take out the filling and set out the pan', 'titleAr': 'قطّع خضار السلطة وطلّع الحشوة وجهّز المقلاة', 'who': 'her', 'when': 'cook_day', 'kind': 'hands', 'minutes': 10},
                            {'id': 'cook', 'title': 'Fire dinner: Chicken burrito bowl', 'titleAr': 'اطبخ العشا: بول بريتو فراخ', 'who': 'him', 'when': 'cook_day', 'kind': 'burner', 'minutes': 15, 'dependsOn': ['setout']}])
        d.pop('service', None)
        dishes.append(d)
        byid[d['id']] = d
    for did, sp in SPEC.items():
        d = byid.get(did)
        if d is None:
            raise SystemExit('mise_dishes: unknown dish ' + did)
        # ---- own ingredients
        if sp['own'] is not None:
            own = []
            for grp, spec in sp['own']:
                for l in LL(spec):
                    l['group'] = grp
                    own.append(l)
        else:
            own = []
            for l in d['ingredients']:
                g = l.get('group')
                if g in sp['drop'] or (g + ':' + l.get('ingredientId', '')) in sp['dropi']:
                    continue
                own.append(l)
        for grp, spec in sp['add']:
            for l in LL(spec):
                l['group'] = grp
                own.append(l)
        for l in own:
            if (did, l['name']) in LINE_RENAME:
                l['name'] = LINE_RENAME[(did, l['name'])]
            if l.get('note', '').startswith('scaled from'):
                l.pop('note')
        for l in own:
            if l.get('group') in sp.get('half', ()) and l.get('qty') is not None:
                l['qty'] = round(l['qty'] / 2, 1) if l['qty'] / 2 < 10 else round(l['qty'] / 2)
        d['ingredients'] = own
        # ---- component refs
        refs = []
        for role, cid, qty, note, noteAr in sp['refs']:
            c = comps[cid]
            r = {'role': role, 'componentId': cid}
            if qty is not None:
                r['qty'] = qty
                r['unit'] = c['yieldUnit']
            if note:
                r['note'] = note
                r['noteAr'] = noteAr
            refs.append(r)
        d['components'] = refs
        # ---- tasks
        old = [t for t in d['prepTasks'] if t['id'] in sp['keep']]
        order = {'thaw': 0}
        tasks = [t for t in old if t['id'] == 'thaw'] + list(sp['tasks']) + [t for t in old if t['id'] in ('setout', 'cook')]
        active = sp['active']
        for t in tasks:
            if t['id'] == 'cook':
                t['minutes'] = active
                t['title'] = 'Fire dinner: ' + d['name']
        d['prepTasks'] = tasks
        # ---- service card
        pull = [{'text': sp['prot'][0], 'textAr': sp['prot'][1]}]
        for r in refs:
            c = comps[r['componentId']]
            amt = ' (%s %s)' % (round(r['qty']), r['unit']) if 'qty' in r else ''
            pull.append({'componentId': c['id'], 'text': c['name'] + amt, 'textAr': (c['nameAr'] or c['name']) + (' (%s %s)' % (round(r['qty']), 'جم' if r['unit'] == 'g' else 'مل') if 'qty' in r and r['unit'] in ('g', 'ml') else '')})
        # every own group a finish step uses (the cut salad, the paste) is in the pull list once, with a clear label
        for g in ('Salad (cut at service)',) + tuple(sp['pull_groups']):
            ls = [l for l in d['ingredients'] if l.get('group') == g and l.get('qty') is not None]
            if ls:
                pull.append(_pull_group(GROUP_EN[g], GROUP_AR[g], ls))
        # the cooked vegetables and sides the steps use ("peppers alongside", "zucchini in with the thighs") are pulled too
        seen_g = {'Salad (cut at service)'} | set(sp['pull_groups'])
        for l in d['ingredients']:
            g = l.get('group')
            if not g or g in seen_g or PULL_SKIP.match(g):
                continue
            seen_g.add(g)
            force = g.startswith('Citrus') or g == 'At the table'   # small acid lines the cook still takes out of the fridge
            ls = [x for x in d['ingredients'] if x.get('group') == g and x.get('qty') is not None and x.get('unit') in ('g', 'ml', 'pc') and (force or x['qty'] >= 50)]
            if ls and (force or any(x['qty'] >= 100 for x in ls)):
                assert g in PULL_GROUP, (did, g)
                pull.append(_pull_group(PULL_GROUP[g][0], PULL_GROUP[g][1], ls))
        for r in refs:
            c = comps[r['componentId']]
            prod = [l for l in c.get('finish') or [] if l.get('qty') is not None and not MC.is_acid_line(l)]
            if c['role'] == 'salad' and prod:
                pull.append(_pull_group('Veg and herbs for the ' + c['name'].split(' (')[0].lower(), 'الخضار والأعشاب لـ' + (c['nameAr'] or c['name']).split(' (')[0], prod))
        fire = []
        for at, en, ar, m, lab, t, mk in sp['fire']:
            s = {'atMin': at, 'text': en, 'textAr': ar}
            if mk:
                assert mk in {r['componentId'] for r in refs}, (did, mk)
                s['makes'] = mk
            if m:
                s['minutes'] = m
            if lab:
                s['timerLabel'] = lab
            if t:
                s['tempC'] = t
            fire.append(s)
        finish = []
        early = []
        for r in refs:
            c = comps[r['componentId']]
            for fs in c['prep']['finishSteps']:
                if fs['text'].startswith('At thaw'):
                    continue  # the at-thaw acid is a prep/thaw task, never a cooking step
                if r['componentId'] in sp['early']:
                    mm = re.search(r'(\d+)\s*min', fs['text'])
                    st = {'atMin': 0, 'text': fs['text'], 'textAr': fs['textAr'], 'minutes': int(mm.group(1)) if mm else 5, 'timerLabel': 'Rest' if 'rest' in fs['text'] else 'Drain'}
                    early.append(st)
                    continue
                en_t, ar_t = _with_amount(fs['text'], fs['textAr'], r.get('qty'))
                finish.append({'componentId': c['id'], 'text': en_t, 'textAr': ar_t})
        fire = early + fire
        for en, ar in sp['finish']:
            finish.append({'text': en, 'textAr': ar})
        sal = [l for l in d['ingredients'] if l.get('group') == 'Salad (cut at service)']
        if sal and not any(re.search(r'salad|سلطة', f['text'], re.I) for f in finish):
            has_dr = any(r['role'] == 'dressing' for r in refs)
            names = [l['name'].split(' (')[0].lower() for l in sal]
            dq = next((r.get('qty') for r in refs if r['role'] == 'dressing' and r.get('qty')), None)
            en = 'Cut the salad at the table (%s) and dress it with %s.' % (', '.join(names[:-1]) + ' and ' + names[-1] if len(names) > 1 else names[0],
                                                                         ('%g g of the dressing' % dq if dq else 'the dressing in your pull list') if has_dr else 'olive oil, lemon and salt')
            ar = 'قطّع السلطة على السفرة (%s) وتبّلها %s.' % ('، '.join(_ar_name(l) for l in sal), ('بـ %g جم من الصوص' % dq if dq else 'بالصوص اللي في قايمة السحب') if has_dr else 'بزيت الزيتون والليمون والملح')
            finish.append({'text': en, 'textAr': ar})
        d['service'] = {'activeMin': active, 'pull': pull, 'fire': fire, 'finish': finish, 'herNote': sp['her'][0], 'herNoteAr': sp['her'][1]}
        # ---- steps derive from the service card (kept for the cook-mode screen)
        steps = []
        for s in fire:
            st = {'text': s['text'], 'textAr': s['textAr']}
            for k in ('minutes', 'timerLabel', 'tempC', 'makes'):
                if k in s:
                    st[k] = s[k]
            steps.append(st)
        for s in finish:
            if s.get('componentId') in NOTE_ONLY_FINISH:
                continue
            steps.append({'text': s['text'], 'textAr': s['textAr']})
        # ---- doneness: whole cuts get his own pull temperature, everything else one target for both
        if any(k in (d.get('proteinType') or '').lower() for k in RED):
            sf = d.setdefault('safety', {})
            whole = did in WHOLE_CUT
            sf['wholeCut'] = whole
            if whole and WHOLE_CUT[did]:
                sf['hisMinC'], sf['hisMaxC'] = WHOLE_CUT[did]
        d['steps'] = steps
        if did in TOTAL_MIN:
            d['totalMin'] = TOTAL_MIN[did]
        if did in CARB_OVERRIDE:
            d['carbSide'] = CARB_OVERRIDE[did]
        if active:
            d['activeMin'] = active
            d['difficulty'] = 'easy' if active <= 20 else ('medium' if active <= 40 else 'hard')
        d['tags'] = list(dict.fromkeys(d['tags'] + ['assembly'] + sp['tags']))
        if 'sprint01' not in d['tags'] and d['source'] == 'sprint01':
            d['tags'].append('sprint01')
        done += 1
    return done
