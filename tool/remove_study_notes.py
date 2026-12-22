"""Take the study notes out of the app's cards, for an upload without the publishers' agreement."""
import json, os
path = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'assets/verses.json')
verses = json.load(open(path, encoding='utf-8'))
removed = sum(v.pop('study', None) is not None for v in verses)
json.dump(verses, open(path, 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
print(removed, 'study notes removed')
