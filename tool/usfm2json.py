"""Convert an eBible.org USFM folder into the app's Bible JSON. Usage: usfm2json.py DIR OUT NAME SOURCE [names-from.json]"""
import sys,re,json,glob,os
src,out,name,source,ref=sys.argv[1:6]
refb={b['id']:b for b in json.load(open(ref))['books']}
books=[]
PARA=re.compile(r'\\(q\d?|m|p|pmo|pi\d?|mi|nb|li\d?|qr|qa|qc|b|pc|pm|pmr|pmc)(?=\s|$)')
def clean(t):
    t=re.sub(r'\\(f|x|fe)\s.*?\\\1\*','',t,flags=re.S)
    t=re.sub(r'\\\+?w\s+([^|\\]*?)(\|[^\\]*)?\\\+?w\*',r'\1',t)
    t=PARA.sub(' ',t)
    t=re.sub(r'\\\+?(wj|nd|add|it|qs|tl|bk|sc)(\*|\s)','',t).replace('¶','')
    return re.sub(r'\s+',' ',t).strip()
left=set()
for f in sorted(glob.glob(src+'/*.usfm')):
    s=open(f,encoding='utf-8-sig').read()
    bid=re.search(r'\\id (\w+)',s).group(1)
    if bid not in refb: continue
    # headings, cross-reference lines and titles are not verse text
    s=re.sub(r'(?m)^\\(s\d?|r|ms\d?|mr|sr|qa|sp|h|toc\d|mt\d?|id|ide|rem|cl|cp)\b.*$','',s)
    chs=[]
    parts=re.split(r'\\c (\d+)',s)[1:]
    for n,body in zip(parts[::2],parts[1::2]):
        ch={'chapter':int(n)}
        d=re.search(r'(?m)^\\d (.*)$',body)
        if d: ch['title']=clean(d.group(1))
        body=re.sub(r'(?m)^\\d .*$','',body)
        vs=[]
        vp=re.split(r'\\v (\d+(?:-\d+)?)\s',body)[1:]
        for v,t in zip(vp[::2],vp[1::2]):
            t=clean(t); left|=set(re.findall(r'\\\S+',t)); vs.append({'verse':int(v.split('-')[0]),'text':t})
        ch['verses']=vs; chs.append(ch)
    r=refb[bid]; books.append({'id':bid,'name':r['name'],'testament':r['testament'],'order':r['order'],'chapters':chs})
books.sort(key=lambda b:b['order'])
json.dump({'translation':name,'language':'en','license':'Public Domain','source':source,'books':books},open(out,'w'),ensure_ascii=False,separators=(',',':'))
R=lambda bs:{(b['id'],c['chapter'],v['verse']):v['text'] for b in bs for c in b['chapters'] for v in c['verses']}
a,b=R(books),R(refb.values())
print(len(books),sum(len(x['chapters']) for x in books),len(a),'markers left',left)
print('missing vs ref',[k for k in b if k not in a][:20],'extra',[k for k in a if k not in b][:20],'empty',[k for k in a if not a[k]])
for k in [('JHN',3,16),('PSA',23,1),('PSA',119,1),('GEN',1,1),('ROM',8,28),('MAT',6,33)]: print(k,a[k])
