# -*- coding: utf-8 -*-
"""Hand-authored seed content: sauces, DIY components, per-dish meta, prep tasks, breakfasts, snacks."""

# ------------------------------------------------------------------ overrides for awkward lines
def L(name, qty=None, unit=None, note=None, key=None):
    from lines import mk
    return mk(name, qty, unit, note, None, key)

OVERRIDES = {
    'leftover saffron water': [],
    'zest of ½ lime + 3 g juice': [L('Lime zest', 0.5, 'pc', 'zest of half a lime', 'lime'), L('Lime juice', 3, 'g')],
    'salt last': [L('Salt', None, 'to_taste', 'add last')],
    'flaky salt to finish': [L('Flaky salt', None, 'to_taste', 'to finish', 'salt')],
    'lemon wedges': [L('Lemon wedges', None, 'to_taste', 'to serve', 'lemon')],
    'herb plate: mint, basil, parsley — 40 g': [L('Mint', 15, 'g', 'herb plate'), L('Basil', 10, 'g', 'herb plate'), L('Parsley', 15, 'g', 'herb plate')],
    'green peppers + onion chunks — 300 g': [L('Green peppers', 150, 'g', 'chunks, for the grill', 'bell-pepper'), L('Onion', 150, 'g', 'chunks, for the grill')],
    'for the side sauce only: lemon juice 50 g + apple cider vinegar 20 g': [L('Lemon juice', 50, 'g', 'side sauce only'), L('Apple cider vinegar', 20, 'g', 'side sauce only')],
    'lemon juice + zest of 1 lemon — 40 g': [L('Lemon juice', 40, 'g'), L('Lemon zest', 1, 'pc', 'zest of 1 lemon', 'lemon')],
    'lemon juice + zest — 30 g': [L('Lemon juice', 30, 'g'), L('Lemon zest', None, 'to_taste', 'zest of 1 lemon', 'lemon')],
    'lemon juice + zest — 25 g': [L('Lemon juice', 25, 'g'), L('Lemon zest', None, 'to_taste', 'zest', 'lemon')],
    'lemon juice + zest of 1 lemon — 40 g ': [],
    'olive oil 8 g': [L('Olive oil', 8, 'g')],
}

# ------------------------------------------------------------------ main protein lines not listed in a dish's parts
PROTEIN = {
    'A1': [('Sea bream (دنيس), whole', 1700, 'g', '2 fish, 800–900 g each, cleaned, scaled and scored; no bran (ردة) coating', 'sea-bream')],
    'A3': [('Chicken breast, cubed', 750, 'g', 'cut for skewers', 'chicken-breast')],
    'A5': [('Chicken thighs with bone, skin removed', 1400, 'g', 'slashed', 'chicken-thigh-bone-in')],
    'A7': [('Chicken leg quarters, skinless', 1400, 'g', None, 'chicken-leg-quarter')],
    'B2': [('Lamb chops (ريش), bone-in', 1500, 'g', 'fat cap trimmed; about half the weight is bone and fat', 'lamb-chops')],
    'B3': [('Chicken thighs or breast, boneless, cubed', 750, 'g', None, 'chicken-thigh-boneless')],
    'B4': [('Sea bass fillets, skin-on (فيليه قاروص)', 750, 'g', 'budget swap: tilapia fillet (فيليه بلطي)', 'sea-bass-fillet')],
    'B5': [('Beef tenderloin, sliced thin', 750, 'g', 'about 750 g clean from 850 g as sold', 'beef-tenderloin')],
    'B6': [('Chicken thighs with bone, skin removed', 1400, 'g', 'slashed deeply', 'chicken-thigh-bone-in')],
    'B7': [('Chicken thighs, boneless skinless', 750, 'g', 'cut into 3 cm pieces', 'chicken-thigh-boneless')],
}
# lines in a dish's parts that must be replaced (exact segment -> lines)
SEG_REPLACE = {
    ('A6', 'lamb + beef mince — 750 g'): [('Lamb mince', 450, 'g', 'lamb mince, 15–20% fat', 'lamb-mince'), ('Beef mince', 300, 'g', "tenderloin trimmings from Saturday", 'beef-mince')],
    ('B1', 'strained shellfish stock — 1.2 L · salt — 8 g'): None,  # handled by generic parse
}

# ------------------------------------------------------------------ sauces (batch recipes)
# id, name, nameAr, keeps, freezable, heat, ingredient strings, steps, notes
SAUCES = [
    ('cmp-tahini-lemon', 'Tahini-lemon', 'طحينة بالليمون', 5, False, 0,
     ['tahini — 120 g', 'lemon juice — 60 g', 'garlic — 5 g', 'ice water — 90 g', 'cumin — 1 g', 'salt — 3 g'],
     ['Whisk the tahini with the lemon juice and garlic; it will seize.', 'Whisk in ice water until pale and pourable.', 'Season with cumin and salt.'],
     'Serving: 20 g per plate.'),
    ('cmp-chimichurri', 'Chimichurri', 'شيميتشوري', 7, False, 2,
     ['parsley — 60 g', 'fresh oregano — 10 g', 'garlic — 15 g', 'red pepper flakes — 4 g', 'apple cider vinegar — 45 g', 'olive oil — 90 g', 'water — 20 g', 'salt — 4 g'],
     ['Chop the herbs and garlic by hand; do not blend.', 'Stir with the chili flakes, vinegar, oil, water and salt.', 'Rest 20 min.'],
     'Serving: 15 g per plate. Bold heat (4 g flakes).'),
    ('cmp-toum', 'Toum', 'ثومية', 25, False, 1,
     ['garlic — 60 g', 'salt — 5 g', 'lemon juice — 40 g', 'light olive oil — 250 g', 'ice water — 40 g'],
     ['Blend garlic, salt and a little lemon juice to a paste.', 'Stream in the oil very slowly, alternating with lemon juice and ice water, until fluffy white.'],
     'Very calorie-dense: stretch his portion with 2 parts Greek yogurt. Serving: 10 g.'),
    ('cmp-peri-peri-sauce', 'Peri-peri sauce', 'صوص بيري بيري', 7, False, 3,
     ['red chili (shatta) — 10 g', 'garlic — 8 g', 'smoked paprika — 3 g', 'sweet paprika — 2 g', 'dried oregano — 1 g', 'black pepper — 1 g', 'olive oil — 10 g', 'salt — 3 g', 'lemon juice — 50 g', 'apple cider vinegar — 20 g'],
     ['Take the last third of the peri-peri paste.', 'Blend smooth with the lemon juice and vinegar.'],
     'Serving: 10 g per plate.'),
    ('cmp-aji-verde', 'Aji verde', 'أجي فيردي', 5, False, 2,
     ['cilantro — 40 g', 'green chili — 15 g', 'garlic — 6 g', 'Greek yogurt — 120 g', 'parmesan — 10 g', 'lime juice — 15 g', 'olive oil — 10 g', 'salt'],
     ['Blend everything until smooth and green.'], 'Serving: 20 g per plate (him 40 g, her 20 g with the brasa).'),
    ('cmp-mast-o-khiar', 'Mast-o-khiar / tzatziki', 'ماست وخيار', 3, False, 0,
     ['Greek yogurt — 200 g', 'cucumber — 150 g', 'mint — 8 g', 'garlic — 3 g', 'walnuts — 15 g', 'salt'],
     ['Grate the cucumber and squeeze it dry.', 'Fold into the yogurt with mint, garlic and salt; top with walnuts (Persian) or a little olive oil (Greek).'],
     'Serving: 60 g.'),
    ('cmp-chermoula', 'Chermoula', 'شرمولة', 5, True, 1,
     ['cilantro — 30 g', 'parsley — 30 g', 'garlic — 12 g', 'cumin — 4 g', 'sweet paprika — 4 g', 'smoked paprika — 2 g', 'red pepper flakes — 1 g', 'olive oil — 35 g', 'lemon juice — 25 g', 'salt — 4 g'],
     ['Blend or pulse everything to a coarse paste.', 'For freezing on fish, leave out the lemon juice and add it at thaw.'],
     'Serving: 20 g.'),
    ('cmp-smoky-yogurt', 'Smoky yogurt (thick)', 'صوص زبادي مدخن', 4, False, 2,
     ['labneh — 40 g', 'Greek yogurt — 40 g', 'Dijon — 5 g', 'smoked paprika — 3 g', 'cayenne — 2 g', 'garlic — 2 g', 'lime zest — 0.5 pc', 'lime juice — 3 g', 'salt'],
     ['Fold everything together; do not whisk.', 'Chill 20 min; salt last.'], 'Serving: 40 g.'),
    ('cmp-mint-coriander-chutney', 'Mint-coriander chutney', 'شطنية نعناع وكزبرة', 4, False, 2,
     ['mint — 30 g', 'cilantro — 40 g', 'green chili — 8 g', 'garlic — 4 g', 'ginger — 4 g', 'lemon juice — 20 g', 'Greek yogurt — 100 g', 'cumin — 1 g', 'salt'],
     ['Blend everything smooth.'], 'Serving: 20 g (him 40 g, her 20 g with tandoori).'),
]

EXTRAS = [
    ('cmp-pink-pickled-onions', 'Pink pickled onions', 'بصل مخلل وردي', 'garnish', 7, False, 0,
     ['red onion — 300 g', 'lime juice — 80 g', 'salt — 3 g', 'honey — 2 g'], ['Slice the onion very thin.', 'Toss with lime juice, salt and honey; ready in 30 min.'], None),
    ('cmp-garlic-herb-butter-coins', 'Garlic-herb butter coins', 'زبدة بالثوم والأعشاب', 'garnish', 5, True, 0,
     ['butter — 100 g', 'garlic — 10 g', 'parsley — 10 g', 'lemon zest', 'salt — 2 g'], ['Mix soft butter with garlic, parsley, zest and salt.', 'Roll into a log, freeze, slice 10 g coins. One coin per steak.'], 'Butter is a finisher; 10 g per coin.'),
    ('cmp-shatta', 'Shatta (Egyptian chili relish)', 'شطة', 'sauce', 14, False, 3,
     ['red chili — 30 g', 'garlic — 5 g', 'lemon juice — 20 g', 'apple cider vinegar — 10 g', 'olive oil — 8 g', 'salt — 2 g'], ['Chop everything very fine (or pulse).', 'Jar and refrigerate.'], 'About 12 kcal per 10 g.'),
    ('cmp-roasted-spiced-chickpeas', 'Roasted spiced chickpeas', 'حمص محمص بالتوابل', 'garnish', 7, False, 1,
     ['chickpeas (cooked) — 400 g', 'olive oil — 8 g', 'smoked paprika — 3 g', 'cumin — 2 g', 'salt'], ['Dry the chickpeas very well.', 'Toss with oil and spices.', 'Air fryer 190 °C, 15–18 min, shaking once.', 'Bag in 40 g portions.'], 'Snack bag: 40 g, about 150 kcal.'),
]

# name, nameAr, role, keeps, freezable, heat, [(ingredient, qty, unit)], steps, notes
BLENDS = [
    ('cmp-zaatar', "Za'atar (DIY)", 'زعتر', 'rub', 180, False, 0,
     [('thyme', 2, 'tbsp', 'dried'), ('sumac', 2, 'tbsp', None), ('sesame seeds', 1, 'tbsp', 'toasted'), ('salt', 1, 'tsp', None)], ['Mix and store airtight.'], 'Keeps 6 months.'),
    ('cmp-baharat', 'Baharat 7-spice (DIY)', 'بهارات مشكلة', 'rub', 90, False, 1,
     [('black pepper', 2, 'tbsp', None), ('cumin', 1, 'tbsp', None), ('coriander', 1, 'tbsp', None), ('cinnamon', 1, 'tbsp', None), ('cloves', 1, 'tbsp', None), ('cardamom', 1, 'tbsp', None), ('nutmeg', 1, 'tbsp', None)], ['Grind everything together.', 'Store airtight.'], 'Keeps 3 months.'),
    ('cmp-shawarma-spice', 'Shawarma spice (DIY)', 'بهارات شاورما', 'rub', 90, False, 1,
     [('sweet paprika', 2, 'tbsp', None), ('cumin', 1, 'tbsp', None), ('coriander', 1, 'tbsp', None), ('turmeric', 1, 'tbsp', None), ('cinnamon', 1, 'tsp', None), ('cloves', 1, 'tsp', None), ('cardamom', 1, 'tsp', None)], ['Mix and store airtight.'], 'Keeps 3 months.'),
    ('cmp-five-spice', 'Chinese 5-spice (DIY)', 'خمس بهارات', 'rub', 90, False, 1,
     [('star anise', 1, 'tbsp', None), ('cloves', 1, 'tbsp', None), ('cinnamon', 1, 'tbsp', None), ('fennel seeds', 1, 'tbsp', None), ('Sichuan pepper', 1, 'tbsp', 'or black pepper')], ['Grind equal parts.'], 'Keeps 3 months.'),
    ('cmp-curry-blend', 'Simplified curry blend (DIY)', 'كاري مبسط', 'rub', 90, False, 1,
     [('cumin', 2, 'tbsp', None), ('coriander', 2, 'tbsp', None), ('turmeric', 1, 'tbsp', None), ('cayenne', 1, 'tsp', 'to taste')], ['Keep it to three spices plus heat; no 10-spice walls.'], 'Keeps 3 months.'),
]

DIY = [
    ('cmp-labneh', 'Labneh (DIY)', 'لبنة', 'base', 7, False, 0, [('Greek yogurt', 1000, 'g', 'full-fat'), ('salt', 1, 'tsp', None)],
     ['Mix yogurt and salt.', 'Line a strainer with cheesecloth, add yogurt, refrigerate 24 h.', 'Optional: roll into balls and cover with olive oil (2 months in a jar).'], 'Keeps 1 week fresh.'),
    ('cmp-greek-yogurt-from-milk', 'Greek yogurt from milk (DIY)', 'زبادي يوناني منزلي', 'base', 7, False, 0, [('Milk', 1000, 'ml', 'full-fat'), ('plain yogurt', 2, 'tbsp', 'live culture')],
     ['Heat the milk to 82 °C, cool to 45 °C.', 'Whisk in the live yogurt.', 'Hold warm 6–8 h (slow cooker off with lid on, or oven with the light on).', 'Strain through cheesecloth 2 h for Greek style.'], None),
    ('cmp-ricotta', 'Ricotta (DIY)', 'ريكوتا', 'base', 5, False, 0, [('Milk', 1000, 'ml', 'full-fat'), ('lemon juice', 4, 'tbsp', None)],
     ['Heat milk with lemon juice to 85 °C.', 'Stir once, rest 10 min, strain.'], None),
    ('cmp-fresh-tomato-sauce', 'Fresh tomato sauce (batch)', 'صلصة طماطم طازجة', 'sauce', 7, True, 0, [('tomato', 2000, 'g', 'ripe'), ('garlic', 6, 'g', None), ('olive oil', 30, 'g', None)],
     ['Roast the tomatoes with garlic and oil at 200 °C for 45 min.', 'Blend.', 'Freeze in 300 ml portions (6 months).'], 'Fridge 1 week.'),
    ('cmp-harissa', 'Harissa paste (DIY)', 'هريسة', 'sauce', 30, False, 3, [('dried chilis', 10, 'pc', 'soaked 20 min'), ('garlic', 16, 'g', '4 cloves'), ('cumin', 1, 'tsp', None), ('coriander', 1, 'tsp', None), ('olive oil', 3, 'tbsp', None), ('salt', None, 'to_taste', None)],
     ['Soak the chilies 20 min.', 'Blend with garlic, spices, oil and salt.', 'Store under a layer of oil.'], 'Monthly batch; 5–10 g on the side.'),
    ('cmp-pomegranate-molasses', 'Pomegranate molasses (DIY)', 'دبس رمان', 'sauce', 90, False, 0, [('Pomegranate juice', 1000, 'ml', None), ('allulose', 100, 'g', None), ('lemon juice', 2, 'tbsp', None)],
     ['Simmer everything about 1 hour until reduced to about 250 ml.'], 'Keeps 3 months.'),
    ('cmp-garlic-confit', 'Garlic confit', 'ثوم كونفي', 'garnish', 30, False, 0, [('garlic', 150, 'g', 'peeled'), ('olive oil', None, 'to_taste', 'to cover')],
     ['Cover the garlic with olive oil.', 'Oven 95 °C for 90 min.'], 'Fridge 1 month.'),
    ('cmp-mixed-pickles', 'Mixed pickles (mekhaleel)', 'مخلل مشكل', 'garnish', 60, False, 0, [('cucumber', None, 'to_taste', 'cut'), ('carrots', None, 'to_taste', None), ('cauliflower', None, 'to_taste', None), ('apple cider vinegar', 240, 'ml', None), ('water', 240, 'ml', None), ('salt', 2, 'tbsp', 'per liter'), ('garlic', None, 'to_taste', None), ('bay leaves', 1, 'pc', None)],
     ['Jar the cut vegetables.', 'Cover with 1:1 water and vinegar, salt, garlic and bay.', 'Fridge 5 days, then eat.'], 'Keeps 2 months.'),
    ('cmp-preserved-lemons', 'Preserved lemons', 'ليمون مخلل', 'garnish', 180, False, 0, [('lemons', 6, 'pc', None), ('salt', None, 'to_taste', 'coarse'), ('lemon juice', None, 'to_taste', 'to cover')],
     ['Cut the lemons into quarters (not all the way).', 'Pack with salt in a jar, add lemon juice to cover.', 'Shake daily for 3 weeks.'], 'Keeps 6+ months.'),
    ('cmp-sun-dried-tomatoes', 'Sun-dried tomatoes (oven)', 'طماطم مجففة بالفرن', 'garnish', 60, False, 0, [('tomato', None, 'to_taste', 'halved cherry tomatoes'), ('olive oil', None, 'to_taste', 'to cover'), ('thyme', None, 'to_taste', None)],
     ['Oven 95 °C for 6–8 h.', 'Pack in olive oil with herbs.'], 'Keeps 2 months.'),
    ('cmp-ful-medames', 'Ful medames (pressure cooker)', 'فول مدمس', 'base', 5, True, 0, [('fava beans', 1000, 'g', 'dry, soaked overnight'), ('garlic', None, 'to_taste', None), ('cumin', None, 'to_taste', None), ('salt', None, 'to_taste', None)],
     ['Soak the beans overnight.', 'Pressure cook 30 min with water, garlic, cumin and salt.', 'Portion into 150 g tubs; freezer 3 months.'], 'Fridge 5 days.'),
    ('cmp-chickpeas-batch', 'Chickpeas (batch)', 'حمص مسلوق', 'base', 5, True, 0, [('chickpeas (dry)', 500, 'g', 'soaked overnight'), ('bay leaves', 1, 'pc', None), ('salt', None, 'to_taste', None)],
     ['Soak overnight.', 'Pressure cook 25 min with bay leaf and salt.'], 'Fridge 5 days, freezer 3 months.'),
    ('cmp-roast-chicken', 'Roasted chicken (base protein)', 'فرخة مشوية', 'protein', 4, True, 0, [('whole chicken', 1, 'pc', None), ('salt', None, 'to_taste', None), ('black pepper', None, 'to_taste', None)],
     ['Season well.', 'Oven 200 °C for 1 h; check 74 °C at the thigh.', 'Shred for several dishes.'], 'Eat cooked cold chicken within 3 days (her).'),
    ('cmp-poached-chicken-breast', 'Poached chicken breast (salad protein)', 'صدور فراخ مسلوقة', 'protein', 3, True, 0, [('chicken breast', 4, 'pc', None), ('bay leaves', 1, 'pc', None), ('salt', None, 'to_taste', None)],
     ['Simmer the breasts in water with bay and salt for 12 min; check 74 °C.', 'Rest, then slice.'], 'Cooked cold chicken: eat within 3 days.'),
    ('cmp-bone-broth', 'Bone broth (chicken or beef)', 'مرق عضم', 'base', 5, True, 0, [('Bones for broth', None, 'to_taste', 'chicken or beef'), ('onion', None, 'to_taste', None), ('carrot', None, 'to_taste', None), ('bay leaves', 1, 'pc', None), ('apple cider vinegar', None, 'to_taste', 'a splash')],
     ['Slow cooker 12 h or pressure cooker 2 h.', 'Strain; freeze in portions (6 months).'], None),
    ('cmp-hummus', 'Hummus', 'حمص بالطحينة', 'side', 5, False, 0, [('chickpeas (cooked)', 330, 'g', None), ('tahini', 80, 'g', None), ('garlic', 8, 'g', '2 cloves'), ('lemon juice', None, 'to_taste', 'juice of 1 lemon'), ('olive oil', 2, 'tbsp', None), ('salt', None, 'to_taste', None)],
     ['Blend everything with an ice cube until very smooth.'], 'Tahini and oil are finishers; measure the serving.'),
]

# ------------------------------------------------------------------ part-groups that become components
# (dishId, group title) -> (cmpId, name, nameAr, role, keepsDays, freezable, heat, steps)
PART_CMPS = {
    ('A1', 'Tatbeela rub'): ('cmp-tatbeela-rub', 'Tatbeela rub (Alexandrian fish)', 'تتبيلة سمك إسكندراني', 'rub', 2, False, 2, ['Mix everything into a paste; no bran (ردة).', 'Rub into the cavity and slashes; rest 10 min.']),
    ('A1', 'Salata baladi'): ('cmp-salata-baladi', 'Salata baladi', 'سلطة بلدي', 'salad', 1, False, 1, ['Chop everything small.', 'Dress with lemon, oil, cumin and salt just before serving.']),
    ('A2', 'Ensalada criolla'): ('cmp-ensalada-criolla', 'Ensalada criolla', 'سلطة كريولا', 'salad', 1, False, 0, ['Slice the tomato and onion; toss with parsley, vinegar, oil and salt.']),
    ('A3', 'Marinade'): ('cmp-shish-tawook-marinade', 'Shish tawook marinade', 'تتبيلة شيش طاووق', 'marinade', 2, False, 1, ['Whisk everything; add the cubed chicken; fridge up to 48 h.']),
    ('A3', 'Fattoush (no bread)'): ('cmp-fattoush', 'Fattoush (no bread)', 'فتوش', 'salad', 1, False, 0, ['Toss the vegetables and herbs with sumac, molasses, lemon and oil.', 'Add toasted pumpkin seeds at the last second for crunch.']),
    ('A5', 'Peri-peri paste'): ('cmp-peri-peri-paste', 'Peri-peri paste', 'معجون بيري بيري', 'marinade', 7, True, 3, ['Blend into a paste.', 'Two-thirds, without acid, goes on the chicken; freeze flat.', 'The last third becomes the side sauce.']),
    ('A5', 'Salada mista (Portuguese mixed salad)'): ('cmp-salada-mista', 'Salada mista', 'سلطة مختلطة برتغالية', 'salad', 1, False, 0, ['Chop the vegetables; dress at the table.']),
    ('A6', 'Ezme'): ('cmp-ezme', 'Ezme', 'إزمه', 'salad', 2, False, 2, ['Chop the tomato very fine and drain.', 'Toss with the rest; she can prepare it the afternoon before.']),
    ('A6', 'Sumac onions'): ('cmp-sumac-onions', 'Sumac onions', 'بصل بالسماق', 'garnish', 1, False, 0, ['Slice very thin and toss with sumac, parsley and a pinch of salt.']),
    ('A6', 'Garlic yogurt'): ('cmp-garlic-yogurt', 'Garlic yogurt', 'زبادي بالثوم', 'sauce', 3, False, 0, ['Stir the grated garlic and salt into the yogurt.']),
    ('A7', 'Marinade'): ('cmp-brasa-marinade', 'Pollo a la brasa marinade', 'تتبيلة بولو آ لا براسا', 'marinade', 2, True, 2, ['Mix everything (no acid); it freezes flat.', 'Add 30 g lime juice at thaw.']),
    ('B2', 'Marinade'): ('cmp-kababgy-lamb-marinade', 'Kababgy lamb marinade', 'تتبيلة ريش كبابجي', 'marinade', 1, False, 1, ['Mix everything; the marinade keeps overnight in the fridge (up to 24 h).', 'Salt at the grill.']),
    ('B2', 'Baba ghanoug'): ('cmp-baba-ghanoug', 'Baba ghanoug', 'بابا غنوج', 'side', 2, False, 0, ['Air-fry the whole eggplant 200 °C for 25 min.', 'Scoop and mash with tahini, garlic, lemon and salt; top with parsley.']),
    ('B1', 'Soup base'): ('cmp-alexandrian-soup-base', 'Alexandrian seafood soup base', 'قاعدة شوربة سي فود إسكندراني', 'base', 3, True, 2, ['Sauté the aromatics in oil.', 'Add paste and spices, then tomatoes and stock.', 'Simmer 20 min.']),
    ('B3', 'Marinade'): ('cmp-joojeh-marinade', 'Joojeh saffron-yogurt marinade', 'تتبيلة جوجة', 'marinade', 2, False, 1, ['Bloom the saffron in hot water.', 'Mix with the rest; marinate the chicken; fridge up to 48 h.']),
    ('B3', 'Mast-o-khiar'): ('cmp-mast-o-khiar-dinner', 'Mast-o-khiar (dinner portion)', 'ماست وخيار', 'sauce', 3, False, 0, ['Fold everything together.']),
    ('B5', 'Marinade'): ('cmp-bulgogi-marinade', 'Bulgogi marinade', 'تتبيلة بلغوجي', 'marinade', 2, True, 1, ['Mix everything.']),
    ('B5', 'Cucumber quick-kimchi'): ('cmp-cucumber-quick-kimchi', 'Cucumber quick-kimchi', 'كيمتشي خيار سريع', 'salad', 2, False, 2, ['Salt the cucumber 10 min and drain.', 'Toss with vinegar, garlic, flakes and sesame oil.']),
    ('B5', 'Wrap sauce'): ('cmp-bulgogi-wrap-sauce', 'Bulgogi wrap sauce', 'صوص رابات', 'sauce', 5, False, 2, ['Whisk everything.']),
    ('B6', 'Marinade'): ('cmp-tandoori-marinade', 'Tandoori marinade', 'تتبيلة تندوري', 'marinade', 2, True, 2, ['Mix everything (no lemon).', 'Add lemon juice at thaw.']),
    ('B6', 'Kachumber + veg'): ('cmp-kachumber', 'Kachumber', 'كاتشومبر', 'salad', 1, False, 0, ['Chop the vegetables and toss with cilantro, lemon, cumin and salt.']),
    ('B7', 'Tare (glaze)'): ('cmp-tare', 'Tare (yakitori glaze)', 'تاري', 'sauce', 14, False, 0, ['Simmer 6 min until syrupy (reduces to about 80 g).', 'Use 50 g on the table; also glazes wings or sea bass.']),
    ('B7', 'Sunomono'): ('cmp-sunomono', 'Sunomono (cucumber salad)', 'سلطة خيار ياباني', 'salad', 2, False, 0, ['Salt the paper-thin cucumber 10 min and drain.', 'Dress with vinegar, stevia and sesame.']),
    ('B7', 'Sesame spinach'): ('cmp-sesame-spinach', 'Sesame spinach', 'سبانخ بالسمسم', 'side', 2, False, 0, ['Wilt the spinach and squeeze dry.', 'Toss with tahini, soy sauce and rice vinegar.']),
    ('X1', 'Pico de gallo (per dinner)'): ('cmp-pico-de-gallo', 'Pico de gallo', 'بيكو دي جايو', 'salad', 1, False, 2, ['Dice and mix; salt at the table.']),
    ('X1', 'Beef + rub'): ('cmp-pulled-beef-rub', 'Pulled beef rub', 'تتبيلة لحم مسحب', 'rub', 2, False, 3, ['Mix the spices; rub on the beef; uncovered in the fridge overnight if possible.']),
}

# dish id -> list of (role, cmpId) extra refs not created from part groups
EXTRA_REFS = {
    'A1': [('sauce', 'cmp-tahini-lemon')], 'A2': [('sauce', 'cmp-chimichurri')], 'A3': [('sauce', 'cmp-toum')],
    'A5': [('sauce', 'cmp-peri-peri-sauce')], 'A7': [('sauce', 'cmp-aji-verde')], 'B2': [('sauce', 'cmp-tahini-lemon'), ('salad', 'cmp-salata-baladi')],
    'B4': [('marinade', 'cmp-chermoula'), ('sauce', 'cmp-harissa')], 'B6': [('sauce', 'cmp-mint-coriander-chutney')],
    'X1': [('sauce', 'cmp-smoky-yogurt'), ('garnish', 'cmp-pink-pickled-onions'), ('sauce', 'cmp-shatta')],
}
# sauce-reference lines in parts -> component
SAUCE_LINES = {'tahini-lemon': 'cmp-tahini-lemon', 'chimichurri': 'cmp-chimichurri', 'toum': 'cmp-toum'}
# dishes where a sauce is only mentioned in steps (not in parts): (dishId, cmpId, grams for table)
STEP_SAUCES = {'B6': [('cmp-mint-coriander-chutney', 60)]}

# ------------------------------------------------------------------ per-dish meta
TRAD = {'Egypt': 'Egyptian', 'Argentina': 'Argentinian', 'Lebanon': 'Lebanese', 'Spain': 'Spanish', 'Portugal / Mozambique': 'Portuguese',
        'Turkey': 'Turkish', 'Peru': 'Peruvian', 'Persia': 'Persian', 'Morocco': 'Moroccan', 'Korea': 'Korean', 'North India': 'Indian',
        'Japan': 'Japanese', 'Mexico-inspired': 'Mexican'}
PTYPE = {'A1': 'fish', 'A2': 'beef', 'A3': 'chicken', 'A4': 'shrimp', 'A5': 'chicken', 'A6': 'lamb', 'A7': 'chicken', 'B1': 'seafood',
         'B2': 'lamb', 'B3': 'chicken', 'B4': 'fish', 'B5': 'beef', 'B6': 'chicken', 'B7': 'chicken', 'X1': 'beef'}
# freezer: freezable, acidAtThaw, labelNote, keepsDaysFridge
FREEZER = {
    'A1': (False, False, 'Cook fresh on prep night; no bag.', None),
    'A2': (True, False, 'Tenderloin medallions · salted · 750 g · him 2/3, her 1/3 · Saturday dinner: uncovered in the fridge; any other day: frozen flat', 2),
    'A3': (True, True, 'Tawook cubes in yogurt marinade (no lemon) · 750 g · him 2/3, her 1/3 · add 30 g lemon juice at thaw, up to 24 h in the lemon', 2),
    'A4': (True, False, 'Peeled shrimp · plain, frozen · 750 g · him 2/3, her 1/3 · cook Mon', None),
    'A5': (True, True, 'Peri-peri thighs · 1.4 kg · him 2/3, her 1/3 · cook Tue · add 30 g lemon juice at thaw', None),
    'A6': (True, False, 'Adana logs · 6 × 125 g · him 4, her 2 · cook Wed', None),
    'A7': (True, True, 'Brasa leg quarters · 1.4 kg · him 2, her 1 · cook Thu · add 30 g lime juice at thaw', None),
    'B1': (False, False, 'Cook fresh on prep night; stock keeps 3 days.', 3),
    'B2': (True, False, 'Lamb chops · 1.5 kg bone-in · him 2/3, her 1/3 · Saturday dinner: marinated overnight in the fridge, up to 24 h; any other day: frozen plain, marinade mixed at thaw', 1),
    'B3': (True, True, 'Joojeh in saffron marinade (no lemon) · 750 g · him 2/3, her 1/3 · add 30 g lemon juice at thaw, up to 24 h in the lemon', 2),
    'B4': (True, False, 'Sea bass + chermoula (no lemon) · 750 g · him 2/3, her 1/3 · squeeze 25 g lemon juice over the cooked fish at the table', None),
    'B5': (True, False, 'Bulgogi beef · 750 g sliced · him 2/3, her 1/3 · cook Tue', None),
    'B6': (True, True, 'Tandoori thighs · 1.4 kg · him 2/3, her 1/3 · cook Wed · add 25 g lemon juice at thaw', None),
    'B7': (True, False, 'Yakitori pieces, salted · 750 g · him 2/3, her 1/3 · cook Thu', None),
    'X1': (True, False, 'Pulled beef · 315 + 160 g · reheat steaming hot · date', 3),
}
# safety: herTargetTempC, note
SAFETY = {
    'A1': (63, 'Fish to 63 °C at the thickest point, opaque and flaking, for both plates.'),
    'A2': (63, 'His medallions 54–56 °C. Hers go to 63 °C plus a 3 min rest.'),
    'A3': (74, 'Chicken to 74 °C.'),
    'A4': (None, 'Shrimp fully opaque, no grey center.'),
    'A5': (74, 'Chicken to 74 °C at the bone (80 °C is more tender).'),
    'A6': (71, 'Mince to 71 °C.'),
    'A7': (74, 'Chicken to 74 °C at the bone. Pasteurized parmesan in the aji verde.'),
    'B1': (63, 'Fish to 63 °C and flaking, shrimp opaque; calamari 90 sec only. Fish is low-mercury (sea bass/tilapia).'),
    'B2': (63, 'His chops 56–58 °C (pink). Hers go to 63 °C plus a 3 min rest.'),
    'B3': (74, 'Chicken to 74 °C.'),
    'B4': (63, 'Fish to 63 °C and flaking.'),
    'B5': (63, 'Thin strips cooked through, no pink left on her plate.'),
    'B6': (74, 'Chicken to 74 °C at the bone.'),
    'B7': (74, 'Chicken to 74 °C.'),
    'X1': (74, 'Fork-tender far past 71 °C; reheated portions must be steaming hot all through. Pasteurized labneh in the smoky yogurt.'),
}
# prep tasks: (id, title, who, when, kind, minutes, dependsOn, maxWaitMin)
def T(i, title, who, when, kind, minutes, dep=(), wait=None):
    return (i, title, who, when, kind, minutes, list(dep), wait)

PREP = {
    'A1': [T('rub', 'Pat the sea bream dry and rub in the tatbeela', 'him', 'friday', 'hands', 10),
           T('roast', 'Roast the fish (230 °C, 18–22 min, then 2 min under the grill)', 'him', 'friday', 'oven', 25, ['rub'], 15),
           T('tahini', 'Whisk the tahini-lemon sauce', 'him', 'friday', 'hands', 5),
           T('salata', 'Chop the salata baladi (dress at the end)', 'her', 'friday', 'hands', 10)],
    'A2': [T('trim', 'Trim the tenderloin into 3 cm medallions and dry-brine on a rack, uncovered in the fridge', 'him', 'friday', 'hands', 15),
           T('chimi', 'Chop and mix the chimichurri', 'him', 'friday', 'hands', 10)],
    'A3': [T('marinate', 'Cube and marinate the tawook; fridge in a sealed box (48 h)', 'him', 'friday', 'hands', 10),
           T('toum', 'Make the toum', 'him', 'friday', 'hands', 15)],
    'A4': [T('bag', 'Label the frozen shrimp bag and keep frozen', 'her', 'friday', 'hands', 3)],
    'A5': [T('paste', 'Blend the peri-peri paste', 'him', 'friday', 'hands', 10),
           T('bag', 'Marinate the thighs without acid, bag flat, label, freezer', 'him', 'friday', 'hands', 10, ['paste']),
           T('sauce', 'Finish the side sauce with the last third plus lemon and vinegar', 'him', 'friday', 'hands', 5, ['paste'])],
    'A6': [T('mix', 'Mix and knead the kebab mince 3 min, shape 6 logs on skewers', 'him', 'friday', 'hands', 20),
           T('freeze', 'Freeze the logs flat on a tray, then bag and label', 'her', 'friday', 'passive', 25, ['mix']),
           T('mini', 'Shape 300 g extra mini kofta for breakfast and freeze', 'her', 'friday', 'hands', 10)],
    'A7': [T('marinate', 'Marinate the leg quarters without acid, bag flat, label, freezer', 'him', 'friday', 'hands', 10),
           T('aji', 'Blend the aji verde', 'him', 'friday', 'hands', 8)],
    'B1': [T('stock', 'Simmer shrimp shells and fish bones in 1.5 L water for the stock, then strain', 'him', 'friday', 'burner', 20),
           T('peel', 'Peel the shrimp and cube the fish', 'her', 'friday', 'hands', 15),
           T('base', 'Build the soup base and simmer 20 min', 'him', 'friday', 'burner', 30, ['stock'], 20),
           T('finish', 'Finish the soup: fish, shrimp, then calamari 90 sec; lemon and herbs', 'him', 'friday', 'burner', 8, ['base', 'peel'], 20),
           T('salad', 'Make the romaine and cucumber salad', 'her', 'friday', 'hands', 8)],
    'B2': [T('marinate', 'Marinate the lamb chops overnight in the fridge (salt at the grill)', 'him', 'friday', 'hands', 10)],
    'B3': [T('marinate', 'Bloom the saffron and marinate the joojeh; fridge (48 h)', 'him', 'friday', 'hands', 10),
           T('mast', 'Make the mast-o-khiar', 'her', 'friday', 'hands', 10)],
    'B4': [T('chermoula', 'Blend the chermoula', 'him', 'friday', 'hands', 8),
           T('bag', 'Freeze the fillets flat with two-thirds of the chermoula (no lemon)', 'him', 'friday', 'hands', 7, ['chermoula']),
           T('sauce', 'Keep the last third plus lemon as the table sauce', 'him', 'friday', 'hands', 3, ['chermoula'])],
    'B5': [T('firm', 'Firm the tenderloin in the freezer 40 min', 'him', 'friday', 'passive', 40),
           T('slice', 'Slice the beef 3–4 mm against the grain', 'him', 'friday', 'hands', 10, ['firm'], 20),
           T('bag', 'Marinate and freeze the beef flat; freeze the trimmings as mini kofta', 'him', 'friday', 'hands', 10, ['slice'])],
    'B6': [T('marinate', 'Marinate the thighs without lemon, bag flat, label, freezer', 'him', 'friday', 'hands', 10),
           T('chutney', 'Blend the mint-coriander chutney', 'him', 'friday', 'hands', 8)],
    'B7': [T('cut', 'Cut 3 cm pieces, salt lightly (2 g), freeze flat', 'him', 'friday', 'hands', 10),
           T('tare', 'Simmer the tare 6 min until syrupy', 'him', 'friday', 'burner', 8)],
    'X1': [T('rub', 'The night before: rub the beef chunks and leave uncovered in the fridge', 'him', 'day_before', 'hands', 10),
           T('onions', 'Make the pink onions first (30 min)', 'her', 'cook_day', 'passive', 30),
           T('sear', 'Sear the beef in batches in the pressure cooker', 'him', 'cook_day', 'burner', 12),
           T('base', 'Onions, garlic, tomato paste, then deglaze', 'him', 'cook_day', 'burner', 8, ['sear']),
           T('pressure', 'Pressure cook 50 min on high plus 15 min natural release', 'him', 'cook_day', 'burner', 65, ['base']),
           T('shred', 'Shred the beef and discard gristle', 'her', 'cook_day', 'hands', 10, ['pressure']),
           T('defat', 'Chill the cooking liquid 20–30 min and lift off the set fat', 'him', 'cook_day', 'passive', 30, ['pressure']),
           T('sides', 'Make the pico de gallo and the smoky yogurt sauce', 'her', 'cook_day', 'hands', 15),
           T('reduce', 'Reduce the liquid 8–10 min and dress the beef', 'him', 'cook_day', 'burner', 10, ['defat', 'shred']),
           T('crisp', 'Crisp tonight\'s half under the grill 3–4 min and build the bowls', 'him', 'cook_day', 'oven', 8, ['reduce'])],
}
# at_thaw / day_before tasks: dish -> (title, kind)
MOVE_TASKS = {
    'A4': 'Move the shrimp bag from freezer to fridge', 'A5': 'Move the bag to the fridge, add 30 g lemon juice and massage',
    'A6': 'Move the kebab logs from freezer to fridge', 'A7': 'Move the bag to the fridge and add 30 g lime juice',
    'B4': 'Move the bag from freezer to fridge', 'B5': 'Move the bulgogi bag from freezer to fridge',
    'B6': 'Move the bag to the fridge and add 25 g lemon juice', 'B7': 'Move the bag from freezer to fridge',
    'X1': 'Move the second pulled-beef bag from freezer to fridge',
}
ACID_AT_THAW = {'A5', 'A7', 'B6'}
NO_AUTO_COOK = {'A1', 'B1', 'X1'}   # their cooking is already described in the prep tasks

COOK_KIND = {'Oven or air fryer': 'oven', 'Air fryer': 'oven', 'Stovetop': 'burner', 'Heavy pan': 'burner'}

# ------------------------------------------------------------------ steps with a better timer than the first match
STEP_OVERRIDE = {
    ('X1', 3): {'minutes': 65, 'timerLabel': 'Pressure + release'},
    ('A1', 2): {'minutes': 22, 'timerLabel': 'Roast fish'},
}

# ------------------------------------------------------------------ breakfasts: id -> data
# lines: (name, qty, unit, note) quantities for HIM; herRatio scales to the table (1 + ratio)
BREAKFASTS = [
    dict(id='BR1', name='Egg, chicken and feta mezze box', ar='بوكس إفطار بيض وفراخ وفيتا', where='office', mins=3, tradition='Levantine', heat=0, ptype='eggs', ratio=0.5,
         lines=[('Eggs, boiled', 3, 'pc', None), ('Roast chicken, sliced', 100, 'g', None), ('Feta, pasteurized', 40, 'g', None), ('Cucumber', 150, 'g', None),
                ('Tomato', 100, 'g', '1 small'), ('Green pepper', 60, 'g', None), ('Green olives, rinsed', 6, 'pc', None), ("Za'atar", 3, 'g', None)],
         her='Half of his box', note='About 575 kcal and 55 g protein for him. Pack it the night before, with an ice pack.',
         steps=['Boil the eggs and roast and slice the chicken on Friday.', 'Night before: pack eggs, chicken, feta, vegetables and olives in a box with an ice pack.', "Sprinkle the za'atar in the morning."],
         prep=[('roast', 'Roast 1 kg breakfast chicken breasts (200 °C, 25 min)', 'him', 'friday', 'oven', 25, [], None), ('eggs', 'Boil 12 eggs', 'either', 'friday', 'burner', 12, [], None),
               ('slice', 'Slice the roast chicken and bag it', 'her', 'friday', 'hands', 10, ['roast'], 30), ('pack', 'Pack the box the night before with an ice pack', 'her', 'day_before', 'hands', 5, [], None)]),
    dict(id='BR2', name='Greek yogurt protein jar', ar='برطمان زبادي يوناني', where='office', mins=3, tradition='Mediterranean', heat=0, ptype='dairy', ratio=0.57,
         lines=[('Greek yogurt', 350, 'g', None), ('Walnuts', 20, 'g', None), ('Guava or pear', 150, 'g', None), ('Chia seeds', 8, 'g', 'cautious try'), ('Cinnamon', 1, 'g', None), ('Eggs, boiled', 2, 'pc', 'on the side')],
         her='200 g yogurt, 10 g walnuts, fruit, 1 egg', note='About 600 kcal and 50 g protein for him. Folate and fiber from the fruit and chia.',
         steps=['Layer yogurt, chopped fruit, walnuts and chia in a jar.', 'Dust with cinnamon.', 'Pack the boiled eggs alongside.'],
         prep=[('pack', 'Layer the jars and pack the eggs the night before', 'her', 'day_before', 'hands', 5, [], None)]),
    dict(id='BR3', name='Chicken and labneh box', ar='بوكس فراخ ولبنة', where='office', mins=3, tradition='Levantine', heat=0, ptype='chicken', ratio=0.53,
         lines=[('Roast chicken breast, sliced', 170, 'g', None), ('Labneh', 60, 'g', None), ('Cucumber sticks', 100, 'g', None), ('Carrot sticks', 75, 'g', None), ('Bell pepper sticks', 75, 'g', None),
                ('Pickles', 40, 'g', None), ('Dijon', 10, 'g', None), ("Za'atar", 3, 'g', None)],
         her='90 g chicken, 40 g labneh, veg sticks', note='About 480 kcal and 55 g protein for him. The lightest breakfast.',
         steps=['Pack sliced chicken, labneh, vegetable sticks and pickles in a box.', "Add Dijon and za'atar."],
         prep=[('pack', 'Pack the box the night before', 'her', 'day_before', 'hands', 5, [], None)]),
    dict(id='BR4', name='Spinach-feta egg muffins', ar='مافن بيض بالسبانخ والفيتا', where='office', mins=2, tradition='Mediterranean', heat=0, ptype='eggs', ratio=0.6, batch=True,
         lines=[('Eggs', 6.25, 'pc', None), ('Feta, pasteurized', 37.5, 'g', None), ('Spinach', 62.5, 'g', None), ('Bell pepper', 62.5, 'g', None), ('Onion', 31.25, 'g', None), ('Parsley', 3, 'g', None),
                ('Black pepper', 1, 'g', None), ('Greek yogurt', 150, 'g', None), ('Guava or pear', 100, 'g', '1 piece of fruit')],
         her='3 muffins and 100 g yogurt (him 5 muffins and 150 g yogurt; 4 spare)', note='Batch of 12 on Friday (10 eggs, 60 g feta, 100 g spinach, 100 g peppers, 50 g onion, parsley, pepper), 180 °C for 20 min. Fridge 4 days, freezer 2 months. Eat cold or 40 sec in the microwave. The egg, feta and veg quantities are the whole batch of 12: him 5 muffins, her 3, 4 spare; the yogurt and fruit are his and hers for the day.',
         steps=['Whisk 10 eggs with the chopped spinach, peppers, onion, parsley and feta; season with pepper.', 'Fill a 12-cup muffin tin and bake at 180 °C for 20 min until set.', 'Cool and bag; eat cold or 40 sec in the microwave.'],
         prep=[('mix', 'Mix and fill the 12 muffin cups', 'her', 'friday', 'hands', 15), ('bake', 'Bake the muffins (180 °C, 20 min)', 'him', 'friday', 'oven', 20, ['mix'], 20), ('cool', 'Cool and bag the muffins', 'her', 'friday', 'hands', 5, ['bake'], None)]),
    dict(id='BR5', name='Menemen with feta and pul biber', ar='منمن بالفيتا', where='home', mins=10, tradition='Turkish', heat=2, ptype='eggs', ratio=0.5,
         lines=[('Eggs', 4, 'pc', None), ('Olive oil', 5, 'g', None), ('Tomato', 200, 'g', None), ('Green pepper', 80, 'g', None), ('Onion', 40, 'g', None), ('Feta, pasteurized', 30, 'g', None),
                ('Pul biber', 1, 'g', None), ('Parsley', 5, 'g', None), ('Roast chicken, cold', 100, 'g', 'on the side')],
         her='2 eggs, cooked until fully set', note='About 45 g protein. Set eggs for her while trying to conceive.',
         steps=['Sauté the onion and pepper in the oil 3 min.', 'Add the chopped tomato and cook 4 min until jammy.', 'Crack in the eggs, stir gently until fully set (hers completely set).', 'Top with feta, pul biber and parsley; cold chicken on the side.'],
         prep=[('cook', 'Cook the menemen', 'him', 'cook_day', 'burner', 10)]),
    dict(id='BR6', name='Ful, eggs and salata (carb and fiber day)', ar='فول وبيض وسلطة', where='home', mins=8, tradition='Egyptian', heat=1, ptype='legumes', ratio=0.67,
         lines=[('Ful medames, cooked', 150, 'g', 'from the freezer batch'), ('Cumin', 1, 'g', None), ('Lemon juice', 10, 'g', None), ('Garlic', 3, 'g', None), ('Olive oil', 5, 'g', None), ('Tahini', 10, 'g', None),
                ('Eggs', 3, 'pc', None), ('Domiati', 50, 'g', None), ('Tomato', 100, 'g', None), ('Cucumber', 100, 'g', None)],
         her='100 g ful, 1–2 eggs, salata', note='Counts as one of his measured carb days. Great for her fiber and folate.',
         steps=['Warm the ful with the cumin, garlic and lemon.', 'Fry or boil the eggs until set.', 'Top the ful with oil and tahini; serve with domiati and a tomato-cucumber salata.'],
         prep=[('cook', 'Warm the ful and cook the eggs', 'him', 'cook_day', 'burner', 8)]),
    dict(id='BR7', name='Kofta and eggs skillet', ar='كفتة وبيض في المقلاة', where='home', mins=10, tradition='Levantine', heat=2, ptype='eggs', ratio=0.5,
         lines=[('Mini kofta (beef mince)', 150, 'g', 'from the freezer: Adana extra or tenderloin trimmings', 'beef-mince'), ('Tomato', 150, 'g', None), ('Eggs', 2, 'pc', None), ('Parsley', 5, 'g', None), ('Chili flakes', 1, 'g', None)],
         her='75 g kofta and 1 egg, fully set', note='About 50 g protein. Uses the butcher\'s trimmings mince.',
         steps=['Brown the mini kofta in a pan 5 min (71 °C).', 'Add the chopped tomato; cook 3 min.', 'Crack in the eggs and cook until set (hers fully set).', 'Finish with parsley and chili flakes.'],
         prep=[('cook', 'Cook the kofta and eggs skillet', 'him', 'cook_day', 'burner', 10)]),
    dict(id='BR8', name='Herb omelette, labneh and cold chicken', ar='أومليت بالأعشاب ولبنة وفراخ', where='home', mins=8, tradition='Mediterranean', heat=0, ptype='eggs', ratio=0.5,
         lines=[('Eggs', 4, 'pc', None), ('Dill', 3, 'g', None), ('Parsley', 3, 'g', None), ('Chives', 3, 'g', None), ('Butter', 5, 'g', None), ('Feta, pasteurized', 30, 'g', None),
                ('Labneh', 60, 'g', None), ("Za'atar", 3, 'g', 'on the labneh'), ('Roast chicken, cold', 100, 'g', None), ('Cucumber', 100, 'g', 'big veg plate'), ('Tomato', 100, 'g', None), ('Carrots', 50, 'g', None)],
         her='2 eggs, 30 g labneh, veg', note='About 60 g protein.',
         steps=['Whisk the eggs with the chopped dill, parsley and chives.', 'Melt the butter and cook the omelette until set (hers fully set); fold in the feta.', "Serve with labneh and za'atar, cold chicken and a big vegetable plate."],
         prep=[('cook', 'Cook the omelette', 'him', 'cook_day', 'burner', 8)]),
]

SNACKS = [
    dict(id='SN1', name='Greek yogurt cup', ar='كوب زبادي يوناني', lines=[('Greek yogurt', 170, 'g', None), ('Cinnamon', 1, 'g', None)], note='About 150 kcal and 17 g protein (his serving of 170 g).', steps=['Spoon the yogurt into a cup and dust with cinnamon.'], tradition='Mediterranean'),
    dict(id='SN2', name='Two boiled eggs and cucumber', ar='بيضتان مسلوقتان وخيار', lines=[('Eggs, boiled', 2, 'pc', 'from the Friday batch'), ('Cucumber', 100, 'g', None)], note='About 150 kcal and 13 g protein.', steps=['Peel the boiled eggs and serve with cucumber.'], tradition='Egyptian'),
    dict(id='SN3', name='Chicken roll-ups', ar='لفائف فراخ', lines=[('Roast chicken breast, sliced', 80, 'g', None), ('Cucumber', 60, 'g', 'cut into sticks'), ('Dijon', 5, 'g', None)], note='About 130 kcal and 24 g protein.', steps=['Spread mustard on the chicken slices, roll around a cucumber stick.'], tradition='Modern'),
    dict(id='SN4', name='Roasted spiced chickpeas (40 g bag)', ar='حمص محمص بالتوابل', lines=[('Chickpeas, cooked (dried well before roasting)', 90, 'g', None, 'chickpeas-cooked'), ('Olive oil', 2, 'g', None), ('Smoked paprika', 0.8, 'g', None), ('Cumin', 0.5, 'g', None), ('Salt', None, 'to_taste', None)], note='About 150 kcal and 7 g protein per 40 g bag (roasted weight).', steps=['Batch on Saturday: dry the chickpeas, toss with oil and spices, air fryer 190 °C for 15–18 min.', 'Bag in 40 g portions.'], tradition='Levantine'),
    dict(id='SN5', name='Nuts (25 g bag)', ar='مكسرات', lines=[('Pistachios or almonds', 25, 'g', 'pre-bagged', 'pistachios')], note='About 150 kcal and 5 g protein.', steps=['Pre-bag 25 g portions on Friday.'], tradition='Generic'),
    dict(id='SN6', name='Cheese and fruit', ar='جبنة وفاكهة', lines=[('Domiati or feta, pasteurized', 40, 'g', None, 'domiati'), ('Guava or pear', 100, 'g', None)], note='About 180 kcal and 6 g protein.', steps=['Cube the cheese and serve with sliced fruit.'], tradition='Egyptian'),
]
