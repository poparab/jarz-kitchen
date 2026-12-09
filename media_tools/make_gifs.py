import json,os,io,sys,time,urllib.request
from concurrent.futures import ThreadPoolExecutor
from PIL import Image
base=os.path.dirname(os.path.abspath(__file__))
raw=os.path.join(base,'fed_raw','img'); out=os.path.abspath(os.path.join(base,'..','media','exercises'))
os.makedirs(raw,exist_ok=True); os.makedirs(out,exist_ok=True)
fed={e['id']:e for e in json.load(open(os.path.join(base,'fed_raw','exercises.json'),encoding='utf8'))}
M=json.load(open(os.path.join(base,'exercise_map.json'),encoding='utf8'))
U='https://raw.githubusercontent.com/yuhonas/free-exercise-db/main/exercises/'
def get(p):
    dst=os.path.join(raw,p.replace('/','__'))
    if os.path.exists(dst): return dst
    for i in range(4):
        try:
            b=urllib.request.urlopen(urllib.request.Request(U+p,headers={'User-Agent':'dl'}),timeout=30).read()
            open(dst,'wb').write(b); return dst
        except Exception as e: time.sleep(1+i)
    raise RuntimeError(p)
def build(item):
    oid,v=item
    ims=[Image.open(get(p)).convert('RGB') for p in fed[v['fedId']]['images']]
    for w in (480,400,340):
        fr=[i.resize((w,round(i.height*w/i.width)),Image.LANCZOS) for i in ims]
        fr=[f.quantize(128,method=Image.Quantize.MEDIANCUT,dither=Image.Dither.NONE) for f in fr]
        seq=fr if len(fr)<2 else fr  # start,end loop alternates
        dst=os.path.join(out,oid+'.gif')
        seq[0].save(dst,save_all=True,append_images=seq[1:],duration=700,loop=0,optimize=True,disposal=1)
        if os.path.getsize(dst)<=250*1024: break
    return oid,os.path.getsize(dst),w,len(ims)
items=[(k,v) for k,v in M.items() if v['fedId']]
with ThreadPoolExecutor(8) as ex:
    # prefetch
    list(ex.map(get,[p for k,v in items for p in fed[v['fedId']]['images']]))
    res=list(ex.map(build,items))
for r in res:
    if r[1]>250*1024 or r[3]<2: print('NOTE',r)
print(len(res),sum(r[1] for r in res))
