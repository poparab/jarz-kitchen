# -*- coding: utf-8 -*-
"""Ingredient catalog for the Jarz Kitchen seed. Per-100 g values are USDA-typical (nutritionSource 'approx').
Bone-in items carry values per 100 g AS PURCHASED (edible-adjusted), see notes."""
import re

CATS = {'poultry', 'red_meat', 'seafood', 'dairy_eggs', 'produce', 'herbs', 'legumes', 'grains_carbs', 'nuts_seeds',
        'oils_fats', 'spices', 'condiments', 'bakery', 'drinks', 'other'}
CATALOG = []


def I(key, en, ar, cat, shop, unit, kcal, p, c, f, fib, kws, role=None, gpp=None, fin=False, flags=(),
      approved=True, notes=None, pantry=()):
    assert cat in CATS, (key, cat)
    CATALOG.append(dict(key=key, en=en, ar=ar, cat=cat, shop=shop, unit=unit, kcal=kcal, p=p, c=c, f=f, fib=fib,
                        kws=[k.lower() for k in kws], role=role, gpp=gpp, fin=fin, flags=list(flags),
                        approved=approved, notes=notes, pantry=list(pantry)))


G, B, CH, FS = 'grocery', 'butcher', 'chicken_shop', 'fish_shop'
# ---------------- poultry ----------------
I('chicken-thigh-bone-in-skin-on', 'Chicken thighs, bone-in skin-on', 'أوراك فراخ بالجلد والعظم', 'poultry', CH, 'g', 158, 12.5, 0, 11.5, 0,
  ['chicken thighs bone-in skin-on'], pantry=['Chicken thighs (bone-in, skin-on)'], notes='Values per 100 g as purchased (about 75% edible).')
I('chicken-thigh-bone-in', 'Chicken thighs with bone, skin removed', 'أوراك فراخ بالعظم بدون جلد', 'poultry', CH, 'g', 91, 14.8, 0, 3.1, 0,
  ['skinless bone-in thighs', 'bone-in thighs', 'chicken thighs bone-in', 'thighs, bone-in skinless'], notes='Values per 100 g as purchased (about 75% edible).')
I('chicken-thigh-boneless', 'Chicken thighs, boneless skinless', 'أوراك فراخ بدون عظم', 'poultry', CH, 'g', 121, 19.7, 0, 4.1, 0,
  ['boneless skinless thighs', 'boneless thighs', 'chicken thigh', 'chicken thighs', 'thighs'], pantry=['Chicken thighs (boneless, skinless)'])
I('chicken-breast', 'Chicken breast', 'صدور فراخ', 'poultry', CH, 'g', 120, 22.5, 0, 2.6, 0, ['chicken breast', 'chicken breasts', 'breast'], pantry=['Chicken breast'])
I('chicken-leg-quarter', 'Chicken leg quarters, skinless', 'أفخاذ فراخ بدون جلد', 'poultry', CH, 'g', 86, 14, 0, 2.9, 0,
  ['leg quarters', 'leg quarter'], notes='Values per 100 g as purchased (about 70% edible).')
I('whole-chicken', 'Whole chicken', 'فرخة كاملة', 'poultry', CH, 'g', 140, 13, 0, 9, 0, ['whole chicken'], pantry=['Whole chicken'], notes='Per 100 g as purchased.')
I('chicken-wings', 'Chicken wings', 'أجنحة فراخ', 'poultry', CH, 'g', 150, 13.5, 0, 10.5, 0, ['chicken wings', 'wings'], pantry=['Chicken wings'], notes='Per 100 g as purchased.')
I('roast-chicken-breast', 'Roast chicken breast (cooked, sliced)', 'صدور فراخ مشوية', 'poultry', CH, 'g', 165, 31, 0, 3.6, 0,
  ['roast chicken', 'cold chicken', 'roast chicken breast', 'sliced roast chicken', 'cooked chicken', 'poached chicken', 'shredded chicken'])
# ---------------- red meat ----------------
I('beef-mince', 'Beef mince (lean)', 'لحمة مفرومة', 'red_meat', B, 'g', 176, 20, 0, 10, 0, ['beef mince', 'tenderloin trimmings', 'trimmings mince', 'mince', 'ground beef'], pantry=['Beef mince (lean 90/10 or 85/15)'])
I('lamb-mince', 'Lamb mince', 'ضأن مفروم', 'red_meat', B, 'g', 250, 17, 0, 20, 0, ['lamb mince', 'ground lamb'], pantry=['Lamb mince'])
I('beef-short-ribs', 'Beef short ribs', 'ريش بقري', 'red_meat', B, 'g', 240, 14, 0, 20, 0, ['short ribs'], pantry=['Beef short ribs'], notes='Per 100 g as purchased.')
I('beef-brisket', 'Beef brisket', 'بريسكت', 'red_meat', B, 'g', 220, 18, 0, 16, 0, ['brisket'], pantry=['Beef brisket'])
I('lamb-shank', 'Lamb shank', 'موزة ضاني', 'red_meat', B, 'g', 120, 14, 0, 7, 0, ['lamb shank'], pantry=['Lamb shank'], notes='Per 100 g as purchased.')
I('lamb-chops', 'Lamb chops (bone-in)', 'ريش ضاني', 'red_meat', B, 'g', 100, 9.5, 0, 6, 0, ['lamb chops', 'lamb chop'], pantry=['Lamb chops'],
  notes='Per 100 g as purchased: about half the weight is bone and fat.')
I('beef-tenderloin', 'Beef tenderloin / steak', 'فيليه بقري', 'red_meat', B, 'g', 150, 21, 0, 7, 0, ['tenderloin', 'beef steak', 'ribeye', 'sirloin', 'steak'], pantry=['Beef steak (ribeye/sirloin/tenderloin)'])
I('beef-shoulder', 'Beef shoulder (kateef)', 'لحمة كتف', 'red_meat', B, 'g', 170, 20, 0, 9.5, 0, ['beef shoulder', 'chuck'])
I('veal', 'Veal', 'بتلو', 'red_meat', B, 'g', 150, 21, 0, 7, 0, ['veal'], pantry=['Veal'])
# ---------------- seafood ----------------
I('shrimp', 'Shrimp (peeled)', 'جمبري', 'seafood', FS, 'g', 85, 20, 0.2, 0.5, 0, ['shrimp', 'prawns', 'prawn'], pantry=['Shrimp (fresh or frozen)'])
I('shrimp-shell-on', 'Shrimp, shell-on', 'جمبري بقشره', 'seafood', FS, 'g', 60, 14, 0.1, 0.4, 0, ['shell-on shrimp'], notes='Per 100 g as purchased (about 70% edible).')
I('tilapia', 'Bolti (tilapia), whole', 'بلطي', 'seafood', FS, 'g', 50, 10, 0, 1, 0, ['bolti', 'tilapia'], pantry=['Bolti (tilapia)'], notes='Per 100 g as purchased whole (about 50% edible).')
I('tilapia-fillet', 'Tilapia fillet', 'فيليه بلطي', 'seafood', FS, 'g', 96, 20, 0, 1.7, 0, ['tilapia fillet'])
I('sea-bream', 'Sea bream (denis), whole', 'دنيس', 'seafood', FS, 'g', 60, 10, 0, 2, 0, ['sea bream', 'denis'], pantry=['Denis (sea bream)'],
  notes='Per 100 g as purchased whole, cleaned (about 50% edible). Low mercury.')
I('sea-bass', 'Sea bass (qaroos), whole', 'قاروص', 'seafood', FS, 'g', 55, 9.5, 0, 1.3, 0, ['sea bass'], pantry=['Sea bass (qaroos)'], notes='Per 100 g as purchased whole (about 50% edible). Low mercury.')
I('sea-bass-fillet', 'Sea bass fillet, skin-on', 'فيليه قاروص', 'seafood', FS, 'g', 105, 19, 0, 3, 0, ['sea bass fillet', 'sea bass fillets', 'white fish', 'fish cubes', 'fish fillet', 'white fish fillet'], notes='Low mercury.')
I('white-fish-fillet', 'White fish fillet (sea bass or tilapia)', 'فيليه قاروص أو بلطي', 'seafood', FS, 'g', 100, 19, 0, 2, 0, [])
I('calamari', 'Calamari', 'كاليماري', 'seafood', FS, 'g', 92, 15.6, 3.1, 1.4, 0, ['calamari'], pantry=['Calamari'])
I('octopus', 'Octopus', 'أخطبوط', 'seafood', FS, 'g', 82, 15, 2.2, 1, 0, ['octopus'], pantry=['Octopus'])
I('crab-meat', 'Crab meat (cooked, picked)', 'كابوريا', 'seafood', FS, 'g', 87, 18, 0, 1.1, 0, ['crab meat', 'crab'], pantry=['Crab meat'])
I('fish-sauce', 'Fish sauce', 'صوص سمك', 'condiments', G, 'ml', 35, 5, 3.6, 0, 0, ['fish sauce'], pantry=['Fish sauce (Asian)'])
I('anchovies', 'Canned anchovies (minimum use)', 'أنشوجة معلبة', 'seafood', G, 'g', 210, 29, 0, 10, 0, ['anchovies', 'anchovy'], pantry=['Canned anchovies (minimum use)'], notes='He dislikes the flavor; dissolve in sauces only.')
I('fish-bones', 'Fish bones or head (for stock)', 'عضم أو راس سمك', 'seafood', FS, 'g', None, None, None, None, None, ['fish bones', 'fish head', 'fish bones or a head'])
# ---------------- dairy & eggs ----------------
I('egg', 'Eggs (large)', 'بيض', 'dairy_eggs', G, 'pc', 143, 12.6, 0.7, 9.5, 0, ['eggs', 'egg', 'egg yolks', 'yolks'], pantry=['Eggs (large)'], gpp=50)
I('greek-yogurt', 'Greek yogurt (full-fat)', 'زبادي يوناني', 'dairy_eggs', G, 'g', 97, 9, 3.9, 5, 0, ['greek yogurt', 'strained yogurt', 'yogurt'], pantry=['Greek yogurt (full-fat)'])
I('plain-yogurt', 'Plain yogurt (zabadi)', 'زبادي', 'dairy_eggs', G, 'g', 61, 3.5, 4.7, 3.3, 0, ['plain yogurt', 'zabadi'])
I('labneh', 'Labneh', 'لبنة', 'dairy_eggs', G, 'g', 155, 6, 4, 13, 0, ['labneh'], pantry=['Labneh'])
I('domiati', 'Domiati cheese (pasteurized)', 'جبنة دمياطي', 'dairy_eggs', G, 'g', 260, 14, 2, 21, 0, ['domiati'], pantry=['Domiati cheese'], fin=True)
I('feta', 'Feta cheese (pasteurized)', 'جبنة فيتا', 'dairy_eggs', G, 'g', 264, 14, 4, 21, 0, ['feta'], pantry=['Feta cheese'], fin=True)
I('mozzarella', 'Fresh mozzarella', 'موزاريلا', 'dairy_eggs', G, 'g', 254, 18, 2.2, 19.8, 0, ['mozzarella'], pantry=['Fresh mozzarella'], fin=True)
I('halloumi', 'Halloumi', 'حلومي', 'dairy_eggs', G, 'g', 321, 22, 2.2, 25, 0, ['halloumi'], pantry=['Halloumi (good quality)'], fin=True)
I('parmesan', 'Parmesan (aged)', 'بارميزان', 'dairy_eggs', G, 'g', 431, 38, 4, 29, 0, ['parmesan'], pantry=['Parmesan (aged, real)'], fin=True)
I('cheddar', 'Cheddar', 'شيدر', 'dairy_eggs', G, 'g', 403, 25, 1.3, 33, 0, ['cheddar'], pantry=['Cheddar'], fin=True)
I('cream-cheese', 'Cream cheese', 'جبنة كريمي', 'dairy_eggs', G, 'g', 342, 6, 4, 34, 0, ['cream cheese'], pantry=['Cream cheese'], fin=True)
I('heavy-cream', 'Heavy cream', 'كريمة طبخ', 'dairy_eggs', G, 'g', 340, 2, 3, 36, 0, ['heavy cream', 'cream'], pantry=['Heavy cream'], fin=True)
I('butter', 'Butter (unsalted)', 'زبدة', 'dairy_eggs', G, 'g', 717, 0.9, 0.1, 81, 0, ['butter'], pantry=['Butter (unsalted)'], fin=True)
I('ghee', 'Ghee / samna baladi', 'سمنة بلدي', 'dairy_eggs', G, 'g', 900, 0, 0, 100, 0, ['ghee', 'samna'], pantry=['Ghee / samna baladi'], fin=True)
I('milk-low-fat', 'Milk (low-fat)', 'لبن قليل الدسم', 'dairy_eggs', G, 'ml', 42, 3.4, 5, 1, 0, ['low-fat milk', 'milk'], pantry=['Milk (low-fat)'])
I('sugar-free-ice-cream', 'Sugar-free ice cream', 'آيس كريم بدون سكر', 'dairy_eggs', G, 'g', 110, 3, 14, 4, 1, ['sugar-free ice cream'], pantry=['Sugar-free ice cream'], notes='Approx; check the tub.')
# ---------------- produce ----------------
I('cucumber', 'Cucumber', 'خيار', 'produce', G, 'g', 15, 0.7, 3.6, 0.1, 0.5, ['cucumber', 'cucumbers'], pantry=['Cucumber'], gpp=200)
I('tomato', 'Tomato', 'طماطم', 'produce', G, 'g', 18, 0.9, 3.9, 0.2, 1.2, ['tomato', 'tomatoes', 'grated tomato'], pantry=['Tomato'], gpp=120)
I('red-onion', 'Red onion', 'بصل أحمر', 'produce', G, 'g', 40, 1.1, 9.3, 0.1, 1.7, ['red onion', 'red onions'], pantry=['Red onion'], gpp=150)
I('onion', 'White / yellow onion', 'بصل', 'produce', G, 'g', 40, 1.1, 9.3, 0.1, 1.7, ['white onions', 'white onion', 'yellow onion', 'onion', 'onions', 'grated onion', 'onion juice'], pantry=['White/yellow onion'], gpp=150)
I('green-onion', 'Green onion / scallion (unavailable)', 'بصل أخضر', 'produce', G, 'g', 32, 1.8, 7.3, 0.2, 2.6, ['green onion', 'scallion', 'scallions', 'spring onion'],
  pantry=['Green onion / scallion'], approved=False, flags=['unavailable'], notes='Not available locally; use chives or red onion.')
I('garlic', 'Garlic', 'ثوم', 'produce', G, 'g', 149, 6.4, 33, 0.5, 2.1, ['garlic'], pantry=['Garlic'], gpp=4)
I('ginger', 'Ginger (fresh)', 'جنزبيل', 'produce', G, 'g', 80, 1.8, 18, 0.8, 2, ['fresh ginger', 'ginger'], pantry=['Ginger (fresh root)'])
I('lemon', 'Lemon', 'ليمون', 'produce', G, 'g', 29, 1.1, 9.3, 0.3, 2.8, ['lemon', 'lemons', 'lemon wedges', 'lemon, sliced', 'lemon zest', 'zest'], pantry=['Lemons'], gpp=100)
I('lime', 'Lime', 'ليمون أخضر', 'produce', G, 'g', 30, 0.7, 10.5, 0.2, 2.8, ['lime', 'limes'], pantry=['Limes'], gpp=70)
I('lemon-juice', 'Lemon juice', 'عصير ليمون', 'produce', G, 'g', 22, 0.4, 6.9, 0.2, 0.3, ['lemon juice'])
I('lime-juice', 'Lime juice', 'عصير ليمون أخضر', 'produce', G, 'g', 25, 0.4, 8.4, 0.1, 0.4, ['lime juice'])
I('eggplant', 'Eggplant', 'باذنجان', 'produce', G, 'g', 25, 1, 6, 0.2, 3, ['eggplant'], pantry=['Eggplant'], gpp=300)
I('zucchini', 'Zucchini (koosa)', 'كوسة', 'produce', G, 'g', 17, 1.2, 3.1, 0.3, 1, ['zucchini', 'koosa'], pantry=['Zucchini (koosa)'], gpp=200)
I('bell-pepper', 'Bell pepper', 'فلفل رومي', 'produce', G, 'g', 26, 1, 6, 0.3, 2, ['bell peppers', 'bell pepper', 'green peppers', 'green pepper', 'green bell pepper', 'red bell pepper', 'mixed bell peppers', 'peppers'], pantry=['Bell peppers'], gpp=150)
I('long-green-pepper', 'Long green pepper', 'فلفل أخضر طويل', 'produce', G, 'g', 20, 0.9, 4.6, 0.2, 1.7, ['long green peppers', 'long green pepper'], gpp=40)
I('red-chili', 'Red chili (shatta)', 'شطة حمراء', 'produce', G, 'g', 40, 2, 9, 0.4, 1.5, ['red chili', 'red chilies', 'shatta', 'chili peppers', 'whole red chilies'], pantry=['Chili peppers (shatta)'], gpp=10)
I('green-chili', 'Green chili', 'فلفل أخضر حار', 'produce', G, 'g', 40, 2, 9, 0.4, 1.5, ['green chili', 'green chilies', 'chili', 'chilies'], gpp=10)
I('cauliflower', 'Cauliflower', 'قرنبيط', 'produce', G, 'g', 25, 1.9, 5, 0.3, 2, ['cauliflower'], pantry=['Cauliflower'])
I('carrot', 'Carrots', 'جزر', 'produce', G, 'g', 41, 0.9, 9.6, 0.2, 2.8, ['carrots', 'carrot'], pantry=['Carrots'], gpp=70)
I('romaine', 'Romaine lettuce', 'خس رومين', 'produce', G, 'g', 17, 1.2, 3.3, 0.3, 2.1, ['romaine'], pantry=['Romaine lettuce'], gpp=300)
I('arugula', 'Arugula / watercress (gargir)', 'جرجير', 'produce', G, 'g', 25, 2.6, 3.7, 0.7, 1.6, ['arugula', 'gargir', 'watercress'], pantry=['Arugula / watercress (gargir)'])
I('mixed-greens', 'Mixed salad leaves', 'سلطة ورقية', 'produce', G, 'g', 20, 1.5, 3.5, 0.3, 1.5, ['mixed salad leaves', 'salad leaves', 'mixed greens', 'greens'], pantry=['Mixed salad leaves'])
I('molokhia', 'Molokhia (excluded: her)', 'ملوخية', 'produce', G, 'g', 40, 4, 6, 0.5, 3, ['molokhia', 'mulukhiyah'], pantry=['Molokhia (fresh/frozen)'], flags=['her_excluded'])
I('okra', 'Okra (excluded: her)', 'بامية', 'produce', G, 'g', 33, 1.9, 7.5, 0.2, 3.2, ['okra', 'bamya'], pantry=['Okra (bamya)'], flags=['her_excluded'])
I('spinach', 'Spinach', 'سبانخ', 'produce', G, 'g', 23, 2.9, 3.6, 0.4, 2.2, ['spinach'], pantry=['Spinach'])
I('green-beans', 'Green beans (fasolia)', 'فاصوليا خضراء', 'produce', G, 'g', 31, 1.8, 7, 0.2, 2.7, ['green beans'], pantry=['Green beans (fasolia khadra)'])
I('mushrooms', 'Mushrooms (excluded: her)', 'مشروم', 'produce', G, 'g', 22, 3.1, 3.3, 0.3, 1, ['mushrooms', 'mushroom', 'cremini'], pantry=['Mushrooms (button/cremini)'], flags=['her_excluded'])
I('portobello', 'Portobello mushrooms (excluded: her)', 'مشروم بورتوبيللو', 'produce', G, 'g', 22, 2.1, 3.9, 0.2, 1.5, ['portobello'], pantry=['Portobello mushrooms'], flags=['her_excluded'])
I('avocado', 'Avocado', 'أفوكادو', 'produce', G, 'g', 160, 2, 8.5, 14.7, 6.7, ['avocado'], pantry=['Avocado (when ripe)'], gpp=150)
I('pomegranate-seeds', 'Pomegranate seeds', 'حب رمان', 'produce', G, 'g', 83, 1.7, 18.7, 1.2, 4, ['pomegranate seeds', 'pomegranate'], pantry=['Pomegranate seeds (seasonal)'])
I('blueberries', 'Blueberries', 'توت أزرق', 'produce', G, 'g', 57, 0.7, 14.5, 0.3, 2.4, ['blueberries'], pantry=['Blueberries (imported)'])
I('guava', 'Guava', 'جوافة', 'produce', G, 'g', 68, 2.6, 14, 1, 5.4, ['guava', 'fruit', 'guava or pear'], pantry=['Guava (seasonal)'], gpp=100)
I('green-apple', 'Green apple', 'تفاح أخضر', 'produce', G, 'g', 52, 0.3, 13.8, 0.2, 2.4, ['green apples', 'apple'], pantry=['Green apples'], gpp=180)
I('pear', 'Pear', 'كمثرى', 'produce', G, 'g', 57, 0.4, 15, 0.1, 3.1, ['pear', 'pears', 'grated pear'], pantry=['Pears'], gpp=170)
I('potato', 'Potatoes', 'بطاطس', 'produce', G, 'g', 77, 2, 17, 0.1, 2.2, ['potatoes', 'potato'], pantry=['Potatoes'], gpp=150)
I('sweet-potato', 'Sweet potatoes', 'بطاطا', 'produce', G, 'g', 86, 1.6, 20, 0.1, 3, ['sweet potatoes', 'sweet potato'], pantry=['Sweet potatoes'], gpp=200)
I('radish', 'Radish', 'فجل', 'produce', G, 'g', 16, 0.7, 3.4, 0.1, 1.6, ['radish'], pantry=['Radish (seasonal)'])
I('canned-tomatoes', 'Canned whole tomatoes', 'طماطم معلبة', 'produce', G, 'g', 21, 1, 4.7, 0.2, 1.9, ['canned tomatoes', 'canned whole tomatoes', 'canned'], pantry=['Canned whole tomatoes (good brand)'])
I('tomato-paste', 'Tomato paste', 'معجون طماطم', 'condiments', G, 'g', 82, 4.3, 19, 0.5, 4.1, ['tomato paste'], pantry=['Tomato paste'])
I('olives-green', 'Green olives', 'زيتون أخضر', 'condiments', G, 'g', 115, 0.8, 6, 10.7, 3.2, ['green olives', 'olives'], pantry=['Green olives'], gpp=4)
I('olives-black', 'Black olives', 'زيتون أسود', 'condiments', G, 'g', 115, 0.8, 6, 10.7, 3.2, ['black olives'], pantry=['Black olives'], gpp=4)
I('olives-kalamata', 'Kalamata olives', 'زيتون كالاماتا', 'condiments', G, 'g', 115, 0.8, 6, 10.7, 3.2, ['kalamata olives', 'kalamata'], pantry=['Kalamata olives'], gpp=5)
I('capers', 'Capers (unavailable)', 'كابريس', 'condiments', G, 'g', 23, 2.4, 4.9, 0.9, 3.2, ['capers'], pantry=['Capers'], approved=False, flags=['unavailable'], notes='Not available locally.')
I('sun-dried-tomatoes', 'Sun-dried tomatoes (in oil)', 'طماطم مجففة', 'condiments', G, 'g', 213, 5, 24, 14, 6, ['sun-dried tomatoes', 'sun-dried tomato'], pantry=['Sun-dried tomatoes (in oil)'])
I('coconut-milk', 'Coconut milk (full-fat)', 'لبن جوز الهند', 'condiments', G, 'ml', 197, 2, 2.8, 21, 0, ['coconut milk'], pantry=['Coconut milk (full-fat)'])
I('preserved-lemon', 'Preserved lemon', 'ليمون مخلل', 'condiments', G, 'g', 15, 0.5, 4, 0.2, 1.5, ['preserved lemon rind', 'preserved lemon'], pantry=['Preserved lemon'], notes='Salty; DIY recommended.')
I('pickles', 'Pickled cucumbers', 'خيار مخلل', 'condiments', G, 'g', 11, 0.3, 2.3, 0.2, 1, ['pickles', 'pickled cucumbers', 'pickle'])
# ---------------- herbs ----------------
I('parsley', 'Parsley (flat-leaf)', 'بقدونس', 'herbs', G, 'g', 36, 3, 6.3, 0.8, 3.3, ['parsley'], pantry=['Parsley (flat-leaf)'])
I('cilantro', 'Cilantro (kosbara)', 'كزبرة خضراء', 'herbs', G, 'g', 23, 2.1, 3.7, 0.5, 2.8, ['cilantro', 'coriander leaves'], pantry=['Cilantro (kosbara)'])
I('mint', 'Mint', 'نعناع', 'herbs', G, 'g', 70, 3.8, 15, 0.9, 8, ['mint'], pantry=['Mint'])
I('dill', 'Dill (shabat)', 'شبت', 'herbs', G, 'g', 43, 3.5, 7, 1.1, 2.1, ['dill'], pantry=['Dill (shabat)'])
I('basil', 'Basil (sweet)', 'ريحان', 'herbs', G, 'g', 23, 3.2, 2.7, 0.6, 1.6, ['basil'], pantry=['Basil (sweet)'])
I('rosemary', 'Rosemary', 'روزماري', 'herbs', G, 'g', 131, 3.3, 21, 5.9, 14, ['rosemary'], pantry=['Rosemary'])
I('thyme', 'Thyme (fresh)', 'زعتر أخضر', 'herbs', G, 'g', 101, 5.6, 24, 1.7, 14, ['thyme'], pantry=['Thyme (fresh)'])
I('oregano-fresh', 'Oregano (fresh)', 'أوريجانو طازج', 'herbs', G, 'g', 70, 2, 15, 1, 5, ['fresh oregano', 'oregano (fresh)'], pantry=['Oregano (fresh)'])
I('chives', 'Chives', 'ثوم معمر', 'herbs', G, 'g', 30, 3.3, 4.4, 0.7, 2.5, ['chives'], pantry=['Chives'])
# ---------------- spices ----------------
I('bay-leaves', 'Bay leaves', 'ورق لورا', 'spices', G, 'pc', 313, 7.6, 75, 8.4, 26, ['bay leaves', 'bay leaf'], pantry=['Bay leaves'], gpp=0.3)
I('salt', 'Salt', 'ملح', 'spices', G, 'g', 0, 0, 0, 0, 0, ['salt', 'flaky salt'], role='CORE')
I('black-pepper', 'Black pepper', 'فلفل أسود', 'spices', G, 'g', 251, 10, 64, 3.3, 25, ['black pepper', 'pepper'], role='CORE')
I('cumin', 'Cumin (ground)', 'كمون', 'spices', G, 'g', 375, 18, 44, 22, 10.5, ['cumin', 'toasted cumin', 'cumin seeds'], role='CORE')
I('sweet-paprika', 'Sweet paprika', 'بابريكا حلوة', 'spices', G, 'g', 282, 14, 54, 13, 35, ['sweet paprika', 'paprika'], role='CORE')
I('smoked-paprika', 'Smoked paprika', 'بابريكا مدخنة', 'spices', G, 'g', 282, 14, 54, 13, 35, ['smoked paprika'])
I('cinnamon', 'Cinnamon', 'قرفة', 'spices', G, 'g', 247, 4, 81, 1.2, 53, ['cinnamon'], role='CORE', gpp=3)
I('red-pepper-flakes', 'Red pepper flakes (pul biber / dried shatta)', 'شطة مجروشة', 'spices', G, 'g', 318, 12, 57, 17, 28, ['red pepper flakes', 'pul biber', 'chili flakes', 'pepper flakes', 'dried shatta', 'gochugaru'], role='CORE')
I('turmeric', 'Turmeric', 'كركم', 'spices', G, 'g', 312, 10, 67, 3.3, 22, ['turmeric'], role='CORE')
I('sumac', 'Sumac', 'سماق', 'spices', G, 'g', 250, 5, 60, 5, 20, ['sumac'])
I('coriander-ground', 'Coriander (ground)', 'كزبرة ناشفة', 'spices', G, 'g', 298, 12, 55, 18, 42, ['coriander', 'ground coriander'])
I('cardamom', 'Cardamom', 'حبهان', 'spices', G, 'g', 311, 11, 68, 7, 28, ['cardamom'])
I('cloves', 'Cloves', 'قرنفل', 'spices', G, 'g', 274, 6, 66, 13, 34, ['cloves'])
I('fennel-seeds', 'Fennel seeds', 'شمر', 'spices', G, 'g', 345, 16, 52, 15, 40, ['fennel seeds', 'fennel'])
I('cayenne', 'Cayenne', 'فلفل كايين', 'spices', G, 'g', 318, 12, 57, 17, 28, ['cayenne'])
I('ground-ginger', 'Ground ginger', 'جنزبيل مطحون', 'spices', G, 'g', 335, 9, 72, 4, 14, ['ground ginger'])
I('star-anise', 'Star anise', 'يانسون نجمي', 'spices', G, 'g', 337, 18, 50, 16, 15, ['star anise'])
I('nutmeg', 'Nutmeg', 'جوزة الطيب', 'spices', G, 'g', 525, 6, 49, 36, 21, ['nutmeg'])
I('white-pepper', 'White pepper', 'فلفل أبيض', 'spices', G, 'g', 296, 10, 69, 2.1, 26, ['white pepper'])
I('caraway', 'Caraway seeds', 'كراوية', 'spices', G, 'g', 333, 20, 50, 15, 38, ['caraway'])
I('mahleb', 'Mahleb', 'محلب', 'spices', G, 'g', 330, 10, 60, 8, 10, ['mahleb'])
I('saffron', 'Saffron', 'زعفران', 'spices', G, 'g', 310, 11, 65, 6, 4, ['saffron'], pantry=['Saffron (small pinch)'])
I('dried-oregano', 'Dried oregano', 'أوريجانو مجفف', 'spices', G, 'g', 265, 9, 69, 4.3, 42.5, ['dried oregano', 'oregano'], pantry=['Dried oregano'])
I('dried-chili', 'Dried red chili', 'فلفل أحمر مجفف', 'spices', G, 'pc', 318, 12, 57, 17, 28, ['dried chilis', 'dried chili', 'dried chilies'], gpp=3)
I('sichuan-pepper', 'Sichuan pepper', 'فلفل سيشوان', 'spices', G, 'g', 251, 10, 64, 3.3, 25, ['sichuan pepper'])
I('zaatar', "Za'atar (DIY blend)", 'زعتر', 'spices', G, 'g', 280, 10, 40, 12, 25, ["za'atar", 'zaatar'])
I('baharat', 'Baharat 7-spice (DIY blend)', 'بهارات مشكلة', 'spices', G, 'g', 280, 10, 55, 10, 28, ['baharat'])
I('shawarma-spice', 'Shawarma spice (DIY blend)', 'بهارات شاورما', 'spices', G, 'g', 285, 12, 52, 12, 30, ['shawarma spice'])
I('five-spice', 'Chinese 5-spice (DIY blend)', 'خمس بهارات صينية', 'spices', G, 'g', 300, 10, 55, 10, 30, ['5-spice', 'five-spice', 'five spice'])
I('curry-blend', 'Simplified curry blend (DIY)', 'بهارات كاري', 'spices', G, 'g', 325, 13, 58, 14, 33, ['curry blend', 'curry powder'])
I('vanilla', 'Vanilla extract (pure)', 'فانيليا', 'condiments', G, 'ml', 288, 0.1, 12.7, 0.1, 0, ['vanilla'], pantry=['Vanilla extract (pure, not imitation)'])
# ---------------- oils / nuts ----------------
I('olive-oil', 'Olive oil (extra virgin / light)', 'زيت زيتون', 'oils_fats', G, 'g', 884, 0, 0, 100, 0, ['light olive oil', 'extra virgin olive oil', 'olive oil', 'oil'], pantry=['Regular / light olive oil'], fin=True, role='CORE')
I('sesame-oil', 'Toasted sesame oil', 'زيت سمسم', 'oils_fats', G, 'g', 884, 0, 0, 100, 0, ['toasted sesame oil', 'sesame oil'], pantry=['Toasted sesame oil'], fin=True)
I('avocado-oil', 'Avocado oil', 'زيت أفوكادو', 'oils_fats', G, 'g', 884, 0, 0, 100, 0, ['avocado oil'], pantry=['Avocado oil'], fin=True)
I('coconut-oil', 'Coconut oil', 'زيت جوز الهند', 'oils_fats', G, 'g', 862, 0, 0, 100, 0, ['coconut oil'], pantry=['Coconut oil'], fin=True)
I('walnuts', 'Walnuts', 'عين جمل', 'nuts_seeds', G, 'g', 654, 15, 14, 65, 6.7, ['walnuts', 'walnut'], pantry=['Walnuts'], fin=True)
I('pistachios', 'Pistachios', 'فستق', 'nuts_seeds', G, 'g', 560, 20, 28, 45, 10, ['pistachios', 'pistachio'], pantry=['Pistachios (shelled)'], fin=True)
I('cashews', 'Cashews', 'كاجو', 'nuts_seeds', G, 'g', 553, 18, 30, 44, 3.3, ['cashews'], pantry=['Cashews (raw)'], fin=True)
I('hazelnuts', 'Hazelnuts', 'بندق', 'nuts_seeds', G, 'g', 628, 15, 17, 61, 10, ['hazelnuts'], pantry=['Hazelnuts'], fin=True)
I('pine-nuts', 'Pine nuts', 'صنوبر', 'nuts_seeds', G, 'g', 673, 14, 13, 68, 3.7, ['pine nuts'], pantry=['Pine nuts (snoubar)'], fin=True)
I('almonds', 'Almonds', 'لوز', 'nuts_seeds', G, 'g', 579, 21, 22, 50, 12.5, ['almonds', 'almond'], pantry=['Almonds (raw whole)'], fin=True)
I('sesame-seeds', 'Sesame seeds (white)', 'سمسم', 'nuts_seeds', G, 'g', 573, 18, 23, 50, 12, ['sesame seeds', 'sesame'], pantry=['Sesame seeds (white)'], fin=True)
I('sesame-seeds-black', 'Sesame seeds (black)', 'سمسم أسود', 'nuts_seeds', G, 'g', 573, 18, 23, 50, 12, ['black sesame'], pantry=['Sesame seeds (black)'], fin=True)
I('pumpkin-seeds', 'Pumpkin seeds (pepitas)', 'لب قرع', 'nuts_seeds', G, 'g', 559, 30, 11, 49, 6, ['pumpkin seeds', 'pepitas'], pantry=['Pumpkin seeds (pepitas)'], fin=True)
I('sunflower-seeds', 'Sunflower seeds', 'لب عباد الشمس', 'nuts_seeds', G, 'g', 584, 21, 20, 51, 8.6, ['sunflower seeds'], pantry=['Sunflower seeds'], fin=True)
I('chia', 'Chia seeds (cautious try)', 'بذور الشيا', 'nuts_seeds', G, 'g', 486, 17, 42, 31, 34, ['chia'], pantry=['Chia seeds (CAUTIOUS TRY)'], fin=True, notes='Start small; stop at any reaction.')
I('flax', 'Flax seeds, ground (cautious try)', 'كتان مطحون', 'nuts_seeds', G, 'g', 534, 18, 29, 42, 27, ['flax', 'flax seeds'], pantry=['Flax seeds, ground (CAUTIOUS TRY)'], fin=True, notes='Start small; stop at any reaction.')
I('almond-flour', 'Almond flour', 'دقيق لوز', 'nuts_seeds', G, 'g', 590, 21, 21, 52, 10, ['almond flour'], pantry=['Almond flour'])
I('coconut-flour', 'Coconut flour', 'دقيق جوز الهند', 'nuts_seeds', G, 'g', 400, 17, 60, 13, 39, ['coconut flour'], pantry=['Coconut flour'])
I('tahini', 'Tahini', 'طحينة', 'condiments', G, 'g', 595, 17, 21, 54, 9, ['tahini'], pantry=['Tahini (pure, no additives)'], fin=True, role='CORE')
# ---------------- legumes / grains ----------------
I('fava-dry', 'Fava beans (dry, for ful)', 'فول ناشف', 'legumes', G, 'g', 341, 26, 58, 1.5, 25, ['fava beans', 'dry fava', 'fava'], pantry=['Fava beans (dry, for ful)'])
I('lentils-brown', 'Brown lentils', 'عدس بجبة', 'legumes', G, 'g', 353, 26, 60, 1, 31, ['brown lentils'], pantry=['Brown lentils'])
I('lentils-red', 'Red lentils', 'عدس أصفر', 'legumes', G, 'g', 358, 24, 63, 2, 11, ['red lentils', 'lentils'], pantry=['Red lentils'])
I('chickpeas-dry', 'Chickpeas (dry)', 'حمص ناشف', 'legumes', G, 'g', 378, 20, 63, 6, 12, ['dry chickpeas', 'chickpeas (dry)'], pantry=['Chickpeas (dry)'])
I('chickpeas-cooked', 'Chickpeas (cooked)', 'حمص مسلوق', 'legumes', G, 'g', 164, 8.9, 27, 2.6, 7.6, ['chickpeas', 'cooked chickpeas'])
I('white-beans', 'White beans / cannellini', 'فاصوليا بيضاء', 'legumes', G, 'g', 139, 9.7, 25, 0.4, 6.3, ['white beans', 'cannellini'], pantry=['White beans / cannellini'], notes='Values for cooked beans.')
I('black-beans', 'Black beans', 'فاصوليا سوداء', 'legumes', G, 'g', 132, 8.9, 24, 0.5, 8.7, ['black beans'], pantry=['Black beans (dry)'], notes='Values for cooked beans.')
I('kidney-beans', 'Kidney beans', 'فاصوليا حمراء', 'legumes', G, 'g', 127, 8.7, 23, 0.5, 6.4, ['kidney beans'], pantry=['Kidney beans'], notes='Values for cooked beans.')
I('ful-cooked', 'Ful medames (cooked)', 'فول مدمس', 'legumes', G, 'g', 110, 7.6, 19, 0.4, 5.4, ['ful', 'ful medames'])
I('hummus', 'Hummus', 'حمص بطحينة', 'legumes', G, 'g', 166, 8, 14, 10, 6, ['hummus'])
I('basmati-rice', 'Basmati rice (raw)', 'أرز بسمتي', 'grains_carbs', G, 'g', 360, 7, 79, 0.6, 1.3, ['basmati rice', 'basmati', 'rice'], pantry=['Basmati rice'])
I('basmati-cooked', 'Basmati rice (cooked)', 'أرز بسمتي مطبوخ', 'grains_carbs', G, 'g', 130, 2.7, 28, 0.3, 0.4, ['cooked basmati'])
# ---------------- condiments / sweeteners ----------------
I('soy-sauce', 'Soy sauce (light)', 'صويا صوص', 'condiments', G, 'g', 53, 8, 4.9, 0.6, 0.8, ['soy sauce', 'soy sauce (light)'], pantry=['Soy sauce (light)'], notes='Refined wheat; fine for both.')
I('soy-sauce-dark', 'Soy sauce (dark)', 'صويا صوص غامق', 'condiments', G, 'g', 60, 6, 10, 0, 0.8, ['dark soy'], pantry=['Soy sauce (dark)'])
I('rice-vinegar', 'Rice vinegar', 'خل أرز', 'condiments', G, 'g', 18, 0, 0.4, 0, 0, ['rice vinegar'], pantry=['Rice vinegar'])
I('pomegranate-molasses', 'Pomegranate molasses', 'دبس رمان', 'condiments', G, 'g', 268, 0.5, 66, 0.1, 0, ['pomegranate molasses', 'pom molasses'], pantry=['Pomegranate molasses'])
I('dijon', 'Dijon mustard', 'مسطردة ديجون', 'condiments', G, 'g', 66, 4, 5.8, 3.3, 0, ['dijon', 'mustard'], pantry=['Dijon mustard'])
I('mustard-wholegrain', 'Whole-grain mustard', 'مسطردة حبوب', 'condiments', G, 'g', 120, 6, 10, 6, 0, ['whole-grain mustard'], pantry=['Whole-grain mustard'])
I('worcestershire', 'Worcestershire sauce', 'صوص ورسترشاير', 'condiments', G, 'g', 78, 0, 19, 0, 0, ['worcestershire'], pantry=['Worcestershire sauce'])
I('balsamic', 'Balsamic vinegar', 'خل بلسميك', 'condiments', G, 'g', 88, 0.5, 17, 0, 0, ['balsamic'], pantry=['Balsamic vinegar'])
I('apple-cider-vinegar', 'Apple cider vinegar', 'خل تفاح', 'condiments', G, 'g', 21, 0, 0.9, 0, 0, ['apple cider vinegar', 'acv', 'vinegar'], pantry=['Apple cider vinegar'])
I('harissa', 'Harissa paste', 'هريسة', 'condiments', G, 'g', 100, 3, 8, 6, 3, ['harissa'], pantry=['Harissa paste'])
I('sriracha', 'Sriracha', 'سريراتشا', 'condiments', G, 'g', 93, 2, 19, 1, 1, ['sriracha'], pantry=['Sriracha'])
I('honey', 'Honey (raw)', 'عسل نحل', 'condiments', G, 'g', 304, 0.3, 82, 0, 0.2, ['honey'], pantry=['Raw honey'])
I('date-molasses', 'Date molasses (debs el tamr)', 'دبس تمر', 'condiments', G, 'g', 290, 1, 72, 0, 0, ['date molasses'], pantry=['Date molasses (debs el tamr)'], notes='Higher GI than honey: 1 tsp max.')
I('stevia', 'Stevia (pure)', 'ستيفيا', 'condiments', G, 'g', 0, 0, 0, 0, 0, ['stevia'], pantry=['Stevia (pure)'])
I('erythritol', 'Erythritol', 'إريثريتول', 'condiments', G, 'g', 20, 0, 0, 0, 0, ['erythritol'], pantry=['Erythritol'], notes='Net carbs 0.')
I('allulose', 'Allulose', 'ألولوز', 'condiments', G, 'g', 40, 0, 0, 0, 0, ['allulose'], pantry=['Allulose'], notes='Net carbs 0.')
I('dark-chocolate', 'Dark chocolate (85%+)', 'شيكولاتة داكنة', 'condiments', G, 'g', 590, 10, 28, 46, 14, ['dark chocolate'], pantry=['Dark chocolate (85%+ cacao)'])
I('cocoa', 'Cocoa powder (unsweetened)', 'كاكاو', 'condiments', G, 'g', 228, 20, 58, 14, 33, ['cocoa'], pantry=['Cocoa powder (unsweetened)'])
I('pomegranate-juice', 'Pomegranate juice (unsweetened)', 'عصير رمان', 'drinks', G, 'ml', 54, 0.2, 13, 0.3, 0, ['pomegranate juice'])
I('bones-broth', 'Bones for broth (chicken or beef)', 'عضم للمرق', 'other', B, 'g', None, None, None, None, None, ['bones'])
I('shellfish-stock', 'Shellfish stock (homemade)', 'مرق جمبري وسمك', 'other', G, 'ml', 8, 1.5, 0.3, 0.1, 0, ['shellfish stock', 'fish stock', 'seafood stock'])
I('chicken-stock', 'Chicken stock', 'مرق دجاج', 'other', G, 'ml', 5, 0.8, 0.3, 0.1, 0, ['chicken stock', 'stock', 'broth', 'bone broth'])
I('water', 'Water', 'ماء', 'drinks', G, 'ml', 0, 0, 0, 0, 0, ['ice water', 'hot water', 'water'], flags=['always_there'])
I('sparkling-water', 'Sparkling water', 'مياه غازية', 'drinks', G, 'ml', 0, 0, 0, 0, 0, ['sparkling water'], pantry=['Sparkling water'])
I('skewers', 'Skewers (metal or bamboo)', 'أسياخ', 'other', G, 'pc', None, None, None, None, None, ['skewers'], pantry=['Skewers (metal or bamboo)'], role='CORE', notes='Equipment, not food.')
# ---------------- excluded items (approved=False) so the app can flag them ----------------
I('oats', 'Oats (ALLERGY)', 'شوفان', 'grains_carbs', G, 'g', 389, 17, 66, 7, 10, ['oats', 'oat', 'oatmeal', 'granola', 'muesli'], approved=False, flags=['allergen:oats'])
I('quinoa', 'Quinoa (ALLERGY)', 'كينوا', 'grains_carbs', G, 'g', 368, 14, 64, 6, 7, ['quinoa'], approved=False, flags=['allergen:quinoa'])
I('bulgur', 'Bulgur (ALLERGY)', 'برغل', 'grains_carbs', G, 'g', 342, 12, 76, 1.3, 12.5, ['bulgur', 'bulgar', 'burghul', 'freekeh'], approved=False, flags=['allergen:bulgur'])
I('wheat-bran', 'Wheat bran / husk (ALLERGY)', 'ردة', 'grains_carbs', G, 'g', 216, 16, 64, 4, 43, ['wheat bran', 'bran', 'whole wheat', 'wholemeal'], approved=False, flags=['allergen:wheat_bran'], notes='The Alexandrian fish coating (rada) is wheat bran.')
I('pork', 'Pork / bacon / ham (not allowed)', 'لحم خنزير', 'red_meat', B, 'g', 242, 27, 0, 14, 0, ['pork', 'bacon', 'ham', 'prosciutto', 'pancetta', 'lard', 'chorizo', 'pepperoni', 'salami', 'guanciale'], approved=False, flags=['no_pork'])
I('wine-alcohol', 'Wine / alcohol / mirin (not allowed)', 'كحول', 'condiments', G, 'ml', 85, 0.1, 2.6, 0, 0, ['wine', 'mirin', 'sake', 'beer', 'rum', 'vodka', 'brandy', 'bourbon'], approved=False, flags=['no_alcohol'])
I('cabbage', 'Cabbage (household dislike)', 'كرنب', 'produce', G, 'g', 25, 1.3, 5.8, 0.1, 2.5, ['cabbage', 'coleslaw', 'slaw', 'sauerkraut'], approved=False, flags=['no_cabbage'])
I('salmon', 'Salmon (not bought)', 'سلمون', 'seafood', FS, 'g', 208, 20, 0, 13, 0, ['salmon', 'lox', 'gravlax'], approved=False, flags=['no_salmon'])
I('mullet', 'Mullet (bouri)', 'بوري', 'seafood', FS, 'g', 117, 19, 0, 4, 0, ['mullet', 'bouri'], approved=False, flags=['dislike:mullet'])
I('canned-tuna', 'Canned tuna / sardines', 'تونة معلبة', 'seafood', G, 'g', 116, 26, 0, 1, 0, ['tuna', 'sardines', 'sardine'], approved=False, flags=['dislike:canned_tuna', 'high_mercury'])
I('chicken-liver', 'Chicken liver', 'كبدة فراخ', 'poultry', CH, 'g', 119, 17, 0.7, 4.8, 0, ['chicken liver'], approved=False, flags=['dislike:chicken_liver'])
I('minced-chicken', 'Minced chicken', 'فراخ مفرومة', 'poultry', CH, 'g', 143, 17, 0, 8, 0, ['minced chicken', 'chicken mince', 'ground chicken'], approved=False, flags=['no_minced_chicken'])
I('high-mercury-fish', 'High-mercury fish (swordfish, shark, mackerel)', 'سمك زئبق عالي', 'seafood', FS, 'g', 144, 23, 0, 5, 0, ['swordfish', 'shark', 'king mackerel', 'spanish mackerel', 'marlin'], approved=False, flags=['high_mercury'])
I('raw-fish', 'Raw fish (ceviche, tataki, sashimi)', 'سمك نيئ', 'seafood', FS, 'g', 120, 20, 0, 4, 0, ['ceviche', 'tataki', 'sashimi', 'sushi', 'poke'], approved=False, flags=['raw_fish'])

BY_KEY = {e['key']: e for e in CATALOG}
assert len(BY_KEY) == len(CATALOG), 'duplicate keys'


def _norm(s):
    return re.sub(r'\s+', ' ', s.lower().replace('’', "'")).strip()


_KW = sorted(((kw, e['key']) for e in CATALOG for kw in e['kws']), key=lambda t: -len(t[0]))


def resolve(name):
    """Longest-keyword match -> catalog key, or None."""
    n = _norm(name)
    for kw, key in _KW:
        if re.search(r'(?<![a-z])' + re.escape(kw) + r'(?![a-z])', n):
            return key
    return None
