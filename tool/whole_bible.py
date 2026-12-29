"""The cards for the whole Bible, from content/passages and content/left_out.txt.

Writes assets/cards.json (which verses have a card, and the note of every
passage) and ios/VerseWidget/whole.jsonl, one verse per line, with the verses
that make sense by themselves. Called by build_assets.py.
"""
import json,os,random,re
from math import gcd
from card_text import card_text
R=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# Laws, lists, measures and family trees: fine to swipe through, puzzling alone.
DRY={'LEV':range(1,28),'NUM':[*range(1,6),*range(7,11),*range(15,20),*range(25,37)],'EXO':range(21,41),
     'DEU':[1,2,3,7,9,*range(12,27)],'JOS':range(12,23),'JDG':range(1,22),'1KI':[4,*range(6,8)],'1CH':[*range(1,16),*range(18,28)],
     '2CH':[*range(2,5),*range(8,12)],'EZR':[2,8,10],'NEH':[3,7,10,11,12],'EZK':[*range(4,12),*range(15,17),*range(19,33),*range(38,49)],'ISA':[*range(13,24),34],'JER':range(46,53),'OBA':[1],'NAM':[2,3],'GEN':[5,10,36]}
OPENS_MIDWAY=re.compile(r"^[“‘]*(He|She|They|It|His|Her|Their|Its|These|Those|Then|This|That|So|But|And|For|Therefore|Also|Thus|There|When|After|Now|Moreover|Him|Them|Again|Meanwhile|Afterward|Likewise|As|If|Next|One|Another|Others|Some|Yet|Nevertheless|However|Because|While|You will say|No,|Only|Surely they|I likewise|Or|Whether|Both|Indeed|Out|From|Whose|Which|Who (?!is|can|are|has))\b")
KNOWN=set('''God LORD Lord Jesus Christ Israel Holy Spirit Son Father Zion Jerusalem Almighty Most High King David Moses
Abraham Jacob Isaac I O Scripture Scriptures Savior Messiah Lamb Word Man Peter Paul John Mary Egypt Gentiles Jews Yes No My Our Your
Judah Sabbath Law Gospel Good News Alpha Omega Amen Selah Armies'''.split())
UNFIT=re.compile(r'\b(breasts?|census|cubits?|shekels?|daric|talents?|circumcis\w+|womb|concubine\w*|naked\w*|drunk\w*|blood\w*|dung|menstru\w*|buried|died|gave up the spirit|slept with his|desolat\w+|ransack\w*|swept away|idols?|harlot\w*|wine|curse[ds]?|hate[ds]?|vomit|corrupt\w*|destroy\w*|devour\w*|wrath|pain|wound\w*|incurable|terrors?|terrified|woe|mourn\w*|misery|despise\w*|shame\w*|reject\w*|forsaken|adversar\w*|enem(?:y|ies)|liars?|lies|lying|oppress\w*|dread\w*|strike|strikes|struck|smite|punish\w*|condemn\w*|perish\w*|anger|angry|plagues?|captiv\w*|wicked\w*|evildoers?|sinners?|drive (?:them )?out|destruction|burnt|Hades|bury|tombs?|beast|evil|violen\w*|overthr\w+|hunts?|snares?|traps?|pits?|terrible|wailing|gnash\w*|mock\w*|robbe\w*|robs?|broken in pieces|crush\w*|trample\w*|scatter\w*|torn|tear (?!s)|bonds|deceit\w*|rebel\w*|demons?|satan|devil|tremble|chariots?|horsemen|sword|spear|arrows?|war|battle|slaves?|barren|virgin\w*)\b',re.I)
# In stories, a verse without God, Jesus or a prayer in it says little alone.
STORY='GEN EXO NUM DEU JOS RUT 1SA 2SA 1KI 2KI 1CH 2CH EZR NEH EST JON DAN MAT MRK LUK JHN ACT'.split()
WEIGHT=re.compile(r'\b(God|LORD|Lord|Jesus|Christ|Spirit|Father|pray\w*|bless\w*|love[ds]?|faith|believe\w*|heaven|peace|joy|mercy|forgiv\w*)\b')
HISTORY='GEN EXO NUM DEU JOS RUT 1SA 2SA 1KI 2KI 1CH 2CH EZR NEH EST ACT'.split()

def strangers(text):
    """How many unfamiliar names stand inside the sentences."""
    inner=re.findall(r"(?<![.!?:“‘] )(?<![“‘—])(?<!^)\b[A-Z][a-z]+",text)
    return len({w for w in inner if w not in KNOWN})

def stands_alone(book,chapter,web,bsb):
    if chapter in DRY.get(book,()) or OPENS_MIDWAY.match(web) or UNFIT.search(web): return False
    if strangers(web)>(1 if book in HISTORY else 2): return False
    if book in HISTORY and re.search(r'\b(hundred|thousand|years old|cities|sons of|the son of)\b',web): return False
    if book in STORY and not WEIGHT.search(web): return False
    return all(35<=len(t)<=180 and card_text(t)==t and re.search(r'[.!?][”’]*$',t) for t in (web,bsb))

def build(WEB,BSB,picked):
    def texts(p): return {b['id']:{c['chapter']:{v['verse']:v['text'] for v in c['verses']} for c in b['chapters']} for b in json.load(open(p))['books']}
    web,bsb=texts(WEB),texts(BSB)
    marks={}
    for l in open(R+'/content/left_out.txt'):
        if l[0]!='#':
            m,b,cv=l.split(); c,v=map(int,cv.split(':')); marks[b,c,v]=m
    shown=[]; books={}
    for b,chapters in web.items():
        notes=[]
        for l in open(f'{R}/content/passages/{b}.txt'):
            place,note=l.rstrip('\n').split('|',1); c,s=place.split()[1].split(':'); a,z=s.split('-'); notes.append([int(c),int(a),int(z),note])
        covered={(c,v) for c,a,z,_ in notes for v in range(a,z+1)}
        off=[]
        for c,vs in chapters.items():
            for v in range(1,max(vs)+1):
                if not vs.get(v) or marks.get((b,c,v))=='X': off.append([c,v])
                else:
                    assert (c,v) in covered,(b,c,v); shown.append((b,c,v))
        books[b]={'verses':[max(chapters[c]) for c in sorted(chapters)],'off':off,'notes':notes}
    # "For you" takes steps of about 0.618 of the Bible, so that neighbours come
    # from different books and every verse comes once.
    n=len(shown); step=round(n*.618034)
    while gcd(step,n)>1: step+=1
    place={shown[i*step%n]:i for i in range(n)}
    names={r['id']:r for r in picked}
    alone=[]
    for b,c,v in shown:
        i=f'{b}-{c}-{v}'
        if marks.get((b,c,v)): continue
        if i in names: alone.append((b,c,v)); continue
        t=bsb[b].get(c,{}).get(v)
        if t and stands_alone(b,c,web[b][c][v],t): alone.append((b,c,v))
    random.Random(7).shuffle(alone)
    from_books=json.load(open(R+'/content/book_names.json'))
    with open(R+'/ios/VerseWidget/whole.jsonl','w') as f:
        for b,c,v in alone:
            i=f'{b}-{c}-{v}'
            w=names.get(i) or dict(id=i,ref=f"{'Psalm' if b=='PSA' else from_books[b]} {c}:{v}",topic='',web=card_text(web[b][c][v]),bsb=card_text(bsb[b][c][v]))
            f.write(json.dumps({**w,'place':place[b,c,v]},ensure_ascii=False,separators=(',',':'))+'\n')
    json.dump({'step':step,'daily':[f'{b}-{c}-{v}' for b,c,v in alone],'books':books},open(R+'/assets/cards.json','w'),ensure_ascii=False,separators=(',',':'))
    print('cards',n,'widget',len(alone),'passages',sum(len(b['notes']) for b in books.values()))
