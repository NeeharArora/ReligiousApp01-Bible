"""Build the app's and the widget's bundled content.

Usage: build_assets.py WEB.json BSB.json [KJV.json] (files made by usfm2json.py)
Reads content/passages and content/left_out.txt (see whole_bible.py), content/notes.txt (our notes) and content/gathered.json (made by gather.py).
If the KJV file changes, copy its new size and hash into lib/src/data/bible.dart.
"""
from card_text import card_text
import json,os,hashlib,re,sys
R=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WEB,BSB,KJV=(sys.argv[1:]+[None])[:3]
g=json.load(open(R+'/content/gathered.json'))
notes=dict(l.rstrip('\n').split('|',1) for l in open(R+'/content/notes.txt'))
os.makedirs(R+'/assets/bibles',exist_ok=True); os.makedirs(R+'/ios/VerseWidget',exist_ok=True)
def layout(v):
    # How the publisher sets the verse: [gap before it, then for each line: where it starts, its indent, gap before it].
    # None for a plain verse. Refuses lines that change the wording.
    lines=v.get('lines') or []; out=[int(bool(v.get('gap')))]; t=''
    for i,l in enumerate(lines):
        if i and not l.get('joined'): t+=' '
        out+=[len(t.encode('utf-16-le'))//2,l['level'],int(bool(i and l.get('gap')))]; t+=l['text']
        assert l['text'] and 0<=l['level']<=3,v
    assert not lines or t==v['text'],v
    return out if out!=[0] else None
def compact(src,out):
    # {"name":..,"books":{"GEN":[[verse,...],...]}}; the index in each list is the chapter or verse number minus one.
    # "layout" holds poetry lines and paragraph breaks by verse, see layout().
    # "titles" holds the psalm titles by psalm number; "notes" explains verses that are empty in this Bible.
    d=json.load(open(src)); B={}; T={}; N={}; L={}
    for b in d['books']:
        cs=[]
        for c in b['chapters']:
            vs=['']*max(v['verse'] for v in c['verses'])
            for v in c['verses']:
                vs[v['verse']-1]=v['text']
                if layout(v): L[f"{b['id']} {c['chapter']}:{v['verse']}"]=layout(v)
                if v.get('note'): N[f"{b['id']} {c['chapter']}:{v['verse']}"]=v['note']
            if c.get('title'): T[str(c['chapter'])]=c['title']
            cs.append(vs)
        B[b['id']]=cs
    s=json.dumps({'name':d['translation'],'license':d['license'],'source':d['source'],'titles':T,'notes':N,**({'layout':L} if L else {}),'books':B},ensure_ascii=False,separators=(',',':')).encode()
    open(out,'wb').write(s); return len(s),hashlib.sha256(s).hexdigest()
print('web',compact(WEB,R+'/assets/bibles/web.json')); print('bsb',compact(BSB,R+'/assets/bibles/bsb.json'))
if KJV: os.makedirs(R+'/downloads',exist_ok=True); print('kjv',compact(KJV,R+'/downloads/kjv.json'))
# a study note that only sends the reader to another note is no use on a card
pointer=lambda t: len(t)<80 and re.search(r': (See|Compare|Refer to|Like) ',t)
out=[];wid=[]
import random
random.Random(7).shuffle(g)  # mixes topics so neighbouring cards differ; fixed seed keeps the order stable
for r in g:
    k=f"{r['book']} {r['ch']}:{r['v']}"; i=f"{r['book']}-{r['ch']}-{r['v']}"
    e=dict(id=i,book=r['book'],chapter=r['ch'],verse=r['v'],ref=r['ref'],topic=r['topic'],note=notes[k])
    if r['tyndale'] and r['span']<=15 and not pointer(r['tyndale'][1]): e['study']={'title':r['tyndale'][0].replace('Psalms ','Psalm '),'text':r['tyndale'][1]}
    out.append(e); wid.append(dict(id=i,ref=r['ref'],topic=r['topic'],web=card_text(r['text']['web']),bsb=card_text(r['text']['bsb'])))
assert all(w['web'] and w['bsb'] for w in wid)
json.dump(out,open(R+'/assets/verses.json','w'),ensure_ascii=False,indent=1)
json.dump(wid,open(R+'/ios/VerseWidget/verses.json','w'),ensure_ascii=False,indent=1)
from whole_bible import build
build(WEB,BSB,wid)
print(len(out),'with study note',sum('study' in e for e in out),'longest',max((len(w['bsb']),w['ref']) for w in wid),max((len(e['study']['text']),e['ref']) for e in out if 'study' in e))
