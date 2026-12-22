"""Collect source text for each verse in content/verses.txt, for writing and checking notes.

Needs: diatheke with the MHCC module, WEB.json BSB.json KJV.json as arguments, and a clone of
BibleAquifer/AquiferOpenStudyNotes in $AQUIFER.
"""
import sys
ROOT=__import__("os").path.dirname(__import__("os").path.dirname(__import__("os").path.abspath(__file__)))
import json,re,subprocess,os,html,glob
from concurrent.futures import ThreadPoolExecutor
W=json.load(open(sys.argv[1]))
names={b['id']:b['name'] for b in W['books']}; order=[b['id'] for b in W['books']]
refs=[]
for l in open(ROOT+'/content/verses.txt'):
    t,r=l.strip().split(': ',1)
    for x in r.split(', '):
        b,cv=x.split(); c,v=map(int,cv.split(':')); refs.append((t,b,c,v))
assert len({r[1:] for r in refs})==len(refs)
bib={n:{(b['id'],c['chapter'],v['verse']):v['text'] for b in json.load(open(p))['books'] for c in b['chapters'] for v in c['verses']} for n,p in dict(web=sys.argv[1],bsb=sys.argv[2],kjv=sys.argv[3]).items()}
def mh(b,c,v):
    for w in range(v,0,-1):
        o=subprocess.run(['diatheke','-b','MHCC','-f','plain','-k',f'{names[b]} {c}:{w}'],capture_output=True,text=True).stdout
        o=re.sub(r'^[^:]+:\d+:','',o).replace('(MHCC)','').strip()
        if len(o)>150: return w,re.sub(r'\s+',' ',o)
    return 0,''
stop=set('the a an and of to in i he you your his is are that be for with not my me it who will shall have has him we our as but on do they them all'.split())
def pick(t,verse,n=620):
    s=re.split(r'(?<=[.?!])\s+',t); k={w for w in re.findall(r'[a-z]+',verse.lower())}-stop
    sc=[len(k&set(re.findall(r'[a-z]+',x.lower())))/ (len(x)**.3+1) for x in s]
    best=max(range(len(s)),key=lambda i:sum(sc[i:i+4])); o=''
    for x in s[best:]:
        if len(o)+len(x)>n and o: break
        o+=x+' '
    return o
notes={}
def strip(h):
    h=re.sub(r'</(p|li|h\d)>','\n',h); h=re.sub(r'<[^>]+>','',h); return re.sub(r'\n{2,}','\n',html.unescape(h)).strip()
def ty(b,c,v):
    i=order.index(b)+1
    if i not in notes: notes[i]=json.load(open(glob.glob(os.environ['AQUIFER']+f'/eng/json/{i:02d}.content.json')[0]))
    out=[]
    for x in notes[i]:
        for p in x['associations']['passage']:
            k=lambda r:(int(r[2:5]),int(r[5:8]))
            if int(p['start_ref'][:2])%100 and p['start_ref_usfm'].startswith(b) and k(p['start_ref'])<=(c,v)<=k(p['end_ref']):
                s,e=k(p['start_ref']),k(p['end_ref']); out.append(((e[0]-s[0])*200+e[1]-s[1],x['title'],strip(x['content'])))
    return sorted(out)
with ThreadPoolExecutor(8) as ex: M=list(ex.map(lambda r:mh(*r[1:]),refs))
res=[]
for (t,b,c,v),(w,m) in zip(refs,M):
    k=(b,c,v); T=ty(b,c,v)
    res.append(dict(topic=t,book=b,ch=c,v=v,ref=f"{'Psalm' if b=='PSA' else names[b]} {c}:{v}",text={n:bib[n][k] for n in bib},tyndale=T[0][1:] if T else None,span=T[0][0] if T else None,mh=pick(m,bib['kjv'][k]+' '+bib['web'][k])))
json.dump(res,open(ROOT+'/content/gathered.json','w'),ensure_ascii=False,indent=0)
print('no MH',[r['ref'] for r in res if not r['mh']],'no Tyndale',[r['ref'] for r in res if not r['tyndale']],'long T',[(r['ref'],r['span'],len(r['tyndale'][1])) for r in res if r['tyndale'] and (r['span']>8 or len(r['tyndale'][1])>1200)])
