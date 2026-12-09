import json,sys,os,time,urllib.request,io,concurrent.futures as cf
from PIL import Image,ImageDraw
raw=sys.argv[2];c=json.load(open(sys.argv[1],encoding='utf8'))
valid={x['id'] for x in json.load(open(r'E:/Abdelrahman Mamdouh/Claude/Diet/app/jarz_kitchen/assets/seed/dishes.json',encoding='utf8'))}
used=set();pick=[]
for did,l in c.items():
    if did not in valid: continue
    k=0
    for x in l:
        if x['title'] in used: continue
        used.add(x['title']);pick.append((did,k,x));k+=1
        if k==2:break
def dl(t):
    did,k,x=t;fn=os.path.join(raw,f'{did}__{k}.jpg')
    if os.path.exists(fn):return
    for i in range(4):
        try:
            time.sleep(0.4)
            b=urllib.request.urlopen(urllib.request.Request(x['url'],headers={'User-Agent':'JarzKitchenPhotoFetcher/1.0 (personal recipe app)'}),timeout=60).read()
            Image.open(io.BytesIO(b)).convert('RGB').save(fn,quality=92);return
        except Exception as e: time.sleep(3+i*3)
with cf.ThreadPoolExecutor(4) as ex: list(ex.map(dl,pick))
json.dump([(d,k,x) for d,k,x in pick],open(os.path.join(raw,'_pick.json'),'w',encoding='utf8'),ensure_ascii=False)
names={x['id']:x['name'] for x in json.load(open(r'E:/Abdelrahman Mamdouh/Claude/Diet/app/jarz_kitchen/assets/seed/dishes.json',encoding='utf8'))}
old=json.load(open(sys.argv[3],encoding='utf8'))
files=[(d,k) for d,k,_ in pick if not old.get(d) and os.path.exists(os.path.join(raw,f'{d}__{k}.jpg'))]
T=180;cols=8;per=32
for n in range(0,len(files),per):
    ch=files[n:n+per];rows=(len(ch)+cols-1)//cols
    S=Image.new('RGB',(cols*T,rows*(T+30)),'white');dr=ImageDraw.Draw(S)
    for i,(d,k) in enumerate(ch):
        im=Image.open(os.path.join(raw,f'{d}__{k}.jpg'));w,h=im.size;s=min(w,h);im=im.crop(((w-s)//2,(h-s)//2,(w-s)//2+s,(h-s)//2+s)).resize((T,T))
        x,y=(i%cols)*T,(i//cols)*(T+30);S.paste(im,(x,y))
        dr.text((x+2,y+T+1),f'{d[5:][:24]}.{k}',fill='black');dr.text((x+2,y+T+13),names[d][:28].encode('ascii','replace').decode(),fill='blue')
    S.save(rf'E:/Abdelrahman Mamdouh/Claude/Diet/app/media_tools/contact_wiki_{n//per+5}.jpg',quality=85)
print(len(pick),len(files))
