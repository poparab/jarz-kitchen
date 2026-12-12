# -*- coding: utf-8 -*-
"""Audit round 1 (W1-23): the Saturday-session components are real, referenced dishes.

apply(dishes, comps, per_portion) runs from build_seed.main() after the mise layers:
  * cmp-roasted-spiced-chickpeas and cmp-labneh get prep.session = 'saturday' (the Saturday card builds them from the week's plan);
  * the roasted-chickpea snack (dish-sn4) references the chickpea component instead of repeating its lines;
  * a labneh snack (dish-sn7: labneh + cucumber + za'atar) references cmp-labneh.
"""
import copy
from mise_components import LL


def apply(dishes, comps, per_portion):
    by = {d['id']: d for d in dishes}
    for cid in ('cmp-roasted-spiced-chickpeas', 'cmp-labneh'):
        comps[cid]['prep']['session'] = 'saturday'
    sn4 = by['dish-sn4']
    sn4['components'] = [{'role': 'crunch', 'componentId': 'cmp-roasted-spiced-chickpeas', 'qty': 120, 'unit': 'g',
                          'note': 'Saturday batch: 3 bags of 40 g (him 2, her 1)', 'noteAr': 'دفعة السبت: 3 أكياس 40 جم (هو 2، هي 1)'}]
    sn4['ingredients'] = []
    sn4['steps'] = [{'text': 'Saturday: make the roasted chickpea batch (see the component) and bag it in 40 g portions.', 'textAr': 'السبت: اعمل دفعة الحمص المحمّص (شوف المكوّن) وعبّيها في أكياس 40 جم.'}]
    tpl = by['dish-sn4']
    lines = LL('cucumber 150; zaatar 3; olive-oil 8')
    for l in lines:
        l['group'] = 'Plate'
    sn7 = copy.deepcopy(tpl)
    sn7.update(id='dish-sn7', name="Labneh with cucumber and za'atar", nameAr='لبنة بالخيار والزعتر', tradition='Levantine', proteinType='dairy', heat=0,
               summary='A 2-minute protein snack: strained labneh, cucumber sticks, za\'atar and a thread of oil. Labneh comes from the Saturday batch.',
               ingredients=lines, tags=['sprint01', 'snack', 'dairy'], splitNote='Him 80 g labneh, her 40 g. Quantities are for the table.',
               steps=[{'text': "Spread the labneh on a plate, sprinkle the za'atar and drizzle the oil.", 'textAr': 'افرد اللبنة في طبق ورش الزعتر وقطّر الزيت.'},
                      {'text': 'Serve with cucumber sticks.', 'textAr': 'قدّمها مع أصابع الخيار.'}],
               components=[{'role': 'side', 'componentId': 'cmp-labneh', 'qty': 120, 'unit': 'g', 'note': 'Strained labneh from the Saturday batch', 'noteAr': 'لبنة مصفّاة من دفعة السبت'}])
    sn7.update(per_portion(lines + LL('labneh 120')))
    dishes.append(sn7)
