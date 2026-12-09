import json,sys,time
import wiki_search as w
c=json.load(open(sys.argv[1],encoding='utf8'))
for did,v in list(c.items()):
    if v: continue
    time.sleep(1.2)
    c[did]=w.search((did,w.Q[did]))[1]
json.dump(c,open(sys.argv[1],'w',encoding='utf8'),indent=1,ensure_ascii=False)
print(sum(1 for v in c.values() if not v),'still empty')
