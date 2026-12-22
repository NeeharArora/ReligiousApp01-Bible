"""How a verse reads by itself on a card. The same rules as `cardText` in
lib/src/data/content.dart; change both together. A test compares them."""
import re

DIRECTION = re.compile(r'\s*For the (?:music director|choirmaster|Chief Musician)\b[^“”]*$', re.I)
UNFINISHED = re.compile(r'(?:\s*[,;:—–-]\s*|(?<=\w))([”’]*)$')


def card_text(verse):
    text = DIRECTION.sub('', verse)
    text = UNFINISHED.sub(r'…\1', text, count=1)
    if re.match(r'[“‘]*[a-z]', text):
        text = re.sub(r'^([“‘]*)', r'\1…', text)
    depth = missing = 0
    for c in text:
        if c == '“':
            depth += 1
        elif c == '”':
            if depth:
                depth -= 1
            else:
                missing += 1
    text = '“' * missing + text + '”' * depth
    # a quotation inside a quotation
    closed = re.search(r'[.!?,…]’', text)
    if closed and '‘' not in text:
        text = re.sub(r'^(“*)', r'\1‘', text)
    elif '‘' in text and not closed:
        text = re.sub(r'(”*)$', r'’\1', text, count=1)
    return text
