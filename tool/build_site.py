"""Make the public privacy and support pages from docs/*.md.

Usage: build_site.py "App Name" contact@example.com OUT_FOLDER
"""
import html, os, re, sys
from datetime import date

if len(sys.argv) != 4:
    sys.exit(__doc__)
name, contact, out = sys.argv[1:]
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.makedirs(out, exist_ok=True)

STYLE = '''*{box-sizing:border-box}body{margin:0;background:#f5f5f7;color:#1d1d1f;font:17px/1.5 -apple-system,BlinkMacSystemFont,"Segoe UI",Roboto,sans-serif}
main{max-width:720px;margin:0 auto;padding:56px 20px}h1{font-size:clamp(34px,8vw,52px);line-height:1.08;letter-spacing:-.02em;margin:0 0 12px}
h2{font-size:21px;margin:0 0 6px;letter-spacing:-.01em}section{background:#fff;border-radius:24px;padding:24px;margin:14px 0}p{margin:0}
.intro{color:#6e6e73;font-size:20px;margin-bottom:28px}nav,footer{color:#6e6e73;font-size:15px}nav{margin-bottom:40px}a{color:#5b3a8e}
@media(prefers-color-scheme:dark){body{background:#000;color:#f5f5f7}section{background:#1c1c1e}.intro,nav,footer{color:#a1a1a6}a{color:#c9b2ee}}'''

def text(s):
    return re.sub(r'(https://[^\s<]+[^\s<.])', r'<a href="\1">\1</a>', html.escape(s))

def page(source, target, link):
    parts = open(f'{root}/docs/{source}', encoding='utf-8').read().strip().split('\n## ')
    title, intro = parts[0].lstrip('# ').split('\n\n', 1)
    body = ''.join('<section><h2>{}</h2><p>{}</p></section>\n'.format(*map(text, p.split('\n\n', 1))) for p in parts[1:])
    c = html.escape(contact)
    n = html.escape(name)
    open(f'{out}/{target}', 'w', encoding='utf-8').write(f'''<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>{title} | {n}</title><style>{STYLE}</style></head><body><main>
<nav>{n} &nbsp; {link}</nav>
<h1>{title}</h1><p class="intro">{text(intro)}</p>
{body}<section><h2>Contact</h2><p>Write to <a href="mailto:{c}">{c}</a>.</p></section>
<footer>Last changed {date.today():%B} {date.today().day}, {date.today().year}</footer>
</main></body></html>
''')

page('privacy-policy.md', 'privacy.html', '<a href="index.html">Support</a>')
page('support.md', 'index.html', '<a href="privacy.html">Privacy policy</a>')
print('index.html and privacy.html are in', out)
