"""Last pass over the seed's Arabic: timer labels (timerLabelAr), her-plate notes (herNoteAr) and the few
noteAr strings that read machine-made. The app prefixes a her-plate note with "طبق <name>:", so these notes do
not name her."""
import re

# ------------------------------------------------------------------ timer labels
TIMER_AR = {
    '180 °C': 'سخّن لـ 180 درجة', 'Air fry': 'قلاية هوائية', 'Air-fry eggplant': 'قلاية هوائية للباذنجان',
    'Air-fry the legs': 'قلاية هوائية للأوراك', 'Air-fry the thighs': 'قلاية هوائية للفخاد', 'Aromatics': 'تحمير النكهات',
    'Bake': 'الفرن', 'Bake parmigiana': 'فرن البارميجانا', 'Bake peppers': 'فرن الفلفل', 'Bake the cups': 'فرن الأكواب',
    'Bake the fish': 'فرن السمك', 'Balsamic reduction': 'تقليل البلسميك', 'Base': 'القاعدة', 'Beans': 'الفاصوليا',
    'Beef cooks': 'تسوية اللحمة', 'Boil eggs': 'سلق البيض', 'Braise': 'تسوية على نار هادية', 'Braise lamb': 'تسوية الضاني',
    'Braise veal': 'تسوية البتلو', 'Broth': 'المرق', 'Brown': 'تحمير', 'Brown balls': 'تحمير الكرات',
    'Brown butter': 'تحمير الزبدة', 'Brown chicken': 'تحمير الفراخ', 'Brown lamb': 'تحمير الضاني', 'Brown veal': 'تحمير البتلو',
    'Cauli couscous': 'كسكسي القرنبيط', 'Cauli rice': 'رز القرنبيط', 'Cauliflower': 'القرنبيط', 'Char': 'تفحيم',
    'Char eggplant': 'تفحيم الباذنجان', 'Char the zucchini': 'تفحيم الكوسة', 'Char veg': 'تفحيم الخضار', 'Chili base': 'قاعدة الشطة',
    'Chimichurri': 'الشيميتشوري', 'Clouds': 'سحب البيض', 'Combine': 'الخلط', 'Cook': 'الطبخ', 'Cook chicken': 'طبخ الفراخ',
    'Cook meatballs': 'طبخ الكرات', 'Cook shrimp': 'طبخ الجمبري', 'Cook the fish': 'طبخ السمك', "Cook the ta'meya": 'تسوية الطعمية',
    'Cook the thighs': 'طبخ الفخاد', 'Crisp the beef': 'تقميش اللحمة', 'Crisp the burritos': 'تقميش البوريتو',
    'Crisp the wings': 'تقميش الأجنحة', 'Drain': 'التصفية', 'Dressing': 'الدريسينج', 'Dukkah': 'الدقة', 'Eat cold or': 'تتاكل باردة أو',
    'Egg ribbons': 'شرايط البيض', 'Eggplant': 'الباذنجان', 'Eggplant bed': 'فرشة الباذنجان', 'Eggs': 'البيض', 'Filling': 'الحشوة',
    'Finish': 'اللمسة الأخيرة', 'Finish duck': 'تسوية البط', 'Finish hers': 'تسوية طبقها', 'Finish the beef': 'تسوية اللحمة',
    'Fry fish': 'قلي السمك', 'Fry paste': 'تحمير المعجون', 'Garlic butter': 'زبدة الثوم', 'Glaze': 'التلميع', 'Green beans': 'الفاصوليا الخضرا',
    'Grill': 'الشوي', 'Grill adana': 'شوي الأضنة', 'Grill char': 'تفحيم على الشواية', 'Grill chicken': 'شوي الفراخ', 'Grill fish': 'شوي السمك',
    'Grill kafta': 'شوي الكفتة', 'Grill kebab': 'شوي الكباب', 'Grill kofta': 'شوي الكفتة', 'Grill lamb': 'شوي الضاني',
    'Grill the Adana': 'شوي الأضنة', 'Grill the anticuchos': 'شوي الأنتيكوتشوس', 'Grill the chicken': 'شوي الفراخ',
    'Grill the chops': 'شوي الريش', 'Grill the hawawshi': 'شوي الحواوشي', 'Grill the joojeh': 'شوي الجوجة', 'Grill the kebab': 'شوي الكباب',
    'Grill the kofta': 'شوي الكفتة', 'Grill the koobideh': 'شوي الكوبيدة', 'Grill the plate': 'شوي الطبق', 'Grill the sis': 'شوي الشيش',
    'Grill the skewers': 'شوي الأسياخ', 'Grill the thighs': 'شوي الفخاد', 'Grill the yakitori': 'شوي الياكيتوري',
    'Grill veg': 'شوي الخضار', 'Halloumi': 'الحلومي', 'Heat milk': 'تسخين اللبن', 'Heat the base': 'تسخين القاعدة', 'Heat the fryer': 'تسخين القلاية',
    'Heat the ful': 'تسخين الفول', 'Heat the grill': 'تسخين الشواية', 'Heat the oven': 'تسخين الفرن', 'Heat the pan': 'تسخين المقلاة',
    'Her omelette': 'أومليت طبقها', 'Her slices': 'شرايح طبقها', 'Herb butter': 'زبدة الأعشاب', 'Infuse broth': 'نقع المرق',
    'Kofta pan': 'كفتة المقلاة', 'Marinate': 'التتبيل', 'Mash': 'الهرس', 'Meatballs': 'الكرات', 'Omelette': 'الأومليت', 'Onion': 'البصل',
    'Onions': 'البصل', 'Onions on top': 'البصل فوق', 'Pebre': 'البيبري', 'Pepper': 'الفلفل', 'Pepper oil': 'زيت الفلفل', 'Peppers': 'الفلفل',
    'Peppers and onion': 'الفلفل والبصل', 'Pineapple': 'الأناناس', 'Poach': 'السلق', 'Poach chicken': 'سلق الفراخ', 'Poach fish': 'سلق السمك',
    'Poach shrimp': 'سلق الجمبري', 'Preheat': 'تسخين مسبق', 'Prep fish': 'تجهيز السمك', 'Press the toastie': 'كبس التوستي', 'Purée': 'الهرس الناعم',
    'Ratatouille': 'الراتاتوي', 'Ratatouille start': 'بداية الراتاتوي', 'Reheat': 'إعادة التسخين', 'Reheat the beef': 'تسخين اللحمة',
    'Reheat the filling': 'تسخين الحشوة', 'Render fat': 'إذابة الدهن', 'Rest': 'راحة', 'Rest the chops': 'راحة الريش', 'Rest the steaks': 'راحة الستيك',
    'Rice': 'الرز', 'Rice crust': 'قرمشة الرز', 'Roast': 'التحمير في الفرن', 'Roast chicken': 'تحمير الفراخ', 'Roast fish': 'تحمير السمك',
    'Roast lamb': 'تحمير الضاني', 'Roast the beans': 'تحميص الفاصوليا', 'Roast the bream': 'تحمير الدنيس', 'Roast veg': 'تحمير الخضار',
    'Rub': 'التتبيلة الجافة', 'Salt the cucumber': 'تمليح الخيار', 'Sauce': 'الصوص', 'Seafood': 'المأكولات البحرية', 'Sear': 'التحمير',
    'Sear chicken': 'تحمير الفراخ', 'Sear his': 'تحمير طبقه', 'Sear racks': 'تحمير الريش', 'Sear shrimp': 'تحمير الجمبري', 'Sear steak': 'تحمير الستيك',
    'Sear the beef': 'تحمير اللحمة', 'Sear the calamari': 'تحمير الكاليماري', 'Sear the chops': 'تحمير الريش', 'Sear the shrimp': 'تحمير الجمبري',
    'Sear the steaks': 'تحمير الستيك', 'Set eggs': 'تسوية البيض', 'Shrimp': 'الجمبري', 'Simmer': 'غلي هادي', 'Simmer balls': 'غلي الكرات',
    'Simmer chicken': 'غلي الفراخ', 'Simmer fish': 'غلي السمك', 'Skim': 'شيل الريم', 'Slow roast': 'تحمير بطيء', 'Soffritto': 'السوفريتو',
    'Soften': 'تطرية', 'Soften onion': 'تطرية البصل', 'Spice': 'البهارات', 'Spices': 'البهارات', 'Steam cauliflower': 'بخار القرنبيط',
    'Temper': 'تدفئة', 'Temper steak': 'تدفئة الستيك', 'Thicken': 'التتخين', 'Toast almonds': 'تحميص اللوز', 'Toast nuts': 'تحميص المكسرات',
    'Tomato': 'الطماطم', 'Tomato cook': 'طبخ الطماطم', 'Tomato sauce': 'صوص الطماطم', 'Tomatoes': 'الطماطم', 'Veg': 'الخضار', 'Veg bed': 'فرشة الخضار',
    'Veg char': 'تفحيم الخضار', 'Warm chickpeas': 'تسخين الحمص', 'Warm ful': 'تسخين الفول', 'Warm the rice': 'تسخين الرز',
    'Warm the sauce': 'تسخين الصوص', 'Whip': 'الخفق', 'Wilt the spinach': 'تدبيل السبانخ', 'Zucchini': 'الكوسة',
}

# ------------------------------------------------------------------ her-plate notes, keyed by the English note
HER_AR = {
    'Her fillet from the thick part: 63 °C and opaque to the bone. Pull bones for her.': 'الفيليه من الجزء السميك يوصل 63 درجة ويبقى معتم لحد العضم. شيل الشوك من طبقها.',
    'Her medallions to 63 °C plus a 3 min rest; no pink centre.': 'الميداليون يوصل 63 درجة ويرتاح 3 دقايق؛ من غير أي لون وردي في النص.',
    'Chicken to 74 °C, same for both; pasteurized toum is fine.': 'الفراخ على 74 درجة للاتنين؛ الثومية المبسترة مفيهاش مشكلة.',
    'Her shrimp fully opaque and firm (about 63 °C).': 'الجمبري يبقى معتم ومتماسك تماماً (حوالي 63 درجة).',
    'Thigh to 74 °C minimum, same for both; peri-peri sauce for her on the side.': 'الفخذة على 74 درجة على الأقل للاتنين؛ وصوص البيري بيري على الجنب.',
    'Her kebab to 71 °C (mince), no pink.': 'الكباب يوصل 71 درجة (مفروم) ومن غير أي لون وردي.',
    'Leg quarter to 74 °C at the bone, same for both.': 'الورك على 74 درجة عند العضم للاتنين.',
    'Her chops to 63 °C plus a 3 min rest.': 'الريش توصل 63 درجة وترتاح 3 دقايق.',
    'Her seafood fully opaque (fish 63 °C, shrimp opaque); calamari firm.': 'المأكولات البحرية تبقى معتمة تماماً (السمك 63 درجة)، والكاليماري متماسك.',
    'Chicken to 74 °C, same for both.': 'الفراخ على 74 درجة للاتنين.',
    'Her fillet to 63 °C and opaque.': 'الفيليه يوصل 63 درجة ويبقى معتم.',
    'Her beef to 63 °C, then rest 3 min (cook her portion last, 1 min more).': 'اللحمة توصل 63 درجة وترتاح 3 دقايق (اطبخ طبقها آخر واحد بدقيقة زيادة).',
    'Thigh to 74 °C minimum, same for both.': 'الفخذة على 74 درجة على الأقل للاتنين.',
    'Reheated steaming hot: 74 °C all through.': 'تتسخّن لحد ما تبقى سخنة جداً: 74 درجة في النص.',
    'Her kofta to 71 °C at the centre.': 'الكفتة توصل 71 درجة في النص.',
    'Her fish to 63 °C and opaque; bones removed.': 'السمك يوصل 63 درجة ويبقى معتم؛ من غير شوك.',
    'Her kebab to 71 °C at the centre (mince).': 'الكباب يوصل 71 درجة في النص (مفروم).',
    'Chicken to 74 °C, same for both; rest 3 min.': 'الفراخ على 74 درجة للاتنين؛ سيّبها ترتاح 3 دقايق.',
    'Her kebab to 71 °C at the centre.': 'الكباب يوصل 71 درجة في النص.',
    'Her steak to 63 °C, then rest 3 min.': 'الستيك يوصل 63 درجة وبعدها يرتاح 3 دقايق.',
    'Thigh to 74 °C, same for both.': 'الفخذة على 74 درجة للاتنين.',
    'Her skewers to 63 °C, then rest 3 min.': 'الأسياخ توصل 63 درجة وبعدها ترتاح 3 دقايق.',
    'Her calamari fully opaque and firm (63 °C).': 'الكاليماري يبقى معتم ومتماسك تماماً (63 درجة).',
    'Her beef to 63 °C, then rest 3 min.': 'اللحمة توصل 63 درجة وبعدها ترتاح 3 دقايق.',
    'Wings to 74 °C at the thickest joint, same for both.': 'الأجنحة على 74 درجة عند أسمك مفصل للاتنين.',
    'Her shrimp fully opaque; rest 1 min.': 'الجمبري يبقى معتم تماماً؛ سيّبه دقيقة يرتاح.',
    'Thigh to 74 °C, same for both; rest 3 min.': 'الفخذة على 74 درجة للاتنين؛ سيّبها ترتاح 3 دقايق.',
    'Her steak to 63 °C, then rest 3-4 min.': 'الستيك يوصل 63 درجة وبعدها يرتاح من 3 لـ 4 دقايق.',
    'Her chops to 63 °C, then rest 3 min.': 'الريش توصل 63 درجة وبعدها ترتاح 3 دقايق.',
    'Filling steaming hot all through (74 °C), same for both.': 'الحشوة سخنة جداً في النص (74 درجة) للاتنين.',
    'Her burrito steaming hot all through (the mince filling is safe at 71 °C).': 'البوريتو يتسخّن لحد ما يبقى سخن جداً في النص (حشوة اللحمة المفرومة آمنة عند 71 درجة).',
    'Her burrito steaming hot all through (74 °C).': 'البوريتو يتسخّن لحد ما يبقى سخن جداً في النص (74 درجة).',
    "Pasteurized halloumi only; her sogo' to 74 °C.": 'حلومي مبستر بس؛ والسجق على 74 درجة.',
    'Her mini kofta to 71 °C (mince); white cheese pasteurized.': 'الكفتة الصغيرة توصل 71 درجة (مفروم)؛ والجبنة البيضاء مبسترة.',
    'Cooked through and hot; no raw centre.': 'تتسوّى من جوه وتبقى سخنة؛ من غير نص ني.',
    'Pasteurized white cheese; ful reheated steaming hot.': 'جبنة بيضاء مبسترة؛ والفول يتسخّن لحد ما يبقى سخن جداً.',
    'Her hawawshi to 71 °C (mince); cut open to check.': 'الحواوشي يوصل 71 درجة (مفروم)؛ اقطعه وتأكد من النص.',
    'Cooked chicken eaten within 3 days of cooking; reheated until steaming.': 'الفراخ المطبوخة تتاكل في خلال 3 أيام من الطبخ؛ وتتسخّن لحد ما تبقى سخنة جداً.',
    'Pasteurized cheeses only.': 'جبن مبستر بس.',
    'Him only.': 'ده له هو بس.',
}

# ------------------------------------------------------------------ noteAr strings, keyed by the English note
NOTE_AR = {
    'Spoon over the fish': 'اغرف منه فوق السمك',
    'Spoon over the sliced steak': 'اغرف منه فوق شرايح الستيك',
    'One coin per steak while resting': 'قرص واحد فوق كل ستيك وهو بيرتاح',
    'Garlic, parsley and butter in one coin': 'ثوم وبقدونس وزبدة في قرص واحد',
    'Side sauce for heat': 'صوص على الجنب للشطة',
    'Reheat to a simmer': 'سخّنها لحد ما تفور على نار هادية',
    'For extra heat': 'لو عايز شطة زيادة',
    'Raw patties, frozen': 'أقراص نيّة متجمّدة',
    'Frozen flat on the steaks; the citrus goes on 2-4 h before cooking': 'متجمّد مسطّح على الستيك؛ الحمضيات بتتحط قبل الطبخ من ساعتين لـ 4 ساعات',
    'Red-pepper style: add the extra flakes': 'بالفلفل الأحمر: ضيف الشطة الزيادة',
    'Cut-fresh salad': 'سلطة مقطّعة طازة',
    'Cold or 1 min microwave': 'باردة أو دقيقة في الميكروويف',
    'Melt and baste in the last 2 min': 'دوّبها وادهن بيها في آخر دقيقتين',
}


def _eggs_ar(n):
    return {1: 'بيضة', 2: 'بيضتين'}.get(n) or ('%d بيضات' % n if 3 <= n <= 10 else '%d بيضة' % n)


def apply(dishes, components):
    miss = []

    def labels(o):
        if isinstance(o, dict):
            if o.get('timerLabel'):
                ar = TIMER_AR.get(o['timerLabel'])
                if ar is None:
                    miss.append(o['timerLabel'])
                else:
                    o['timerLabelAr'] = ar
            for v in o.values():
                labels(v)
        elif isinstance(o, list):
            for v in o:
                labels(v)

    def notes(o):
        if isinstance(o, dict):
            en, ar = o.get('note'), o.get('noteAr')
            if en and ar:
                m = re.match(r'^Him only: (\d+) boiled eggs on the side$', en)
                if m:
                    o['noteAr'] = 'له بس: بيض مسلوق (%s) على الجنب' % _eggs_ar(int(m.group(1)))
                elif en in NOTE_AR:
                    o['noteAr'] = NOTE_AR[en]
            for v in o.values():
                notes(v)
        elif isinstance(o, list):
            for v in o:
                notes(v)

    for d in dishes:
        labels(d.get('steps'))
        labels(d.get('service'))
        notes(d.get('components'))
        notes(d.get('ingredients'))
        notes(d.get('service'))
        sv = d.get('service') or {}
        if sv.get('herNote'):
            ar = HER_AR.get(sv['herNote'].strip())
            if ar is None:
                miss.append('herNote:' + sv['herNote'])
            else:
                sv['herNoteAr'] = ar
    for c in components:
        labels(c)
    assert not miss, 'arabic_polish: no Arabic for %s' % sorted(set(miss))
