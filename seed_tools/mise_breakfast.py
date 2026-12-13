# -*- coding: utf-8 -*-
"""CONTRACT_mise.md section 6: ten egg-free `dish-bf-*` breakfast assemblies + the components they need.

components(new) is called from mise_components.apply(); apply(dishes, comps) from build_seed.main(); add_eggs() after nutrition.
"""
import math
from mise_components import LL
from catalog import BY_KEY

EGG_P = 6.3  # g protein per boiled egg (50 g, 12.6 g/100 g)
EGG_K = 77.5  # kcal per boiled egg (50 g, 155 kcal/100 g)
HIM_EGGS = 2  # his breakfast = 1 portion (the same plate as hers) + 2 boiled eggs + a double salad

# Breakfast quantities below are written for the old 3-portion table (her 1x + his 2x).
# apply() scales the food to 2 portions (her 1 + him 1); the salad keeps its 3-portion amount
# so his salad is double. The him-only yogurt bowl is written for 2 and scales to 1.
TABLE_NOW = 2
TABLE_WAS = 3


def components(new):
    new('cmp-boiled-eggs', 'Boiled eggs (weekly batch)', 'بيض مسلوق (دفعة الأسبوع)', 'base', 7, 'egg 12pc',
        [('Lower the eggs into boiling water and cook 10 min, fully set (no soft yolks). Ice bath 5 min.', 'نزّل البيض في مية بتغلي وسيبه 10 دقايق مستوي تماماً (من غير صفار سايح). حطه في مية متلجة 5 دقايق.'),
         ('Keep in the shell: fridge 7 days. Peeled: 5 days. Cook Friday, and again in the mid-week session if the batch runs out.', 'سيبه بقشره في التلاجة 7 أيام. مقشّر: 5 أيام. اسلقه الجمعة ومرة تانية في جلسة نص الأسبوع لو خلص.')],
        yld=12, yu='pc', prep=(2, 12, 'burner', 'either'), cont='tub',
        fsteps=[('Peel 2 eggs for him and add salt and a pinch of cumin.', 'قشّر بيضتين له وملّح ورش كمون.')],
        notes='Him only, optional: the extra protein on the side. Never on her plate (Reem dislikes eggs).')
    new('cmp-greens-kit', 'Washed greens and herbs kit', 'كيت الخضرة المغسولة والأعشاب', 'salad', 5, 'romaine 300; arugula 100; parsley 30; mint 15',
        [('Wash the greens and herbs in cold water, spin very dry.', 'اغسل الخضرة والأعشاب بميّة باردة ونشّفها في المنشّفة الدوّارة جداً.'),
         ('Box with a paper towel on top; fridge 5 days. Refresh the box in the mid-week session.', 'حطها في علبة ومنديل ورق فوقها؛ التلاجة 5 أيام. جدّد العلبة في جلسة نص الأسبوع.')],
        prep=(15, 0, 'hands', 'her'), cont='box', notes='Shared by breakfast and dinner salads.')
    new('cmp-cut-veg-kit', 'Cut sturdy veg kit', 'كيت الخضار المقطّعة', 'salad', 4, 'bell-pepper 300; carrot 200; radish 100; red-onion 100',
        [('Cut the peppers into strips, carrots into sticks, radishes into rounds, onion into thin half-moons.', 'قطّع الفلفل شرايح والجزر أصابع والفجل دوائر والبصل أنصاف دوائر رفيعة.'),
         ('Box dry; fridge 4 days. Tomatoes and cucumbers are cut fresh each morning, never in the kit.', 'خزّنها ناشفة في علبة؛ التلاجة 4 أيام. الطماطم والخيار بتتقطع طازة كل صبح مش في الكيت.')],
        prep=(15, 0, 'hands', 'her'), cont='box')
    new('cmp-baladi-dressing', 'Baladi lemon-cumin dressing', 'صوص بلدي ليمون وكمون', 'dressing', 7, 'lemon-juice 90; olive-oil 60; cumin 3; green-chili 12 finely chopped; salt 5',
        [('Whisk the lemon, oil, cumin, chopped chili and salt. Jar; keeps 7 days.', 'اخفق الليمون والزيت والكمون والشطة المفرومة والملح. برطمان؛ بيعيش 7 أيام.')], prep=(4, 0, 'hands', 'either'), cont='squeeze')
    new('cmp-taameya-mix', "Ta'meya mix (shaped raw and frozen)", 'عجينة طعمية (متشكّلة وني ومجمّدة)', 'base', 2,
        'fava-dry 400 soaked overnight; parsley 60; cilantro 60; dill 30; onion 100; garlic 20; cumin 6; coriander-ground 6; sesame-seeds 20; red-pepper-flakes 2; salt 8',
        [('Soak the dry fava beans overnight, drain well.', 'انقع الفول الناشف ليلة وصفّيه كويس.'),
         ('Grind coarse in a food processor with the herbs, onion, garlic and spices; no water, no baking soda needed for the air fryer.', 'اطحنه خشن في محضّر الطعام مع الأعشاب والبصل والثوم والتوابل؛ من غير مية.'),
         ('Shape 24 patties, freeze flat on a tray, then bag. Fridge 2 days raw, freezer 60 days. Cook straight from frozen.', 'شكّل 24 قرص وجمّدهم مسطّحين على صينية وبعدين كيّسهم. التلاجة يومين وني، الفريزر 60 يوم. اطبخهم على طول من الفريزر.')],
        frz=60, yld=900, prep=(25, 480, 'hands', 'her'), soak=True, cont='bag', notes='Raw patties go into the air fryer frozen: 190 C, 10 min.')
    new('cmp-burrito-beef-filling', 'Burrito beef filling', 'حشوة بريتو لحمة', 'base', 4,
        'beef-mince 500; onion 100; garlic 8; cumin 4; smoked-paprika 4; tomato-paste 20; bell-pepper 100; olive-oil 10; salt 5',
        [('Soften the onion and pepper in the oil 5 min, add garlic and spices 1 min.', 'سوّي البصل والفلفل في الزيت 5 دقايق وضيف الثوم والتوابل دقيقة.'),
         ('Brown the mince 8 min with the tomato paste and salt until dry and crumbly (71 °C). Cool fully before rolling. Fridge 4 days, freezer 90.', 'حمّر اللحمة المفرومة 8 دقايق مع معجون الطماطم والملح لحد ما تنشف وتتفتت (71 درجة). بردها خالص قبل اللف. التلاجة 4 أيام، الفريزر 90.')],
        frz=90, yld=700, heat=1, prep=(20, 0, 'burner', 'him'), cont='tub')
    new('cmp-burrito-chicken-filling', 'Burrito chicken filling', 'حشوة بريتو فراخ', 'base', 3,
        'chicken-thigh-boneless 500; onion 80; garlic 8; cumin 4; smoked-paprika 4; lime-juice 20; bell-pepper 100; olive-oil 10; salt 5',
        [('Dice the thighs; soften onion and pepper 5 min, add garlic and spices 1 min.', 'قطّع الفخاد مكعبات؛ سوّي البصل والفلفل 5 دقايق وضيف الثوم والتوابل دقيقة.'),
         ('Cook the chicken 10 min to 74 °C, add lime and salt, chop small. Cool fully before rolling. Fridge 3 days (cooked chicken), freezer 90.', 'اطبخ الفراخ 10 دقايق لحد 74 درجة وضيف الليمون والملح وفرمها صغير. بردها خالص قبل اللف. التلاجة 3 أيام (فراخ مطبوخة)، الفريزر 90.')],
        frz=90, yld=560, heat=1, prep=(20, 0, 'burner', 'him'), cont='tub')
    new('cmp-hawawshi-filling', 'Hawawshi spiced beef (raw)', 'حشوة حواوشي (لحمة نية متبّلة)', 'base', 1,
        'beef-mince 500; onion 150; parsley 30; bell-pepper 80; green-chili 10; garlic 8; cumin 3; coriander-ground 2; black-pepper 2; salt 6',
        [('Grate the onion and squeeze dry; chop the parsley, pepper and chili small.', 'اشرش البصل واعصره؛ وقطّع البقدونس والفلفل والشطة صغير.'),
         ('Knead everything with the mince and salt. Raw mince: use the same day or freeze assembled in the bread.', 'اعجن كل حاجة مع اللحمة المفرومة والملح. لحمة نية: استخدمها نفس اليوم أو جمّدها محشية في العيش.')],
        frz=60, yld=790, heat=1, prep=(15, 0, 'hands', 'him'), cont='tub')
    new('cmp-shakshuka-base', 'Shakshuka tomato base (no egg)', 'قاعدة شكشوكة طماطم (من غير بيض)', 'sauce', 4,
        'canned-tomatoes 800; onion 150; bell-pepper 150; garlic 10; tomato-paste 30; cumin 4; sweet-paprika 5; red-pepper-flakes 2; olive-oil 20; salt 5',
        [('Soften the onion and pepper in the oil 8 min, add garlic, paste and spices 1 min.', 'سوّي البصل والفلفل في الزيت 8 دقايق وضيف الثوم والمعجون والتوابل دقيقة.'),
         ('Add the tomatoes and simmer 20 min until thick. Mid-week session. Fridge 4 days, freezer 90.', 'ضيف الطماطم وسيّحها 20 دقيقة لحد ما تتخن. في جلسة نص الأسبوع. التلاجة 4 أيام، الفريزر 90.')],
        frz=90, yld=1000, heat=2, prep=(12, 25, 'burner', 'him'), cont='tub')
    new('cmp-shawarma-chicken', 'Shawarma chicken (sliced)', 'شاورما فراخ مقطّعة', 'protein', 3,
        'chicken-thigh-boneless 750; shawarma-spice 12; garlic 10; lemon-juice 30; greek-yogurt 60; olive-oil 15; salt 6',
        [('Marinate the thighs with the spice, garlic, lemon, yogurt, oil and salt 2 h or overnight.', 'تتّبل الفخاد بالبهارات والثوم والليمون والزبادي والزيت والملح ساعتين أو ليلة.'),
         ('Air fryer 200 °C, 14-16 min to 74 °C, rest, slice thin. Fridge 3 days, freezer 60.', 'قلاية هوائية 200 درجة من 14 لـ 16 دقيقة لحد 74 درجة، سيّبها ترتاح وقطّعها رفيع. التلاجة 3 أيام، الفريزر 60.')],
        frz=60, yld=640, heat=1, prep=(12, 20, 'oven', 'him'), cont='tub', notes='Cooked during Friday prep (same marinade idea as the dinner shawarma/shish dishes).')


SPEC = {}


def B(n, ar, name, **kw):
    SPEC['dish-bf-' + n] = dict(name=name, ar=ar, **kw)


SAL_REFS = [('salad', 'cmp-greens-kit', 150, 'Cut-fresh salad', 'سلطة طازة'), ('salad', 'cmp-cut-veg-kit', 100, None, None), ('dressing', 'cmp-baladi-dressing', 30, None, None)]
SAL_OWN = ('Salad (cut each morning, 2 min)', 'tomato 250; cucumber 200')
NB_SALAD = ('Cut the tomato and cucumber for the salad (2 min)', 'قطّع الطماطم والخيار للسلطة (دقيقتين)')

B('beef-burrito', 'بريتو لحمة وجبنة', 'Beef and cheese burrito', prot='beef', trad='Mexican', heat=1, carb=True, tags=['carb_day', 'beef', 'burrito'],
  mode='set_and_forget', app='electric_grill', wait=4, active=3, equip='Microwave + electric grill',
  own=[('Burrito', 'tortilla 210; mozzarella 90')], refs=[('base', 'cmp-burrito-beef-filling', 350, 'Rolled Friday, frozen', 'بتتلف الجمعة وتتجمّد'), ('sauce', 'cmp-shatta', 10, 'Extra heat', 'شطة زيادة')] + SAL_REFS,
  extra=[SAL_OWN], freezer=(True, 'Burritos · 2 · beef · date', 60),
  nb=[('Move 2 burritos from the freezer to the fridge', 'نقل 2 بريتو من الفريزر للتلاجة')],
  fire=[(0, 'Microwave the burritos 1 min (unwrapped from foil)', 'سخّن البريتو في الميكروويف دقيقة (من غير الفويل)', 1, None, None), (1, 'Electric grill 3 min, turning once, until crisp and steaming', 'الشواية الكهربا 3 دقايق مع القلب مرة لحد ما تقرمش وتبقى سخنة', 3, 'Crisp the burritos', 71)],
  her='Her burrito steaming hot all through (the mince filling is safe at 71 °C).', herAr='بريتو هي سخن جداً في النص (حشوة اللحمة المفرومة آمنة عند 71 درجة).',
  fri=[('roll', 'Roll the burritos (cooled filling, cheese, tortilla), wrap in parchment, freeze flat', 'لفّ البريتو (حشوة باردة وجبنة وتورتيلا) ولفّه في ورق زبدة وجمّده مسطّح', 'her', 'friday', 'hands', 15)],
  summary='Friday-rolled, frozen burrito. Microwave 1 min then 3 min on the grill. Carb day.')
B('chicken-burrito', 'بريتو فراخ وجبنة', 'Chicken and cheese burrito', prot='chicken', trad='Mexican', heat=1, carb=True, tags=['carb_day', 'chicken', 'burrito'],
  mode='set_and_forget', app='electric_grill', wait=4, active=3, equip='Microwave + electric grill',
  own=[('Burrito', 'tortilla 210; cheddar 90')], refs=[('base', 'cmp-burrito-chicken-filling', 300, 'Rolled Friday, frozen', 'بتتلف الجمعة وتتجمّد'), ('sauce', 'cmp-shatta', 10, 'Extra heat', 'شطة زيادة')] + SAL_REFS,
  extra=[SAL_OWN], freezer=(True, 'Burritos · 2 · chicken · date', 60),
  nb=[('Move 2 burritos from the freezer to the fridge', 'نقل 2 بريتو من الفريزر للتلاجة')],
  fire=[(0, 'Microwave the burritos 1 min (unwrapped from foil)', 'سخّن البريتو في الميكروويف دقيقة (من غير الفويل)', 1, None, None), (1, 'Electric grill 3 min, turning once, until crisp and steaming', 'الشواية الكهربا 3 دقايق مع القلب مرة لحد ما تقرمش وتبقى سخنة', 3, 'Crisp the burritos', 74)],
  her='Her burrito steaming hot all through (74 °C).', herAr='بريتو هي سخن جداً في النص (74 درجة).',
  fri=[('roll', 'Roll the burritos (cooled filling, cheese, tortilla), wrap in parchment, freeze flat', 'لفّ البريتو (حشوة باردة وجبنة وتورتيلا) ولفّه في ورق زبدة وجمّده مسطّح', 'her', 'friday', 'hands', 15)],
  summary='Friday-rolled, frozen burrito. Microwave 1 min then 3 min on the grill. Carb day.')
B('halloumi-sogo', 'طبق حلومي وسجق مشوي مع سلطة', 'Halloumi and sogo\' grill plate with salad', prot='mixed', trad='Egyptian', heat=1,
  mode='fresh', app='electric_grill', wait=6, active=3, equip='Electric grill',
  own=[('Grill', 'halloumi 200; beef-sausage 270; tomato 200')], refs=[('pickle', 'cmp-pickled-turnips', 60, None, None)] + SAL_REFS,
  extra=[SAL_OWN], freezer=(False, None, None), nb=[NB_SALAD],
  fire=[(0, 'Electric grill on max; lay the sogo\' and the halloumi slices and the tomato halves', 'الشواية الكهربا على أعلى درجة؛ حط السجق وشرايح الحلومي ونصف الطماطم', 1, None, None), (1, 'Grill 6 min, turning once; sogo\' to 74 °C, halloumi golden', 'اشوي 6 دقايق مع القلب مرة؛ السجق 74 درجة والحلومي دهبي', 6, 'Grill the plate', 74)],
  her='Pasteurized halloumi only; her sogo\' to 74 °C.', herAr='حلومي مبستر بس؛ وسجق هي 74 درجة.',
  fri=[], summary='Beef sogo\' (no pork) and pasteurized halloumi, 6 min on the grill, salad from the kit.')
B('shakshuka-cup', 'كوب شكشوكة بالجبنة البيضاء أو كفتة صغيرة (من غير بيض)', 'Shakshuka cup with white cheese or mini kofta (no egg)', prot='mixed', trad='Egyptian', heat=2,
  mode='set_and_forget', app='air_fryer', wait=9, active=3, equip='Air fryer, 2 small oven dishes (ramekins)',
  own=[('Cups', 'domiati 120; beef-mince 250; onion 30; parsley 10; cumin 2; salt 3')], refs=[('sauce', 'cmp-shakshuka-base', 600, 'Mid-week sauce session', 'جلسة الصوص نص الأسبوع')] + SAL_REFS[:1] + SAL_REFS[2:],
  extra=[('Salad (cut each morning, 2 min)', 'tomato 150; cucumber 150')], freezer=(True, 'Mini kofta · 16 · raw · date', 60),
  nb=[('Move 8 mini kofta from the freezer to a plate in the fridge', 'طلّع 8 كفتة صغيرة من الفريزر للتلاجة')],
  fire=[(0, 'Fill 2 ramekins with the shakshuka base; top with cubes of white cheese and the mini kofta', 'املا طبقين فرن صغيرين بقاعدة الشكشوكة؛ وفوقها مكعبات الجبنة البيضاء والكفتة الصغيرة', 2, None, None), (2, 'Air fryer 190 °C, 9 min; kofta to 71 °C', 'قلاية هوائية 190 درجة 9 دقايق؛ الكفتة لحد 71 درجة', 9, 'Bake the cups', 71)],
  her='Her mini kofta to 71 °C (mince); white cheese pasteurized.', herAr='كفتة هي لحد 71 درجة (مفروم)؛ والجبنة البيضاء مبسترة.',
  fri=[('kofta', 'Mix and shape the mini kofta (16), freeze flat in a bag', 'اخلط وشكّل الكفتة الصغيرة (16) وجمّدها مسطّحة في كيس', 'him', 'friday', 'hands', 15)],
  summary='Egg-free shakshuka in cups: tomato base from the mid-week session, white cheese cubes and mini kofta.')
B('taameya', 'طعمية من الفريزر مع طحينة وسلطة', "Ta'meya from frozen with tahini and salad", prot='legumes', trad='Egyptian', heat=1, carb=False,
  mode='set_and_forget', app='air_fryer', wait=10, active=3, equip='Air fryer',
  own=[("Ta'meya", 'olive-oil 8'), ('Gebna', 'domiati 100')], refs=[('base', 'cmp-taameya-mix', 400, 'Raw patties, frozen', 'أقراص وني متجمّدة'), ('sauce', 'cmp-tahini-lemon', 100, None, None)] + SAL_REFS,
  extra=[SAL_OWN], freezer=(True, "Ta'meya patties · 24 · raw · date", 60), nb=[NB_SALAD],
  fire=[(0, 'Air fryer 190 °C; brush the frozen patties with a little oil, one layer', 'قلاية هوائية 190 درجة؛ ادهن الأقراص المجمّدة بشوية زيت طبقة واحدة', 1, None, None), (1, 'Cook 10 min, turning once, until deep brown and crisp', 'اطبخ 10 دقايق مع القلب مرة لحد ما تبقى بني غامق ومقرمشة', 10, "Cook the ta'meya")],
  her='Cooked through and hot; no raw centre.', herAr='مستوية من جوه وسخنة؛ من غير نص وني.',
  fri=[('shape', "Shape the ta'meya patties and freeze flat on a tray, then bag", 'شكّل أقراص الطعمية وجمّدها مسطّحة على صينية وبعدين كيّسها', 'her', 'friday', 'hands', 25)],
  summary="Raw ta'meya patties shaped on Friday and cooked from frozen in the air fryer; tahini and the salad kit.")
B('ful-gebna', 'فول بالزيت والكمون والليمون مع جبنة وسلطة', 'Ful with oil, cumin and lemon, gebna and salad', prot='legumes', trad='Egyptian', heat=1,
  mode='set_and_forget', app='microwave', wait=2, active=3, equip='Microwave',
  own=[('Gebna', 'domiati 120')], refs=[('base', 'cmp-ful-medames', 480, 'Weekly batch, 160 g each', 'دفعة الأسبوع، 160 جم لكل واحد')] + SAL_REFS,
  extra=[SAL_OWN], freezer=(False, None, None), nb=[NB_SALAD],
  fire=[(0, 'Microwave the ful 2 min, stirring once; plate with the gebna', 'سخّن الفول في الميكروويف دقيقتين مع التقليب مرة؛ وقدّمه مع الجبنة', 2, 'Heat the ful', 74)],
  her='Pasteurized white cheese; ful reheated steaming hot.', herAr='جبنة بيضاء مبسترة؛ والفول مسخّن سخن جداً.',
  fri=[], summary='Ful batch (150 g cooked legumes each) with gebna and the salad kit; counts as a legume carb serving.')
B('hawawshi', 'حواوشي على الشواية', 'Hawawshi on the electric grill', prot='beef', trad='Egyptian', heat=1, carb=True, tags=['carb_day'],
  mode='set_and_forget', app='electric_grill', wait=8, active=3, equip='Electric grill',
  own=[('Bread', 'saj-bread 240')], refs=[('base', 'cmp-hawawshi-filling', 420, 'Stuffed Friday, frozen', 'بتتحشي الجمعة وتتجمّد'), ('pickle', 'cmp-pickled-chilies', 30, None, None)] + SAL_REFS,
  extra=[SAL_OWN], freezer=(True, 'Hawawshi · 2 · raw in bread · date', 60),
  nb=[('Move 2 hawawshi from the freezer to the fridge', 'نقل 2 حواوشي من الفريزر للتلاجة')],
  fire=[(0, 'Electric grill medium-high; hawawshi on, lid down', 'الشواية الكهربا على نار متوسطة لعالية؛ حط الحواوشي واقفل الغطا', 1, None, None), (1, 'Grill 8 min, turning once; the mince must reach 71 °C', 'اشوي 8 دقايق مع القلب مرة؛ اللحمة لازم توصل 71 درجة', 8, 'Grill the hawawshi', 71)],
  her='Her hawawshi to 71 °C (mince); cut open to check.', herAr='حواوشي هي لحد 71 درجة (مفروم)؛ اقطعه وشوف.',
  fri=[('stuff', 'Stuff the saj bread with the raw hawawshi filling, press flat, wrap, freeze flat', 'احشي خبز الصاج بحشوة الحواوشي النية وافردها ولفّها وجمّدها مسطّحة', 'him', 'friday', 'hands', 20)],
  summary='Hawawshi stuffed on Friday, frozen, 8 min on the grill. Carb day.')
B('hummus-shawarma', 'حمص وشاورما فراخ مع سلطة', 'Hummus and chicken shawarma plate with salad', prot='chicken', trad='Lebanese', heat=1, tags=['office'],
  mode='grab', app='none', wait=0, active=2, equip=None,
  own=[], refs=[('side', 'cmp-hummus', 300, 'Weekly batch', 'دفعة الأسبوع'), ('protein', 'cmp-shawarma-chicken', 250, 'Cold or 1 min microwave', 'باردة أو دقيقة ميكروويف'), ('pickle', 'cmp-pickled-turnips', 60, None, None)] + SAL_REFS,
  extra=[SAL_OWN], freezer=(False, None, None), nb=[NB_SALAD],
  fire=[(0, 'Plate the hummus, the sliced shawarma chicken and the salad; microwave the chicken 1 min if you like it warm', 'قدّم الحمص والشاورما المقطّعة والسلطة؛ وسخّن الفراخ دقيقة في الميكروويف لو بتحبها سخنة', 2, None, None)],
  her='Cooked chicken eaten within 3 days of cooking; reheated until steaming.', herAr='الفراخ المطبوخة تتاكل في 3 أيام؛ وتتسخّن لحد ما تبقى سخنة.',
  fri=[], summary='Grab plate from the Friday prep: hummus batch, shawarma chicken, pickled turnips and the salad kit.')
B('gebna-toastie', 'توست جبنة وحلومي بالزعتر', "Gebna and halloumi toastie with tomato and za'atar", prot='dairy', trad='Egyptian', heat=0, carb=True, tags=['carb_day'],
  mode='fresh', app='electric_grill', wait=4, active=3, equip='Electric grill',
  own=[('Toastie', 'saj-bread 240; domiati 150; halloumi 120; tomato 200')], refs=[('rub', 'cmp-zaatar', 9, 'On the cheese', 'على الجبنة')] + SAL_REFS[:1] + SAL_REFS[2:],
  extra=[('Salad (cut each morning, 2 min)', 'cucumber 200')], freezer=(False, None, None), nb=[NB_SALAD],
  fire=[(0, "Fill the saj with the sliced gebna, halloumi, tomato and za'atar", 'احشي الصاج بشرايح الجبنة والحلومي والطماطم والزعتر', 1, None, None), (1, 'Electric grill 4 min until golden and the cheese melts', 'الشواية الكهربا 4 دقايق لحد ما يدهّب والجبنة تدوب', 4, 'Press the toastie')],
  her='Pasteurized cheeses only.', herAr='جبن مبستر بس.', fri=[], summary="Cheese toastie with za'atar on the grill. Carb day.")
B('yogurt-bowl', 'زبادي تركي بالطحينة ودبس التمر والجوز (له بس)', 'Turkish yogurt bowl (him only)', prot='dairy', trad='Turkish', heat=0, tags=['him_only', 'office'], portions=2,
  mode='grab', app='none', wait=0, active=2, equip=None,
  own=[('Bowl', 'greek-yogurt 400; tahini 30; date-molasses 30; walnuts 40')], refs=[], extra=[], freezer=(False, None, None), nb=[],
  fire=[(0, 'Spoon the yogurt into a bowl, swirl in the tahini and date molasses, scatter the chopped walnuts', 'حط الزبادي في طبق وقلّب فيه الطحينة ودبس التمر ورش الجوز المفروم', 2, None, None)],
  her='Him only.', herAr='له بس.',
  fri=[], summary='Him only: one bowl, with 2 boiled eggs on the side.')


def apply(dishes, comps, make_step):
    n = 0
    for did, sp in SPEC.items():
        was = sp.get('portions', TABLE_WAS)
        now = 1 if sp.get('portions') == 2 else TABLE_NOW  # him-only bowl: one bowl
        f = now / was
        own = []
        for grp, spec in sp['own'] + sp['extra']:
            for l in LL(spec):
                l['group'] = grp
                if grp.startswith('Salad'):
                    l['_div'] = TABLE_WAS  # salad stays 3 shares: her 1, his 2
                elif l.get('qty'):
                    l['qty'] = _scaled(l['qty'], f, l.get('unit'))
                own.append(l)
        refs = []
        for role, cid, qty, note, noteAr in sp['refs']:
            if role not in ('salad', 'dressing'):
                qty = _scaled(qty, f, comps[cid]['yieldUnit'])
            r = {'role': role, 'componentId': cid, 'qty': qty, 'unit': comps[cid]['yieldUnit']}
            if role in ('salad', 'dressing'):
                r['_div'] = TABLE_WAS
            if note:
                r['note'] = note
                r['noteAr'] = noteAr
            refs.append(r)
        pull = [{'componentId': r['componentId'], 'text': comps[r['componentId']]['name'] + ' (%s %s)' % (r['qty'], r['unit']),
                 'textAr': comps[r['componentId']]['nameAr'] + ' (%s %s)' % (r['qty'], 'جم' if r['unit'] == 'g' else r['unit'])} for r in refs]
        for l in own:
            e = BY_KEY.get((l.get('ingredientId') or 'ing-')[4:])
            q = l.get('qty')
            q = '' if q is None else (round(q) if q >= 10 or q == int(q) else q)
            pull.append({'text': ('%s %s %s' % (l['name'], q, l.get('unit', ''))).strip(), 'textAr': ('%s %s %s' % ((e['ar'] if e else None) or l['name'], q, _unit_ar(l.get('unit')))).strip()})
        fire = []
        for at, en, ar, m, lab, t in [tuple(x) + (None,) * (6 - len(x)) for x in sp['fire']]:
            s = {'atMin': at, 'text': en, 'textAr': ar}
            if m:
                s['minutes'] = m
            if lab:
                s['timerLabel'] = lab
            if t:
                s['tempC'] = t
            fire.append(s)
        finish = []
        for r in refs:
            for fs in comps[r['componentId']]['prep']['finishSteps']:
                finish.append({'componentId': r['componentId'], 'text': fs['text'], 'textAr': fs['textAr']})
        service = {'mode': sp['mode'], 'appliance': sp['app'], 'waitMin': sp['wait'], 'activeMin': sp['active'],
                   'nightBefore': [{'text': a, 'textAr': b} for a, b in sp['nb']], 'pull': pull, 'fire': fire, 'finish': finish,
                   'herNote': sp['her'], 'herNoteAr': sp['herAr']}
        tasks = []
        for i, en, ar, who, when, kind, m in sp['fri']:
            tasks.append({'id': i, 'title': en, 'titleAr': ar, 'who': who, 'when': when, 'kind': kind, 'minutes': m})
        if sp['freezer'][0]:
            tasks.append({'id': 'thaw', 'title': sp['nb'][0][0], 'titleAr': sp['nb'][0][1], 'who': 'either', 'when': 'day_before', 'kind': 'hands', 'minutes': 1})
        tasks.append({'id': 'cook', 'title': 'Make breakfast: ' + sp['name'], 'titleAr': 'اعمل الفطار: ' + sp['ar'], 'who': 'him', 'when': 'cook_day', 'kind': 'hands', 'minutes': sp['active']})
        steps = [{k: v for k, v in s.items() if k != 'atMin'} for s in fire]
        fz = {'freezable': sp['freezer'][0], 'acidAtThaw': False}
        if sp['freezer'][0]:
            fz.update(labelNote=sp['freezer'][1], keepsDaysFridge=1)
        d = dict(id=did, name=sp['name'], nameAr=sp['ar'], mealType='breakfast', proteinType=sp['prot'], tradition=sp['trad'], heat=sp['heat'], difficulty='easy',
                 activeMin=sp['active'], totalMin=sp['active'] + sp['wait'], status='want_to_try', source='sprint01', sourceUrl=None, equipment=sp['equip'],
                 summary=sp['summary'], components=refs, ingredients=own, steps=steps, prepTasks=tasks, freezer=fz,
                 safety=_safety(did),
                 splitNote=('Him only: one bowl + %d boiled eggs.' % HIM_EGGS) if sp.get('portions') == 2 else
                 ('One shared plate: her 1 portion; him 1 portion + %d boiled eggs and a double salad.' % HIM_EGGS),
                 carbSide=None, costNote=None, photoUrl=None, tags=['breakfast_v2', 'assembly'] + sp.get('tags', []), tweakNotes=None)
        # extraKcal/extraProteinG get his second salad share added in add_eggs (after nutrition is known)
        service['himPlate'] = {'portions': 1, 'extraKcal': HIM_EGGS * EGG_K, 'extraProteinG': round(HIM_EGGS * EGG_P, 1),
                               'extra': '%d boiled eggs + double salad' % HIM_EGGS, 'extraAr': '%d بيض مسلوق + سلطة دبل' % HIM_EGGS}
        d['service'] = service
        d['_portions'] = now
        dishes.append(d)
        n += 1
    return n


# audit round 1 (W1-06, W1-30): one safety note per breakfast, and her target temperature on every cooked-meat plate
SAFETY = {
    'dish-bf-beef-burrito': (71, "Egg-free. Pasteurized cheese only; the beef mince filling reaches 71 C and the frozen burrito is reheated steaming hot."),
    'dish-bf-chicken-burrito': (74, 'Egg-free. Pasteurized cheese only; the chicken filling reaches 74 C and the frozen burrito is reheated steaming hot.'),
    'dish-bf-halloumi-sogo': (74, "Egg-free. Pasteurized halloumi only; the beef sogo' (no pork) to 74 C."),
    'dish-bf-shakshuka-cup': (71, 'Egg-free. Pasteurized white cheese only; the mini kofta (mince) to 71 C.'),
    'dish-bf-taameya': (None, 'Egg-free. Pasteurized white cheese only; the patties are cooked through from frozen, no raw centre.'),
    'dish-bf-ful-gebna': (None, 'Egg-free. Pasteurized white cheese only; the ful is reheated steaming hot.'),
    'dish-bf-hawawshi': (71, 'Egg-free. The beef mince filling reaches 71 C inside the bread.'),
    'dish-bf-hummus-shawarma': (74, 'Egg-free. Cooked shawarma chicken is eaten within 3 days of cooking and reheated until steaming hot (74 C) for her.'),
    'dish-bf-gebna-toastie': (None, 'Egg-free. Pasteurized cheeses only.'),
    'dish-bf-yogurt-bowl': (None, 'Him only. Pasteurized yogurt.'),
}


def _safety(did):
    t, note = SAFETY[did]
    out = {'note': note}
    if t:
        out['herTargetTempC'] = t
    return out


def _unit_ar(u):
    return {'g': 'جم', 'ml': 'مل', 'pc': 'حبة'}.get(u, '')


def _scaled(qty, f, unit):
    """Scale a quantity; pieces stay whole, grams/ml round to 5."""
    v = qty * f
    if unit in ('pc', 'piece', 'pcs'):
        return max(1, round(v))
    return max(5, int(round(v / 5.0)) * 5) if v >= 5 else round(v, 1)


def add_eggs(dishes, comps):
    """His breakfast = 1 portion + HIM_EGGS boiled eggs (him only). Returns id -> (portion protein, his protein, eggs)."""
    report = {}
    for d in dishes:
        if d['id'] not in SPEC:
            continue
        p = d['proteinPerPortion']
        eggs = HIM_EGGS
        sk, sp_ = d.pop('_saladShare', (0.0, 0.0))
        hp = d['service'].get('himPlate')
        if hp is not None and not any(t == 'him_only' for t in d['tags']):
            hp['extraKcal'] = round(hp['extraKcal'] + sk)
            hp['extraProteinG'] = round(hp['extraProteinG'] + sp_, 1)
        elif hp is not None:
            hp['extraKcal'] = round(hp['extraKcal'])
            hp['extra'], hp['extraAr'] = '%d boiled eggs' % HIM_EGGS, '%d بيض مسلوق' % HIM_EGGS
        d['components'].append({'role': 'side', 'componentId': 'cmp-boiled-eggs', 'qty': eggs, 'unit': 'pc', 'himOnly': True,
                                'note': 'Him only: %d boiled eggs on the side' % eggs, 'noteAr': 'له بس: %d بيض مسلوق على الجنب' % eggs})
        d['service']['pull'].append({'componentId': 'cmp-boiled-eggs', 'text': '%d boiled eggs (him only)' % eggs, 'textAr': '%d بيض مسلوق (له بس)' % eggs})
        d['service']['nightBefore'].append({'text': 'Peel %d boiled eggs for him' % eggs, 'textAr': 'قشّر %d بيض مسلوق له' % eggs})
        d['service']['finish'].append({'componentId': 'cmp-boiled-eggs', 'text': '%d boiled eggs on his plate only, salt and cumin.' % eggs, 'textAr': '%d بيض مسلوق في طبقه هو بس، مع ملح وكمون.' % eggs})
        report[d['id']] = (p, round(p + (hp or {}).get('extraProteinG', eggs * EGG_P), 1), eggs)
    return report
