import json,sys
ours=json.load(open('../jarz_kitchen/assets/seed/exercises.json',encoding='utf8'))
fed={e['id']:e for e in json.load(open('fed_raw/exercises.json',encoding='utf8'))}
M={ # ourId: (fedId, conf, note)
'box-squat':('Dumbbell_Squat_To_A_Bench','low','squat to bench; holds dumbbells, ours is bodyweight'),
'goblet-squat':('Goblet_Squat','high',''),
'leg-press':('Leg_Press','high',''),
'step-up':('Step-up_with_Knee_Raise','medium','bodyweight step-up'),
'split-squat-supported':('Split_Squats','low','unsupported bodyweight split squat'),
'leg-extension':('Leg_Extensions','high',''),
'leg-curl':('Seated_Leg_Curl','medium','seated machine leg curl'),
'calf-raise':('Standing_Dumbbell_Calf_Raise','low','holds dumbbells; ours bodyweight at wall'),
'db-rdl':('Stiff-Legged_Dumbbell_Deadlift','medium','dumbbell stiff-leg deadlift ~ RDL'),
'glute-bridge':('Butt_Lift_Bridge','medium','bodyweight bridge'),
'hip-thrust':('Barbell_Hip_Thrust','low','barbell version, same bench hip thrust form'),
'lateral-walk':('Monster_Walk','medium','banded lateral/monster walk'),
'donkey-kick':('Glute_Kickback','medium','all-fours kickback'),
'cable-pull-through':('Pull_Through','high',''),
'incline-pushup':('Incline_Push-Up','high',''),
'pushup':('Pushups','high',''),
'db-floor-press':('Dumbbell_Floor_Press','high',''),
'db-bench-press':('Dumbbell_Bench_Press','high',''),
'chest-press-machine':('Leverage_Chest_Press','high',''),
'pec-deck':('Butterfly','high','pec deck machine'),
'band-pull-apart':('Band_Pull_Apart','high',''),
'db-row':('One-Arm_Dumbbell_Row','high',''),
'seated-cable-row':('Seated_Cable_Rows','high',''),
'lat-pulldown':('Wide-Grip_Lat_Pulldown','high',''),
'chest-supported-row':('Leverage_Iso_Row','medium','plate-loaded row machine'),
'db-shoulder-press':('Seated_Dumbbell_Press','high',''),
'band-overhead-press':('Shoulder_Press_-_With_Bands','high',''),
'lateral-raise':('Side_Lateral_Raise','high',''),
'machine-shoulder-press':('Machine_Shoulder_Military_Press','high',''),
'face-pull':('Face_Pull','high',''),
'biceps-curl':('Dumbbell_Bicep_Curl','high',''),
'hammer-curl':('Hammer_Curls','high',''),
'triceps-pressdown':('Triceps_Pushdown','high',''),
'db-triceps-extension':('Seated_Triceps_Press','high','seated overhead dumbbell extension'),
'dead-bug':('Dead_Bug','high',''),
'plank':('Plank','high',''),
'side-plank-knees':('Side_Bridge','low','full side plank, ours from knees'),
'pallof-press':('Pallof_Press','medium','cable version'),
'farmer-carry':('Farmers_Walk','high',''),
'bike-easy':('Bicycling_Stationary','high',''),
'elliptical':('Elliptical_Trainer','high',''),
'rower-easy':('Rowing_Stationary','high',''),
'treadmill-walk':('Walking_Treadmill','high',''),
'arm-circles':('Arm_Circles','high',''),
'cat-cow':('Cat_Stretch','medium','cat half only'),
'hip-circles':('Standing_Hip_Circles','high',''),
'hamstring-stretch':('Chair_Leg_Extended_Stretch','medium','seated chair stretch'),
'chest-stretch':('Chest_And_Front_Of_Shoulder_Stretch','low','similar chest stretch, not doorway'),
'quad-stretch':('Quad_Stretch','medium',''),
}
none={'sit-to-stand','shadow-boxing','wall-sit','clamshell','wall-pushup','knee-pushup','band-row','band-pulldown','band-curl','bird-dog','wall-plank','knee-plank','march-in-place','step-touch','brisk-walk','incline-treadmill-walk','thoracic-rotation','diaphragm-breathing','hip-hinge','water-walking','water-walking-arms','kickboard-kicks','pull-buoy-arms','breaststroke-laps','freestyle-laps','aqua-jogging','backstroke-easy','water-leg-swings','wall-flutter-kick'}
out={};bad=0
for e in ours:
    k=e['id'][3:]
    if k in M:
        f,c,n=M[k]
        if f not in fed or len(fed[f]['images'])<1: print('BAD',e['id'],f); bad+=1; continue
        out[e['id']]={'fedId':f,'fedName':fed[f]['name'],'confidence':c,'note':n}
    elif k in none: out[e['id']]={'fedId':None,'fedName':None,'confidence':'none','note':'no suitable free-exercise-db match'}
    else: print('UNHANDLED',e['id']); bad+=1
json.dump(out,open('exercise_map.json','w',encoding='utf8'),indent=1,ensure_ascii=False)
print(len(out),sum(1 for v in out.values() if v['fedId']),bad)
