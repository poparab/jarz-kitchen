import json,os
from PIL import Image,ImageDraw
base=os.path.dirname(os.path.abspath(__file__)); g=os.path.join(base,'..','media','exercises')
ours={e['id']:e['name'] for e in json.load(open(os.path.join(base,'..','jarz_kitchen/assets/seed/exercises.json'),encoding='utf8'))}
ids=sorted(f[:-4] for f in os.listdir(g) if f.endswith('.gif'))
cols=8;tw,th=196,170;rows=(len(ids)+cols-1)//cols
S=Image.new('RGB',(cols*tw,rows*th),'white');d=ImageDraw.Draw(S)
for n,i in enumerate(ids):
    im=Image.open(os.path.join(g,i+'.gif')).convert('RGB');im.thumbnail((tw-6,th-34))
    x,y=(n%cols)*tw,(n//cols)*th;S.paste(im,(x+3,y+2))
    d.text((x+3,y+th-30),ours[i][:32],fill='black');d.text((x+3,y+th-17),i[3:30],fill='gray')
S.save(os.path.join(base,'exercise_contact.jpg'),quality=80);print(S.size)
