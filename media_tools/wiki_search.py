import json,re,sys,time,html,urllib.request,urllib.parse,concurrent.futures as cf
API='https://commons.wikimedia.org/w/api.php'
UA='JarzKitchenPhotoFetcher/1.0 (personal recipe app)'
Q={
'dish-a3':'shish tawook','dish-lib-main-001':'shish taouk plate','dish-lib-main-029':'chicken souvlaki','dish-a4':'gambas al ajillo',
'dish-a5':'piri piri chicken','dish-scout-frango-piri-piri':'frango piri piri grilled','dish-a6':'adana kebab','dish-lib-main-038':'adana kebap plate',
'dish-scout-adana-kebab':'adana kebab skewer','dish-a7':'pollo a la brasa','dish-scout-pollo-a-la-brasa':'peruvian rotisserie chicken',
'dish-b1':'seafood soup','dish-b3':'joojeh kabab','dish-scout-joojeh-kabab':'joojeh kabab','dish-b5':'bulgogi','dish-scout-bulgogi':'bulgogi lettuce wrap',
'dish-b6':'tandoori chicken','dish-scout-tandoori-chicken':'tandoori chicken plate','dish-scout-tandoori-prawns':'tandoori prawns',
'dish-b7':'yakitori','dish-scout-momo-yakitori':'yakitori chicken thigh','dish-scout-teba-shio':'tebasaki chicken wings',
'dish-br5':'menemen','dish-lib-light-020':'menemen turkish eggs','dish-br6':'ful medames','dish-lib-light-012':'ful medames bowl',
'dish-lib-main-021':'shakshuka','dish-lib-main-024':'kofta kebab grilled','dish-lib-main-002':'kofta kebab lamb','dish-lib-main-003':'kafta kebab',
'dish-lib-main-033':'keftedes greek meatballs','dish-lib-main-031':'greek salad','dish-lib-light-033':'greek salad',
'dish-lib-main-035':'avgolemono soup','dish-lib-soup-149':'avgolemono soup','dish-lib-main-034':'gyro plate','dish-lib-main-151':'shrimp saganaki',
'dish-lib-main-040':'iskender kebab','dish-lib-main-041':'biber dolmasi stuffed peppers','dish-lib-main-044':'hunkar begendi',
'dish-lib-main-046':'chicken tagine preserved lemon olives','dish-lib-main-048':'kefta tagine eggs','dish-lib-main-049':'fish tagine',
'dish-lib-main-051':'grilled shrimp skewers','dish-lib-main-057':'osso buco gremolata','dish-lib-main-058':'beef tagliata arugula',
'dish-lib-main-061':'pollo alla cacciatora','dish-lib-main-062':'caprese salad','dish-lib-main-063':'cioppino','dish-lib-main-064':'parmigiana di melanzane',
'dish-lib-main-069':'rack of lamb herb crusted','dish-lib-main-070':'ratatouille','dish-lib-main-075':'sole meuniere','dish-lib-main-079':'paella',
'dish-lib-main-080':'gazpacho','dish-lib-main-084':'beef fajitas','dish-lib-main-085':'chicken fajitas','dish-lib-main-087':'tacos al pastor',
'dish-lib-main-088':'chicken tinga tacos','dish-lib-main-090':'chili con carne','dish-lib-main-091':'camarones a la diabla','dish-lib-main-093':'churrasco chimichurri',
'dish-a2':'steak chimichurri','dish-scout-chimichurri-steak':'chimichurri steak','dish-lib-main-094':'ribeye steak chimichurri',
'dish-lib-main-096':'feijoada','dish-lib-main-108':'chicken teriyaki','dish-lib-main-114':'beef pho','dish-lib-soup-153':'pho bo',
'dish-lib-main-117':'summer rolls','dish-lib-main-123':'yum nuea thai beef salad','dish-lib-main-124':'thai green curry chicken',
'dish-lib-main-135':'buffalo wings','dish-lib-main-139':'spatchcock roast chicken','dish-lib-main-140':'whole roasted sea bass',
'dish-lib-main-143':'zucchini boats stuffed','dish-lib-main-149':'baked sea bream','dish-a1':'sea bream grilled whole',
'dish-lib-main-159':'pan seared steak herb butter','dish-lib-main-160':'grilled ribeye steak','dish-lib-main-164':'lamb chops rosemary',
'dish-lib-main-052':'mechoui lamb','dish-lib-main-043':'kuzu tandir','dish-lib-main-133':'beef short ribs',
'dish-lib-light-013':'hummus plate','dish-lib-light-008':'meze plate','dish-lib-light-010':'labneh','dish-lib-light-018':'omelette',
'dish-lib-light-021':'cloud eggs','dish-lib-soup-151':'minestrone','dish-lib-soup-152':'harira','dish-lib-soup-148':'lentil soup',
'dish-lib-snack-017':'hummus cucumber','dish-lib-snack-020':'caprese skewers','dish-lib-snack-043':'grilled halloumi',
'dish-lib-snack-041':'dukkah','dish-sn4':'roasted chickpeas','dish-b2':'lamb chops grilled','dish-lib-main-025':'egyptian kebab','dish-lib-main-005':'musakhan',
'dish-lib-main-022':'sayadeya fish','dish-lib-main-130':'five spice chicken','dish-lib-main-099':'colombian churrasco','dish-lib-main-100':'pebre',
'dish-lib-main-012':'zaatar chicken','dish-lib-main-004':'kebab halabi','dish-lib-main-006':'fatteh chickpeas',
'dish-scout-kofta-el-hati':'kofta tahini','dish-scout-singari-sea-bass':'sea bass tahini','dish-scout-lebanese-lemon-garlic-chicken':'lemon garlic chicken',
'dish-scout-tavuk-sis':'tavuk sis','dish-scout-kabab-koobideh':'kabab koobideh','dish-scout-anticuchos-de-lomo':'anticuchos',
'dish-scout-ojingeo-gui':'grilled squid korean','dish-scout-pollo-asado':'pollo asado','dish-scout-carne-asada':'carne asada',
'dish-scout-katmis-mtsvadi':'mtsvadi','dish-scout-chermoula-lamb-chops':'lamb chops grilled','dish-scout-ras-el-hanout-lamb':'lamb chops grilled',
'dish-scout-crying-tiger-beef':'crying tiger beef','dish-scout-gai-yang':'gai yang','dish-scout-churrasco-na-brasa':'churrasco brazilian',
'dish-b4':'chermoula fish','dish-x1':'pulled beef tacos','dish-lib-main-034':'gyros plate','dish-lib-main-153':'garlic butter chicken',
'dish-br1':'egg feta plate','dish-lib-main-011':'maqluba','dish-lib-main-115':'bun bo hue','dish-lib-main-146':'lamb bowl',
}
OK=re.compile(r'^(CC0|Public domain|PD|CC BY(-SA)?( \d(\.\d)?)?( .*)?)$',re.I)
BAD=re.compile(r'pork|bacon|wine|beer|cabbage|slaw|okra|mushroom|menu|restaurant|shop|market|logo|map|diagram|poster|packag|raw|butcher|sausage|ham\b|prosciutto|chorizo',re.I)
def api(p):
    p['format']='json'
    u=API+'?'+urllib.parse.urlencode(p)
    for i in range(4):
        try:
            return json.load(urllib.request.urlopen(urllib.request.Request(u,headers={'User-Agent':UA}),timeout=40))
        except Exception as e: time.sleep(2+i*2)
    return {}
def strip(s): return html.unescape(re.sub('<[^>]+>','',s or '')).strip()
def search(item):
    did,q=item;time.sleep(0.3)
    r=api(dict(action='query',generator='search',gsrsearch=q+' filetype:bitmap',gsrnamespace=6,gsrlimit=12,prop='imageinfo',iiprop='url|extmetadata|size|mime',iiurlwidth=1200))
    out=[]
    for p in sorted(r.get('query',{}).get('pages',{}).values(),key=lambda p:p.get('index',0)):
        ii=(p.get('imageinfo') or [{}])[0];m=ii.get('extmetadata',{})
        lic=strip(m.get('LicenseShortName',{}).get('value'))
        if not OK.match(lic) or ii.get('mime') not in('image/jpeg','image/png'):continue
        if min(ii.get('width',0),ii.get('height',0))<800:continue
        if BAD.search(p['title']+' '+strip(m.get('ImageDescription',{}).get('value'))[:200]):continue
        out.append(dict(title=p['title'],page=ii['descriptionurl'],url=ii.get('thumburl') or ii['url'],author=strip(m.get('Artist',{}).get('value'))[:80] or 'Unknown',licence=lic,licenceUrl=strip(m.get('LicenseUrl',{}).get('value')),query=q,w=ii['width'],h=ii['height']))
    return did,out
if __name__=='__main__':
    with cf.ThreadPoolExecutor(4) as ex: res=dict(ex.map(search,Q.items()))
    json.dump(res,open(sys.argv[1],'w',encoding='utf8'),indent=1,ensure_ascii=False)
    print(len(res),sum(1 for v in res.values() if v))
