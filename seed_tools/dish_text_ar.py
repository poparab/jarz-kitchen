# -*- coding: utf-8 -*-
"""Arabic summary and split note of every ACTIVE dish (R5-U9): the dish page must not show English in the Arabic app.
build_seed.py puts them on the dish as `summaryAr` / `splitNoteAr`; validate_audit.rule_dish_text_ar requires them for
every active dish and rejects Latin words in them."""

TEXT = {
    'dish-a1': ('ليلة التجهيز. الشراء: محل السمك: 2 دنيس، 800 لـ 900 جم للواحدة، متنضفة ومتقشرة ومشرّطة. من غير تغطية بالردة، الردة نخالة قمح.',
                'هو: سمكة كاملة + تلت السمكة التانية. هي: ثلثين السمكة التانية.'),
    'dish-a2': ('عشا ليلة الشيف. الشراء: الجزار: تندرلوين بقري 1.2 كجم زي ما بيتباع. خلّي الفرمة اللي بتطلع منه (حوالي 300 جم) لكباب أضنة أو فطار كفتة.',
                'هو: ثلثين الميداليات. هي: التلت.'),
    'dish-a3': ('عشا مشويات. الشراء: محل الفراخ: صدور فراخ 750 جم (اطلب منهم يقطّعوها مكعبات).',
                'هو: ثلثين الأسياخ وسلطة دبل. هي: التلت.'),
    'dish-a4': ('عشا في المقلاة. الشراء: محل السمك: جمبري كبير مقشّر ومنزوع الخيط 800 جم (المجمد مناسب).',
                'هو: ثلثين. هي: التلت.'),
    'dish-a5': ('عشا في القلاية الهوائية. الشراء: محل الفراخ: وراك فراخ بالعضم من غير جلد 1.4 كجم.',
                'هو: ثلثين الوراك. هي: التلت.'),
    'dish-a6': ('عشا مشويات. الشراء: الجزار: كفتة ضاني 450 جم (نسبة الدهن 15 لـ 20%). الـ 300 جم لحمة مفرومة بقري مكتوبة في المكونات، وفرمة التندرلوين من عشا الستيك تنفع بدلها.',
                'هو: 4 أسياخ كباب. هي: 2.'),
    'dish-a7': ('عشا في القلاية الهوائية. الشراء: محل الفراخ: أوراك فراخ من غير جلد 1.4 كجم.',
                'هو: وركين. هي: ورك.'),
    'dish-b2': ('عشا ليلة الشيف. الشراء: الجزار: ريش ضاني 1.5 كجم بالعضم، ودهن الغطا متشال. العضم والدهن حوالي نص الوزن، فبتديك حوالي 750 جم لحمة.',
                'هو: حوالي 1 كجم ريش (بالعضم). هي: حوالي 500 جم.'),
    'dish-b1': ('ليلة التجهيز. الشراء: محل السمك: جمبري بقشره 500 جم، حلقات كاليماري 300 جم، فيليه سمك أبيض 300 جم (قاروص أو بلطي)، ومعاهم عضم سمك أو راس (غالبًا ببلاش).',
                'هو: ثلثين الحلة. هي: التلت.'),
    'dish-b3': ('عشا مشويات. الشراء: محل الفراخ: وراك فراخ بدون عضم أو صدور 750 جم مقطّعة مكعبات.',
                'هو: ثلثين الأسياخ. هي: التلت.'),
    'dish-b4': ('عشا في القلاية الهوائية. الشراء: محل السمك: فيليه قاروص بجلده 750 جم (اطلب فيليه قاروص). بديل أرخص: فيليه بلطي.',
                'هو: ثلثين. هي: التلت.'),
    'dish-b5': ('عشا في المقلاة. الشراء: الجزار: تندرلوين بقري 850 جم زي ما بيتباع (حوالي 750 جم صافي). الفرمة تتحول لكفتة الفطار.',
                'هو: ثلثين. هي: التلت.'),
    'dish-b6': ('عشا في القلاية الهوائية. الشراء: محل الفراخ: وراك فراخ بالعضم من غير جلد 1.4 كجم، مشرّطة بعمق.',
                'هو: ثلثين الوراك. هي: التلت.'),
    'dish-b7': ('عشا مشويات. الشراء: محل الفراخ: وراك فراخ من غير عضم ولا جلد 750 جم.',
                'هو: ثلثين الأسياخ. هي: التلت.'),
    'dish-x1': ('عشا من الفريزر. الشراء: الجزار: كتف لحمة بقري 1.5 كجم، يعني عشاءين للسفرة. اطلب منهم يشيلوا الدهن الخارجي السميك.',
                'لكل عشا: هو حوالي 315 جم لحمة مطبوخة، هي حوالي 160 جم. هو حوالي 900 لـ 950 سعرة و85 جم بروتين بعد شيل الدهن.'),
    'dish-br1': ('حوالي 575 سعرة و55 جم بروتين له. جهّزه من الليلة اللي قبلها مع كيس تلج.',
                 'هو: الحصة كاملة. هي: نص علبته.'),
    'dish-br2': ('حوالي 600 سعرة و50 جم بروتين له. الفولات والألياف من الفاكهة والشيا.',
                 'هو: الحصة كاملة. هي: 200 جم زبادي، 10 جم عين جمل، فاكهة، بيضة.'),
    'dish-br3': ('حوالي 480 سعرة و55 جم بروتين له. أخف فطار.',
                 'هو: الحصة كاملة. هي: 90 جم فراخ، 40 جم لبنة، أصابع خضار.'),
    'dish-br4': ('دفعة 12 قطعة يوم الجمعة (10 بيضات، 60 جم جبنة فيتا، 100 جم سبانخ، 100 جم فلفل، 50 جم بصل، بقدونس، فلفل أسود) على 180 درجة 20 دقيقة. بتعيش 4 أيام في التلاجة وشهرين في الفريزر. تتاكل باردة أو 40 ثانية في الميكروويف. كميات البيض والفيتا والخضار للدفعة كلها (12 قطعة): هو 5 قطع، هي 3، و4 احتياطي؛ الزبادي والفاكهة له وليها لليوم.',
                 'هو: 5 قطع و150 جم زبادي. هي: 3 قطع و100 جم زبادي. 4 قطع احتياطي.'),
    'dish-br5': ('حوالي 45 جم بروتين. البيض لها مستوي تمامًا وإحنا بنحاول نحمل.',
                 'هو: الحصة كاملة. هي: بيضتين مستويين تمامًا.'),
    'dish-br6': ('بيتحسب يوم نشويات من أيامه المحسوبة. ممتاز لألياف وفولات هي.',
                 'هو: الحصة كاملة. هي: 100 جم فول، بيضة أو بيضتين، سلطة.'),
    'dish-br7': ('حوالي 50 جم بروتين. بيستخدم فرمة الجزار.',
                 'هو: الحصة كاملة. هي: 75 جم كفتة وبيضة مستوية تمامًا.'),
    'dish-br8': ('حوالي 60 جم بروتين.',
                 'هو: الحصة كاملة. هي: بيضتين، 30 جم لبنة، خضار.'),
    'dish-sn1': ('حوالي 150 سعرة و17 جم بروتين (حصته 170 جم).',
                 'هو حصة واحدة (زي الوصف)، هي نصها. الكميات للسفرة كلها.'),
    'dish-sn2': ('حوالي 150 سعرة و13 جم بروتين.',
                 'هو حصة واحدة (زي الوصف)، هي نصها. الكميات للسفرة كلها.'),
    'dish-sn3': ('حوالي 130 سعرة و24 جم بروتين.',
                 'هو حصة واحدة (زي الوصف)، هي نصها. الكميات للسفرة كلها.'),
    'dish-sn4': ('حوالي 150 سعرة و7 جم بروتين في كيس 40 جم (وزن بعد التحميص).',
                 'هو حصة واحدة (زي الوصف)، هي نصها. الكميات للسفرة كلها.'),
    'dish-sn5': ('حوالي 150 سعرة و5 جم بروتين.',
                 'هو حصة واحدة (زي الوصف)، هي نصها. الكميات للسفرة كلها.'),
    'dish-sn6': ('حوالي 180 سعرة و6 جم بروتين.',
                 'هو حصة واحدة (زي الوصف)، هي نصها. الكميات للسفرة كلها.'),
    'dish-sn7': ('سناك خفيف في دقيقتين: لبنة مصفّاة، أصابع خيار، زعتر وخيط زيت. اللبنة من دفعة السبت.',
                 'هو 80 جم لبنة، هي 40 جم. الكميات للسفرة كلها.'),
}


CARB = {
    'Carb night option (him): 120 g cooked basmati in the bowl, Alexandrian style.': 'خيار ليلة النشويات (هو): 120 جم رز بسمتي مطبوخ في الطبق على الطريقة الإسكندراني.',
    'Carb night option (him): 150 g chickpeas warmed with cumin and lemon.': 'خيار ليلة النشويات (هو): 150 جم حمص مسخّن بالكمون والليمون.',
    "Carb night option (him): 150 g cooked basmati or 200 g sweet potato wedges. Her: a warm white tortilla or saj (check there's no bran).": 'خيار ليلة النشويات (هو): 150 جم رز بسمتي مطبوخ أو 200 جم بطاطا حلوة أصابع. هي: تورتيلا بيضا سخنة أو خبز صاج (اتأكدي إن مفيهوش نخالة).',
    'Carb night option (him): 150 g cooked basmati with a spoon of the saffron water.': 'خيار ليلة النشويات (هو): 150 جم رز بسمتي مطبوخ مع معلقة من مية الزعفران.',
    'Carb night option (him): 150 g cooked basmati with cumin seeds.': 'خيار ليلة النشويات (هو): 150 جم رز بسمتي مطبوخ مع حب الكمون.',
    'Carb night option (him): 150 g cooked basmati with toasted cumin.': 'خيار ليلة النشويات (هو): 150 جم رز بسمتي مطبوخ مع كمون محمّص.',
    'Carb night option (him): 150 g cooked basmati.': 'خيار ليلة النشويات (هو): 150 جم رز بسمتي مطبوخ.',
    'Carb night option (him): 150 g cooked legumes with the plate; the hummus on the side can come out of that 150 g.': 'خيار ليلة النشويات (هو): 150 جم بقوليات مطبوخة مع الطبق؛ والحمص بالطحينة على الجنب يتحسب من الـ 150 جم دي.',
    'Carb night option (him): 150 g white beans warmed in the garlic butter.': 'خيار ليلة النشويات (هو): 150 جم فاصوليا بيضا مسخّنة في زبدة الثوم.',
    'Carb night option (him): 200 g baby potatoes boiled Friday, smashed and air-fried 15 min.': 'خيار ليلة النشويات (هو): 200 جم بطاطس صغيرة مسلوقة يوم الجمعة، تتفعص وتتحمّر في القلاية الهوائية 15 دقيقة.',
    'Carb night option (him): 200 g potato wedges, air fryer 20 min.': 'خيار ليلة النشويات (هو): 200 جم بطاطس أصابع، قلاية هوائية 20 دقيقة.',
    'Carb night option (him): 200 g sweet potato wedges, air fryer 18 min.': 'خيار ليلة النشويات (هو): 200 جم بطاطا حلوة أصابع، قلاية هوائية 18 دقيقة.',
    'Ful counts as one of his measured carb days.': 'الفول بيتحسب يوم نشويات من أيامه المحسوبة.',
    'No carb for him tonight. Her: warm saj or baladi bread if she wants.': 'مفيش نشويات له الليلة. هي: خبز صاج أو عيش بلدي سخن لو عايزة.',
}

SAFETY = {
    'Chicken to 74 °C at the bone (80 °C is more tender).': 'الفراخ لحد 74 درجة عند العضم (80 درجة أطرى).',
    'Chicken to 74 °C at the bone.': 'الفراخ لحد 74 درجة عند العضم.',
    'Chicken to 74 °C at the bone. Pasteurized parmesan in the aji verde.': 'الفراخ لحد 74 درجة عند العضم. بارميزان مبستر في صوص الأجي فيردي.',
    'Chicken to 74 °C.': 'الفراخ لحد 74 درجة.',
    'Cooked cold chicken within 3 days; pasteurized dairy only.': 'الفراخ المطبوخة الباردة خلال 3 أيام؛ ألبان مبسترة بس.',
    'Eggs fully set for her; cooked cold chicken within 3 days; pasteurized dairy only.': 'البيض مستوي تمامًا ليها؛ الفراخ المطبوخة الباردة خلال 3 أيام؛ ألبان مبسترة بس.',
    'Eggs fully set for her; mince to 71 c.': 'البيض مستوي تمامًا ليها؛ المفروم لحد 71 درجة.',
    'Eggs fully set for her; pasteurized dairy only.': 'البيض مستوي تمامًا ليها؛ ألبان مبسترة بس.',
    'Fish to 63 °C and flaking, shrimp opaque; calamari 90 sec only. Fish is low-mercury (sea bass/tilapia).': 'السمك لحد 63 درجة ويتفتت، والجمبري معتم؛ الكاليماري 90 ثانية بس. السمك قليل الزئبق (قاروص أو بلطي).',
    'Fish to 63 °C and flaking.': 'السمك لحد 63 درجة ويتفتت.',
    'Fish to 63 °C at the thickest point, opaque and flaking, for both plates.': 'السمك لحد 63 درجة عند أسمك نقطة، معتم ويتفتت، للطبقين.',
    'Fork-tender far past 71 °C; reheated portions must be steaming hot all through. Pasteurized labneh in the smoky yogurt.': 'طري بالشوكة وبعد 71 درجة بكتير؛ الحصص المتسخّنة لازم تكون سخنة بخار من جوه. لبنة مبسترة في الزبادي المدخّن.',
    "His chops 56–58 °C (pink). Hers go to 63 °C plus a 3 min rest.": 'ريشه 56 لـ 58 درجة (وردي). ريشها لحد 63 درجة وراحة 3 دقايق.',
    'His medallions 54–56 °C. Hers go to 63 °C plus a 3 min rest.': 'ميدالياته 54 لـ 56 درجة. ميدالياتها لحد 63 درجة وراحة 3 دقايق.',
    'Mince to 71 °C.': 'المفروم لحد 71 درجة.',
    'Shrimp fully opaque, no grey center.': 'الجمبري معتم تمامًا من غير قلب رمادي.',
    'Thin strips cooked through, no pink left on her plate.': 'الشرائح الرفيعة مستوية تمامًا، من غير أي لون وردي في طبقها.',
}


NOTES = {
    '(1 head)': '(راس واحدة)', '+ zest of 1 lime': '+ قشر ليمونة خضرا',
    '1 piece of fruit': 'حبة فاكهة', '1 small': 'واحدة صغيرة',
    '2 fish, 800–900 g each, cleaned, scaled and scored; no bran (ردة) coating': 'سمكتين، 800 لـ 900 جم للواحدة، متنضفة ومتقشرة ومشرّطة؛ من غير تغطية بالردة',
    '5–6 cm chunks': 'مكعبات 5 لـ 6 سم', 'about 750 g clean from 850 g as sold': 'حوالي 750 جم صافي من 850 جم زي ما بيتباع',
    'big veg plate': 'طبق خضار كبير', 'bold amount; medium 4 g': 'كمية جريئة؛ المتوسط 4 جم',
    'budget swap: tilapia fillet (فيليه بلطي)': 'بديل أرخص: فيليه بلطي', 'cautious try': 'تجربة بحذر',
    'chopped': 'مفروم', 'chunks, for the grill': 'مكعبات، للشوي', 'cut for skewers': 'مقطّع للأسياخ',
    'cut into 3 cm pieces': 'مقطّع قطع 3 سم', 'cut into sticks': 'مقطّع أصابع',
    'fat cap trimmed; about half the weight is bone and fat': 'دهن الغطا متشال؛ حوالي نص الوزن عضم ودهن',
    'finely chopped': 'مفروم ناعم', 'from the Friday batch': 'من دفعة الجمعة', 'from the freezer batch': 'من دفعة الفريزر',
    'from the freezer: Adana extra or tenderloin trimmings': 'من الفريزر: زيادة الأضنة أو فرمة التندرلوين',
    'halved': 'متقسّم نصين', 'halved lengthwise': 'متقسّم نصين بالطول', 'halved; grilled': 'متقسّم نصين؛ مشوي',
    'herb plate': 'طبق أعشاب', 'lamb mince, 15–20% fat': 'كفتة ضاني، نسبة الدهن 15 لـ 20%', 'melted': 'مذاب',
    'olive oil 10 g, turmeric 1 g, cumin 1 g': 'زيت زيتون 10 جم، كركم 1 جم، كمون 1 جم', 'on the labneh': 'فوق اللبنة',
    'on the side': 'على الجنب', 'pre-bagged': 'متعبّي جاهز', 'slashed': 'مشرّط', 'slashed deeply': 'مشرّط بعمق',
    'sliced': 'متقطّع شرايح', 'squeezed dry': 'متعصور ومنشّف', 'strips': 'شرايح طويلة',
    'tenderloin trimmings from Saturday': 'فرمة التندرلوين من السبت', 'thick strips': 'شرايح سميكة',
    'to finish': 'للتشطيب', 'to serve': 'للتقديم', 'trimmed; olive oil 8 g': 'متنضّف؛ زيت زيتون 8 جم', 'wedges': 'حتت',
}


from library_bag_ar import SPLIT as LIB_SPLIT


def apply(dishes):
    for d in dishes:
        t = TEXT.get(d['id'])
        if t and d.get('status') == 'active':
            d['summaryAr'], d['splitNoteAr'] = t
        else:
            d.pop('summaryAr', None)
            d.pop('splitNoteAr', None)
            # R8-U6: a library dish swapped into the plan gets a bag: its split note is Arabic too
            if d.get('splitNote') in LIB_SPLIT:
                d['splitNoteAr'] = LIB_SPLIT[d['splitNote']]
        d.pop('carbSideAr', None)
        for l in d.get('ingredients') or []:
            l.pop('noteAr', None)
            if d.get('status') == 'active' and l.get('note') in NOTES:
                l['noteAr'] = NOTES[l['note']]
        if d.get('status') == 'active':
            if d.get('carbSide') in CARB:
                d['carbSideAr'] = CARB[d['carbSide']]
            note = (d.get('safety') or {}).get('note')
            if note in SAFETY:
                d['safety']['noteAr'] = SAFETY[note]
