"""Replace the placeholder name and ids with the real ones. Run once, before the first upload.

Usage: set_identity.py "App Name" com.yourname.appname
Apple does not allow the bundle id to change after a build has been uploaded.
"""
import os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OLD_NAME, OLD_ID = 'Verse Cards', 'com.example.verseApp'
FILES = '''lib/src/app.dart lib/src/services/widget_bridge.dart
ios/Runner/Info.plist ios/Runner/Runner.entitlements ios/Runner.xcodeproj/project.pbxproj
ios/VerseWidget/Info.plist ios/VerseWidget/VerseWidget.entitlements ios/VerseWidget/VerseWidget.swift
.github/workflows/ios.yml README.md'''.split()

if len(sys.argv) != 3:
    sys.exit(__doc__)
name, bundle = sys.argv[1:]
if not 2 <= len(name) <= 30 or re.search(r'''[<>&'"$\\]''', name):
    sys.exit('The name must be 2 to 30 characters, without quotes, <, >, &, $ or \\.')
if not re.fullmatch(r'[A-Za-z][A-Za-z0-9-]*(\.[A-Za-z0-9-]+){2,}', bundle):
    sys.exit('The id must look like com.yourname.appname.')
for path in FILES:
    path = os.path.join(ROOT, path)
    text = open(path, encoding='utf-8').read()
    if OLD_NAME not in text and OLD_ID not in text:
        sys.exit(f'{path} has no placeholder left. Was this already run?')
    text = text.replace(OLD_NAME + ' (placeholder name)', name)
    open(path, 'w', encoding='utf-8').write(text.replace(OLD_NAME, name).replace(OLD_ID, bundle))
print(f'{name}\napp id     {bundle}\nwidget id  {bundle}.VerseWidget\napp group  group.{bundle}')
