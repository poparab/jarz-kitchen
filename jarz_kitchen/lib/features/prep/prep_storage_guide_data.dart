// Pure Dart data & filter helpers for the in-app Prep & Storage Guide (/prep-guide).
// Covers vegetable cleaning/storing (Friday fuller + Tuesday quick refresh) and
// batch marinade / TTC fridge-life safety rules.

/// Which prep window handles this item.
enum PrepGuideSession { friday, tuesday, both, atService }

extension PrepGuideSessionLabel on PrepGuideSession {
  String label(bool arabic) => switch (this) {
        PrepGuideSession.friday => arabic ? 'الجمعة' : 'Friday',
        PrepGuideSession.tuesday => arabic ? 'الثلاثاء' : 'Tuesday',
        PrepGuideSession.both => arabic ? 'الجمعة والثلاثاء' : 'Fri & Tue',
        PrepGuideSession.atService => arabic ? 'وقت التقديم' : 'At service',
      };
}

class ProduceStorageItem {
  final String id;
  final String nameEn;
  final String nameAr;
  final PrepGuideSession session;
  final bool cutAhead;
  final String shelfDaysTextEn;
  final String shelfDaysTextAr;
  final String washDryEn;
  final String washDryAr;
  final String cutRuleEn;
  final String cutRuleAr;
  final String containerEn;
  final String containerAr;

  const ProduceStorageItem({
    required this.id,
    required this.nameEn,
    required this.nameAr,
    required this.session,
    required this.cutAhead,
    required this.shelfDaysTextEn,
    required this.shelfDaysTextAr,
    required this.washDryEn,
    required this.washDryAr,
    required this.cutRuleEn,
    required this.cutRuleAr,
    required this.containerEn,
    required this.containerAr,
  });

  String name(bool arabic) => arabic ? nameAr : nameEn;
  String shelf(bool arabic) => arabic ? shelfDaysTextAr : shelfDaysTextEn;
  String washDry(bool arabic) => arabic ? washDryAr : washDryEn;
  String cutRule(bool arabic) => arabic ? cutRuleAr : cutRuleEn;
  String container(bool arabic) => arabic ? containerAr : containerEn;
}

class MarinadePlaybookItem {
  final String id;
  final String titleEn;
  final String titleAr;
  final String shelfEn;
  final String shelfAr;
  final String location; // pantry | freezer | fridge
  final String summaryEn;
  final String summaryAr;
  final String examplesEn;
  final String examplesAr;
  final String? warningEn;
  final String? warningAr;

  const MarinadePlaybookItem({
    required this.id,
    required this.titleEn,
    required this.titleAr,
    required this.shelfEn,
    required this.shelfAr,
    required this.location,
    required this.summaryEn,
    required this.summaryAr,
    required this.examplesEn,
    required this.examplesAr,
    this.warningEn,
    this.warningAr,
  });

  String title(bool arabic) => arabic ? titleAr : titleEn;
  String shelf(bool arabic) => arabic ? shelfAr : shelfEn;
  String summary(bool arabic) => arabic ? summaryAr : summaryEn;
  String examples(bool arabic) => arabic ? examplesAr : examplesEn;
  String? warning(bool arabic) => arabic ? warningAr : warningEn;
}

const List<ProduceStorageItem> produceStorageGuide = [
  ProduceStorageItem(
    id: 'romaine',
    nameEn: 'Romaine lettuce',
    nameAr: 'خس روماني',
    session: PrepGuideSession.both,
    cutAhead: false,
    shelfDaysTextEn: '5 days fridge',
    shelfDaysTextAr: '5 أيام في التلاجة',
    washDryEn: 'Separate leaves, rinse cold, and spin bone-dry in a salad spinner.',
    washDryAr: 'افصل الورق، اغسله بمياه باردة، وجففه تماماً في عصارة السلطة.',
    cutRuleEn: 'Keep whole leaves (or tear large pieces); slice fine only at service so edges stay crisp.',
    cutRuleAr: 'احفظه ورق سليم (أو متقطع كبير)؛ التقطيع الرفيع وقت التقديم بس عشان يفضل مقرمش.',
    containerEn: 'Airtight box lined top and bottom with dry paper towels (swap towel Tuesday).',
    containerAr: 'علبة محكمة مبطنة بورق مطبخ جاف فوق وتحت (غيّر الورق يوم الثلاثاء).',
  ),
  ProduceStorageItem(
    id: 'arugula',
    nameEn: 'Arugula / watercress',
    nameAr: 'جرجير',
    session: PrepGuideSession.both,
    cutAhead: false,
    shelfDaysTextEn: '3-4 days fridge',
    shelfDaysTextAr: '3-4 أيام في التلاجة',
    washDryEn: 'Swish gently in cold water, lift out grit, and spin very dry without bruising.',
    washDryAr: 'اشطفه برفق في مياه باردة لحد ما ينضف وجففه كويس من غير ما يتعصر.',
    cutRuleEn: 'Keep whole with thin stems trimmed; never chop ahead.',
    cutRuleAr: 'احفظه سليم مع قص السيقان التخينة بس؛ متفرموش قبلها.',
    containerEn: 'Loose inside a paper-towel-lined box (never pack tight) and refresh Tuesday.',
    containerAr: 'مفرود براحته في علبة بورق مطبخ (متكبسوش) وجدده يوم الثلاثاء.',
  ),
  ProduceStorageItem(
    id: 'herbs',
    nameEn: 'Soft herbs (parsley, cilantro, mint, dill)',
    nameAr: 'أعشاب طازجة (بقدونس، كزبرة، نعناع، شبت)',
    session: PrepGuideSession.both,
    cutAhead: false,
    shelfDaysTextEn: '5-7 days fridge · 90 days oil cubes',
    shelfDaysTextAr: '5-7 أيام تلاجة · 90 يوم مكعبات زيت',
    washDryEn: 'Wash thoroughly, shake well, and spin bone-dry before storing.',
    washDryAr: 'اغسل كويس، انفض المياه، وجففها تماماً قبل التخزين.',
    cutRuleEn: 'Keep whole and chop fresh at service, or blend excess with olive oil into freezer cubes.',
    cutRuleAr: 'احفظها سليمة وافرم وقت التقديم، أو اضرب الزيادة مع زيت زيتون في قوالب تجميد.',
    containerEn: 'Rolled loosely in dry paper towel inside a vented box (or stems in a water jar).',
    containerAr: 'ملفوفة براحتها في ورق مطبخ جاف جوه علبة مهوية (أو السيقان في برطمان مياه).',
  ),
  ProduceStorageItem(
    id: 'peppers',
    nameEn: 'Bell peppers',
    nameAr: 'فلفل رومي وألوان',
    session: PrepGuideSession.both,
    cutAhead: true,
    shelfDaysTextEn: '4-5 days cut · 90 days frozen',
    shelfDaysTextAr: '4-5 أيام متقطع · 90 يوم مجمّد',
    washDryEn: 'Wash whole and wipe completely dry before cutting so slices stay firm.',
    washDryAr: 'اغسله سليم ونشفه تماماً قبل التقطيع عشان يفضل متماسك.',
    cutRuleEn: 'Core and slice into strips for skillets or dice for salads (keep dry).',
    cutRuleAr: 'نظفه من البذر وقطّعه شرايح للطاسة أو مكعبات للسلطة (ويفضل جاف).',
    containerEn: 'Airtight container with a folded dry paper towel on the bottom.',
    containerAr: 'علبة محكمة وفي أرضيتها ورق مطبخ مطبق.',
  ),
  ProduceStorageItem(
    id: 'carrots',
    nameEn: 'Carrots',
    nameAr: 'جزر',
    session: PrepGuideSession.friday,
    cutAhead: true,
    shelfDaysTextEn: '5-7 days fridge',
    shelfDaysTextAr: '5-7 أيام في التلاجة',
    washDryEn: 'Wash, peel, and rinse clean.',
    washDryAr: 'اغسله وقشّره واشطفه.',
    cutRuleEn: 'Cut sticks, coins, or matchsticks ahead for snacks, slaw-free salads, and air-fryer trays.',
    cutRuleAr: 'قطّعه صوابع أو حلقات للسناك والسلطة والصواني.',
    containerEn: 'Submerged in cold water in a lidded jar (swap water Tuesday) or towel-lined box.',
    containerAr: 'مغمور في مياه باردة ببرطمان بغطا (غيّر المياه الثلاثاء) أو علبة بورق مطبخ.',
  ),
  ProduceStorageItem(
    id: 'zucchini',
    nameEn: 'Zucchini',
    nameAr: 'كوسة',
    session: PrepGuideSession.tuesday,
    cutAhead: false,
    shelfDaysTextEn: '4-5 days whole · 2 days cut',
    shelfDaysTextAr: '4-5 أيام سليمة · يومين متقطعة',
    washDryEn: 'Keep unwashed or wiped completely dry in the crisper until ready to slice.',
    washDryAr: 'خلّيها ناشفة تماماً في درج التلاجة لحد قبل ما تقطعها.',
    cutRuleEn: 'Slice 1-2 days before cooking only — cutting too early makes zucchini weep and steam in the pan.',
    cutRuleAr: 'تتقطع قبل الطبخ بيوم أو يومين بس — التقطيع بدري بيخليها تنزل مياهها في الطاسة.',
    containerEn: 'Breathable crisper drawer whole; paper-towel-lined box once sliced.',
    containerAr: 'في درج الخضار سليمة، وفي علبة بورق مطبخ بعد التقطيع.',
  ),
  ProduceStorageItem(
    id: 'cauliflower',
    nameEn: 'Cauliflower',
    nameAr: 'قرنبيط',
    session: PrepGuideSession.friday,
    cutAhead: true,
    shelfDaysTextEn: '4-5 days fridge',
    shelfDaysTextAr: '4-5 أيام في التلاجة',
    washDryEn: 'Cut into florets, rinse cold, and air-dry completely on a clean kitchen towel.',
    washDryAr: 'قسّمه زهرات، اشطفه بمياه باردة، وسيبه ينشف تماماً على فوطة مطبخ.',
    cutRuleEn: 'Cut into uniform bite-size florets ready for the air fryer or pan.',
    cutRuleAr: 'قطّعه زهرات متساوية جاهزة للقلاية الهوائية أو الطاسة.',
    containerEn: 'Vented bag or container lined with dry paper towel.',
    containerAr: 'كيس مهوي أو علبة مبطنة بورق مطبخ جاف.',
  ),
  ProduceStorageItem(
    id: 'green_beans',
    nameEn: 'Green beans',
    nameAr: 'فاصوليا خضراء',
    session: PrepGuideSession.friday,
    cutAhead: true,
    shelfDaysTextEn: '4-5 days fridge',
    shelfDaysTextAr: '4-5 أيام في التلاجة',
    washDryEn: 'Rinse well and pat bone-dry with a clean towel.',
    washDryAr: 'اغسلها كويس ونشفها تماماً بفوطة نظيفة.',
    cutRuleEn: 'Trim stem ends ahead so they go straight into the pan or air fryer.',
    cutRuleAr: 'شيل الأطراف مسبقاً عشان تنزل الطاسة أو القلاية الهوائية على طول.',
    containerEn: 'Dry airtight box lined with a paper towel.',
    containerAr: 'علبة محكمة جافة مبطنة بورق مطبخ.',
  ),
  ProduceStorageItem(
    id: 'cucumbers',
    nameEn: 'Cucumbers',
    nameAr: 'خيار',
    session: PrepGuideSession.atService,
    cutAhead: false,
    shelfDaysTextEn: '5-7 days whole',
    shelfDaysTextAr: '5-7 أيام سليم',
    washDryEn: 'Wash and wipe completely dry before putting back in the fridge.',
    washDryAr: 'اغسله ونشفه كويس جداً قبل ما يرجع التلاجة.',
    cutRuleEn: 'Keep whole until service or morning breakfast — pre-cut cucumbers turn watery fast.',
    cutRuleAr: 'يفضل سليم لحد وقت التقديم أو الفطار — الخيار المتقطع بيطرى وينزل مياهه بسرعة.',
    containerEn: 'Paper-towel-lined crisper box or wrapped loosely in dry paper towel.',
    containerAr: 'علبة درج التلاجة بورق مطبخ أو ملفوف في ورق مطبخ جاف.',
  ),
  ProduceStorageItem(
    id: 'tomatoes',
    nameEn: 'Cherry & regular tomatoes',
    nameAr: 'طماطم شيري وعادية',
    session: PrepGuideSession.atService,
    cutAhead: false,
    shelfDaysTextEn: '5-7 days',
    shelfDaysTextAr: '5-7 أيام',
    washDryEn: 'Wash cherry tomatoes right before plating (or dry thoroughly); store stems up.',
    washDryAr: 'اغسل الطماطم الشيري قبل التقديم (أو نشفها تماماً) واحفظ العادية على ناحية العنق.',
    cutRuleEn: 'Use cherry tomatoes whole for zero chopping; slice regular tomatoes at service only.',
    cutRuleAr: 'استخدم الطماطم الشيري سليمة من غير تقطيع؛ الطماطم العادية تتقطع وقت الأكل بس.',
    containerEn: 'Cool counter away from sun (move to fridge only once very ripe).',
    containerAr: 'على الرخامة بعيد عن الشمس (تروح التلاجة لو استوت زيادة بس).',
  ),
  ProduceStorageItem(
    id: 'radishes',
    nameEn: 'Radishes',
    nameAr: 'فجل',
    session: PrepGuideSession.friday,
    cutAhead: true,
    shelfDaysTextEn: '7-10 days fridge',
    shelfDaysTextAr: '7-10 أيام في التلاجة',
    washDryEn: 'Cut off leafy tops immediately (greens pull moisture out) and scrub clean.',
    washDryAr: 'اقطع الورق فوراً (عشان ميسحبش المياه) واغسله كويس.',
    cutRuleEn: 'Keep whole trimmed bulbs or halve them.',
    cutRuleAr: 'احفظه سليم متنظف أو أنصاص.',
    containerEn: 'Covered jar filled with cold water in the fridge for maximum crunch.',
    containerAr: 'برطمان بغطا فيه مياه باردة في التلاجة لأعلى قرمشة.',
  ),
  ProduceStorageItem(
    id: 'onions',
    nameEn: 'Red & yellow onions',
    nameAr: 'بصل أحمر وأبيض',
    session: PrepGuideSession.friday,
    cutAhead: false,
    shelfDaysTextEn: '2-3 weeks whole · 3-4 days sliced',
    shelfDaysTextAr: '2-3 أسابيع سليم · 3-4 أيام متقطع',
    washDryEn: 'Keep dry whole bulbs unwashed.',
    washDryAr: 'احفظ البصل السليم ناشف من غير غسيل.',
    cutRuleEn: 'Store whole until needed; quick-pickle sliced red onions for 21-day crunch.',
    cutRuleAr: 'يفضل سليم لحد الاستخدام؛ أو خلّل شرايح البصل الأحمر لتعيش 21 يوم.',
    containerEn: 'Cool dark airy basket whole; sealed glass jar if sliced (no plastic absorbency).',
    containerAr: 'سلة مهوية في مكان بارد ومظلم؛ وبرطمان زجاج محكم لو متقطع.',
  ),
  ProduceStorageItem(
    id: 'avocado',
    nameEn: 'Avocado',
    nameAr: 'أفوكادو',
    session: PrepGuideSession.atService,
    cutAhead: false,
    shelfDaysTextEn: '3-5 days ripe in fridge',
    shelfDaysTextAr: '3-5 أيام مستوي في التلاجة',
    washDryEn: 'Keep whole on the counter until it gives slightly to gentle pressure.',
    washDryAr: 'سيبه سليم على الرخامة لحد ما يطرى حاجة بسيطة بالضغط الخفيف.',
    cutRuleEn: 'Move whole ripe avocados to the fridge to pause ripening; slice at service only.',
    cutRuleAr: 'انقله التلاجة سليم أول ما يستوي عشان يوقف تسوية؛ ويتقطع وقت التقديم بس.',
    containerEn: 'Fridge crisper drawer once ripe.',
    containerAr: 'درج التلاجة أول ما يستوي.',
  ),
  ProduceStorageItem(
    id: 'garlic_ginger',
    nameEn: 'Garlic & fresh ginger',
    nameAr: 'ثوم وجنزبيل طازج',
    session: PrepGuideSession.friday,
    cutAhead: true,
    shelfDaysTextEn: '4 days max in oil (fridge) · 90 days frozen',
    shelfDaysTextAr: '4 أيام بحد أقصى في الزيت (تلاجة) · 90 يوم مجمّد',
    washDryEn: 'Peel garlic cloves and scrub/peel ginger dry.',
    washDryAr: 'قشّر الثوم ونظف الجنزبيل من غير بلل.',
    cutRuleEn: 'Mince/grate monthly into flat zip bags (score into squares) or silicone ice trays.',
    cutRuleAr: 'افرمه شهرياً في أكياس مفرودة (متقسمة مربعات) أو قوالب سيليكون للفريزر.',
    containerEn: 'Freezer for monthly stock; if mixed with oil in fridge, use within 4 days strictly.',
    containerAr: 'الفريزر للكمية الشهرية؛ ولو متخلط بزيت في التلاجة يُستخدم خلال 4 أيام بالكتير.',
  ),
  ProduceStorageItem(
    id: 'citrus',
    nameEn: 'Lemons & limes',
    nameAr: 'ليمون وليمون أخضر',
    session: PrepGuideSession.friday,
    cutAhead: false,
    shelfDaysTextEn: '2-3 weeks fridge · 90 days frozen juice',
    shelfDaysTextAr: '2-3 أسابيع تلاجة · 90 يوم عصير مجمّد',
    washDryEn: 'Rinse and dry well before zesting or juicing.',
    washDryAr: 'اغسله ونشفه كويس قبل البشر أو العصر.',
    cutRuleEn: 'Freeze squeezed juice in ice-cube trays for 1-cube at-thaw convenience.',
    cutRuleAr: 'جمّد العصير في مكعبات ثلج عشان تاخد مكعب جاهز وقت الفك.',
    containerEn: 'Sealed bag in crisper drawer whole; zip bag of frozen juice cubes in freezer.',
    containerAr: 'كيس مقفول في درج التلاجة سليم؛ ومكعبات العصير في كيس بالفريزر.',
  ),
];

const List<MarinadePlaybookItem> marinadePlaybook = [
  MarinadePlaybookItem(
    id: 'dry-rubs',
    titleEn: 'Dry spice rubs (batch every 60 days)',
    titleAr: 'البهارات والخلطات الجافة (تتحضر كل 60 يوم)',
    shelfEn: '60 days · Pantry',
    shelfAr: '60 يوم · دولاب المطبخ',
    location: 'pantry',
    summaryEn: 'Zero fridge or freezer space. Mix large jars once every two months and scoop straight onto proteins on buying days.',
    summaryAr: 'من غير ما تاخد مكان في التلاجة أو الفريزر. اخلط برطمانات كبيرة كل شهرين وخد منها مباشرة يوم تجهيز اللحوم.',
    examplesEn: 'Kebab spice, shawarma spice, tandoori dry mix, za\'atar, baharat 7-spice, tatbeela dry rub.',
    examplesAr: 'بهارات كباب، بهارات شاورما، خلطة تندوري جافة، زعتر، بهارات مشكلة، تتبيلة السمك الجافة.',
  ),
  MarinadePlaybookItem(
    id: 'frozen-pastes',
    titleEn: 'Freezable paste & oil marinades (monthly batch)',
    titleAr: 'تتبيلات المعجون والزيت القابلة للتجميد (دفعة شهرية)',
    shelfEn: '60-90 days · Freezer',
    shelfAr: '60-90 يوم · الفريزر',
    location: 'freezer',
    summaryEn: 'Blend large batches once a month and freeze flat in zip bags or silicone ice-cube trays. Pop out cubes whenever a protein buying wave arrives.',
    summaryAr: 'اضرب كميات كبيرة مرة في الشهر وجمّدها مفرودة في أكياس أو مكعبات سيليكون. اسحب منها على قد الاحتياج يوم شراء البروتين.',
    examplesEn: 'Peri-peri paste, bulgogi marinade, crying tiger marinade, chermoula base, brasa paste, compound butter coins.',
    examplesAr: 'معجون بيري بيري، تتبيلة بولجوجي، تتبيلة كراينج تايجر، شرمولة، تتبيلة براسا، زبدة الأعشاب.',
    warningEn: 'Keep lemon juice, lime juice, vinegar, and pomegranate juice OUT until thaw.',
    warningAr: 'ابعد عصير الليمون والخل وعصير الرمان وقت التجميد وضيفهم وقت الفك بس.',
  ),
  MarinadePlaybookItem(
    id: 'before-buying',
    titleEn: 'Make 1-2 days before buying day (fridge batch)',
    titleAr: 'التجهيز قبل يوم الشراء بـ 1-2 يوم (التلاجة)',
    shelfEn: 'Max 4 days (garlic/oil) · Fridge <=4 C',
    shelfAr: '4 أيام بحد أقصى (ثوم/زيت) · تلاجة <=4 م',
    location: 'fridge',
    summaryEn: 'Makes buying days fast and stress-free: prep sauces and marinades 1-2 nights before Red Meat, Chicken, or Seafood day.',
    summaryAr: 'بيخلّي يوم الشراء خفيف وسريع: جهّز التتبيلات قبل يوم اللحمة أو الفراخ أو السمك بليلة أو اتنين.',
    examplesEn: 'Yogurt-tandoori paste, red-pepper marinade, tahini-lemon, chimichurri base, garlic-yogurt.',
    examplesAr: 'تتبيلة تندوري بالزبادي، تتبيلة الفلفل الأحمر، طحينة بالليمون، قاعدة تشيميتشوري، زبادي بالثوم.',
    warningEn: 'Safety limit: any marinade with raw garlic in oil lasts MAX 4 days in the fridge (botulism risk — never leave at room temp).',
    warningAr: 'قاعدة أمان: أي تتبيلة فيها ثوم ني في زيت تعيش 4 أيام بحد أقصى في التلاجة (ممنوع تتساب بره التلاجة).',
  ),
  MarinadePlaybookItem(
    id: 'acid-at-thaw',
    titleEn: 'Yogurt & acid rule at bagging vs. thaw',
    titleAr: 'قاعدة الزبادي والحمضيات بين التكييس والفك',
    shelfEn: 'Add citrus at thaw',
    shelfAr: 'الحمضيات وقت الفك',
    location: 'freezer',
    summaryEn: 'Yogurt-based marinades freeze well on boneless chicken thighs when citrus is held back. Add citrus/vinegar only when moving the bag to the fridge to thaw.',
    summaryAr: 'تتبيلات الزبادي بتتجمد كويس مع أوراك الفراخ المخلية لما نأجل الحمضيات. ضيف الليمون أو الخل وقت نقل الكيس للتلاجة.',
    examplesEn: 'Shish tawook, joojeh kabab, pollo a la brasa, tandoori thighs, chermoula lamb chops.',
    examplesAr: 'شيش طاووق، جوجة كباب، بولو براسا، أوراك تندوري، ريش ضاني بالشرمولة.',
  ),
  MarinadePlaybookItem(
    id: 'ttc-thaw-limits',
    titleEn: 'Thaw wave & pregnancy-safety fridge limits',
    titleAr: 'موجة الفك وحدود الأمان في التلاجة',
    shelfEn: 'Seafood 1 d · Meat/Chicken 2 d · Braises 3 d',
    shelfAr: 'بحريات يوم · لحوم/فراخ يومين · مطبوخ 3 أيام',
    location: 'fridge',
    summaryEn: 'Rotate frozen bags slowly in the fridge according to protein safety rules so nothing loses texture or safety.',
    summaryAr: 'انقل الأكياس المجمّدة للتلاجة بالتدريج حسب نوع البروتين عشان الأكل يفضل آمن وطعمه ممتاز.',
    examplesEn: 'Seafood (sea bass, sea bream, tilapia, shrimp): night before only (1 d). Raw chicken/beef/lamb: max 2 d. Cooked braises & shakshouka base: up to 3 d.',
    examplesAr: 'المأكولات البحرية (قاروص، دنيس، بلطي، جمبري): ليلة قبلها بس (يوم واحد). الفراخ واللحمة النية: يومين بالكتير. اللحوم المطهية ببطء وقاعدة الشكشوكة: لحد 3 أيام.',
    warningEn: 'Never refreeze thawed raw seafood or raw meat.',
    warningAr: 'ممنوع إعادة تجميد اللحوم أو البحريات النية بعد فكها.',
  ),
];

/// Filters [produceStorageGuide] by session and search text (matches EN and AR).
List<ProduceStorageItem> filterProduceGuide({
  PrepGuideSession? session,
  String query = '',
}) {
  final q = query.trim().toLowerCase();
  return [
    for (final item in produceStorageGuide)
      if ((session == null || item.session == session) &&
          (q.isEmpty ||
              item.nameEn.toLowerCase().contains(q) ||
              item.nameAr.contains(q) ||
              item.washDryEn.toLowerCase().contains(q) ||
              item.washDryAr.contains(q) ||
              item.cutRuleEn.toLowerCase().contains(q) ||
              item.cutRuleAr.contains(q)))
        item,
  ];
}
