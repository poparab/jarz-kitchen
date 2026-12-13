// Arabic names of the cuisines (a dish's `tradition`) and of the dish tags shown on the dish page (R5-U9).
// A tradition that is not here shows nothing in Arabic rather than an English word; a tag that is not here is
// a technical tag (week-a, variant:..., assembly) and is hidden in Arabic.
const traditionAr = <String, String>{
  'American': 'أمريكي', 'Argentinian': 'أرجنتيني', 'Brazilian': 'برازيلي', 'Chilean': 'تشيلي', 'Chinese': 'صيني',
  'Colombian': 'كولومبي', 'Egyptian': 'مصري', 'French': 'فرنسي', 'Fusion': 'فيوجن', 'Generic': 'عام', 'Georgian': 'جورجي',
  'Greek': 'يوناني', 'Indian': 'هندي', 'Italian': 'إيطالي', 'Italian-American': 'إيطالي أمريكي', 'Japanese': 'ياباني',
  'Korean': 'كوري', 'Lebanese': 'لبناني', 'Levantine': 'شامي', 'Mediterranean': 'متوسطي', 'Mexican': 'مكسيكي',
  'Modern': 'عصري', 'Modern Levantine': 'شامي عصري', 'Modern Mediterranean': 'متوسطي عصري', 'Moroccan': 'مغربي',
  'North African': 'شمال أفريقي', 'Palestinian': 'فلسطيني', 'Persian': 'فارسي', 'Peruvian': 'بيروفي', 'Portuguese': 'برتغالي',
  'Spanish': 'إسباني', 'Syrian': 'سوري', 'Tex-Mex': 'تكس مكس', 'Thai': 'تايلاندي', 'Turkish': 'تركي', 'Vietnamese': 'فيتنامي',
};

const tagAr = <String, String>{
  'air-fryer': 'قلاية هوائية', 'argentinian': 'أرجنتيني', 'beef': 'لحمة بقري', 'breakfast': 'فطار', 'chef-s-night': 'ليلة الشيف',
  'chef_night': 'ليلة الشيف', 'chefs-night': 'ليلة الشيف', 'chicken': 'فراخ', 'dairy': 'ألبان', 'egyptian': 'مصري', 'fish': 'سمك',
  'freezer-dinner': 'عشا الفريزر', 'fri': 'الجمعة', 'grill': 'مشويات', 'home': 'في البيت', 'indian': 'هندي', 'japanese': 'ياباني',
  'kebab': 'كباب', 'korean': 'كوري', 'lamb': 'ضاني', 'lebanese': 'لبناني', 'mexican': 'مكسيكي', 'mon': 'الإثنين',
  'moroccan': 'مغربي', 'office': 'المكتب', 'oven': 'فرن', 'pan': 'مقلاة', 'persian': 'فارسي', 'peruvian': 'بيروفي',
  'portuguese': 'برتغالي', 'prep-night': 'ليلة التجهيز', 'sat': 'السبت', 'seafood': 'مأكولات بحرية', 'snack': 'سناك',
  'spanish': 'إسباني', 'sun': 'الأحد', 'thu': 'الخميس', 'tue': 'الثلاثاء', 'turkish': 'تركي', 'wed': 'الأربعاء',
  'shrimp': 'جمبري', 'steak': 'ستيك', 'soup': 'شوربة', 'spicy': 'حار', 'quick': 'سريع', 'batch': 'دفعة', 'bowl': 'طبق',
  'sauce': 'صوص', 'nuts': 'مكسرات', 'egg': 'بيض', 'thai': 'تايلاندي', 'burner': 'على النار', 'carb_day': 'يوم نشويات',
};

/// The tag chips to show: in Arabic only the tags with an Arabic name (no technical tags, no English words).
List<String> displayTags(List<String> tags, {required bool arabic}) =>
    arabic ? [for (final t in tags) if (tagAr.containsKey(t)) tagAr[t]!] : tags;

/// The cuisine name in the app language; null when Arabic has no name for it.
String? traditionIn(String? tradition, {required bool arabic}) =>
    tradition == null ? null : (arabic ? traditionAr[tradition] : tradition);
