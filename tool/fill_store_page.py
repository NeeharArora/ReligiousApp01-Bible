"""Fill in the App Store page from docs/app-store-texts.md. Never sends anything to review.

Usage: fill_store_page.py KEY.p8 look|texts|pictures [FOLDER]
  look      shows what Apple has and changes nothing
  texts     version number, build, texts, links, categories, price, countries, reviewer notes
  pictures  the App Store pictures in FOLDER/framed and FOLDER/7-premium.png for the subscription
Environment: ASC_KEY_ID, ASC_ISSUER_ID, BUNDLE_ID, VERSION and BUILD.
The log is public, so the contact person for App Review is never printed.
"""
import hashlib
import json
import os
import re
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

from check_apple_key import stop, token

ROOT = 'https://api.appstoreconnect.apple.com'
SITE = 'https://neehararora.github.io/daily-bible-4u/'
KEY = sys.argv[1]


def call(method, path, body=None, allow=()):
    """Apple's answer, or None for an error code listed in allow."""
    pass_ = token(KEY, os.environ['ASC_KEY_ID'].strip(), os.environ['ASC_ISSUER_ID'].strip())
    request = urllib.request.Request(
        ROOT + path,
        method=method,
        data=json.dumps(body).encode() if body else None,
        headers={'Authorization': f'Bearer {pass_}', 'Content-Type': 'application/json'},
    )
    try:
        text = urllib.request.urlopen(request, timeout=60).read()
        return json.loads(text) if text else {}
    except urllib.error.HTTPError as error:
        if error.code in allow:
            return None
        notes = json.loads(error.read() or b'{}').get('errors', [])
        stop(f'{method} {path}: {error.code} ' + '; '.join(str(n.get('detail')) for n in notes))


def get(path, **kwargs):
    answer = call('GET', path, **kwargs)
    return answer and answer.get('data')


def change(kind, id_, attributes=None, relationships=None):
    data = {'type': kind, 'id': id_}
    if attributes:
        data['attributes'] = attributes
    if relationships:
        data['relationships'] = relationships
    return call('PATCH', f'/v1/{kind}/{id_}', {'data': data})


def link(kind, id_):
    return {'data': {'type': kind, 'id': id_}}


def create(kind, attributes=None, relationships=None, version='v1', included=None):
    data = {'type': kind}
    if attributes:
        data['attributes'] = attributes
    if relationships:
        data['relationships'] = relationships
    body = {'data': data}
    if included:
        body['included'] = included
    return call('POST', f'/{version}/{kind}', body)['data']


def texts():
    page = Path(__file__).parent.parent.joinpath('docs/app-store-texts.md').read_text()
    parts = re.finditer(r'^## (.+?)\n(.*?)(?=^## |\Z)', page, re.S | re.M)
    return {p[1].split(' (')[0]: p[2].strip() for p in parts}


def find():
    app = get(f"/v1/apps?filter[bundleId]={os.environ['BUNDLE_ID']}")[0]
    version = get(f"/v1/apps/{app['id']}/appStoreVersions?limit=1")[0]
    info = get(f"/v1/apps/{app['id']}/appInfos")[0]
    group = get(f"/v1/apps/{app['id']}/subscriptionGroups")[0]
    subscription = get(f"/v1/subscriptionGroups/{group['id']}/subscriptions")[0]
    return app, version, info, subscription


def look():
    app, version, info, subscription = find()
    a = app['attributes']
    print('APP', a['name'], a['primaryLocale'], 'third-party content:', a.get('contentRightsDeclaration'))
    v = version['attributes']
    print('VERSION', v['versionString'], v.get('appVersionState'), v.get('releaseType'), 'copyright:', bool(v.get('copyright')))
    build = get(f"/v1/appStoreVersions/{version['id']}/build", allow=(404,))
    print('  build:', build and build['attributes']['version'])
    for t in get(f"/v1/appStoreVersions/{version['id']}/appStoreVersionLocalizations"):
        x = t['attributes']
        print('  texts', x['locale'], {k: len(str(w)) if w else None for k, w in x.items() if k != 'locale'})
        for s in get(f"/v1/appStoreVersionLocalizations/{t['id']}/appScreenshotSets"):
            shots = get(f"/v1/appScreenshotSets/{s['id']}/appScreenshots")
            print('  pictures', s['attributes']['screenshotDisplayType'], [(p['attributes']['fileName'], (p['attributes'].get('assetDeliveryState') or {}).get('state')) for p in shots])
    review = get(f"/v1/appStoreVersions/{version['id']}/appStoreReviewDetail", allow=(404,))
    print('  review details:', review and {k: bool(w) for k, w in review['attributes'].items()})
    print('INFO', info['attributes'].get('state'), info['attributes'].get('appStoreAgeRating'))
    for part in ('primaryCategory', 'secondaryCategory'):
        c = get(f"/v1/appInfos/{info['id']}/{part}", allow=(404,))
        print(' ', part, c and c['id'])
    for t in get(f"/v1/appInfos/{info['id']}/appInfoLocalizations"):
        x = t['attributes']
        print('  texts', x['locale'], x['name'], '|', x['subtitle'], '|', x['privacyPolicyUrl'])
    age = get(f"/v1/appInfos/{info['id']}/ageRatingDeclaration")
    print('  age questions', json.dumps(age['attributes']))
    price = call('GET', f"/v1/apps/{app['id']}/appPriceSchedule?include=manualPrices,baseTerritory", allow=(404,))
    print('PRICE set:', bool(price and price.get('included')))
    places = get(f"/v1/apps/{app['id']}/appAvailabilityV2", allow=(404,))
    if places:
        rows = get(f"/v2/appAvailabilities/{places['id']}/territoryAvailabilities?limit=200&include=territory")
        off = [r['relationships']['territory']['data']['id'] for r in rows if not r['attributes']['available']]
        print('COUNTRIES', len(rows) - len(off), 'without', off)
    else:
        print('COUNTRIES not set')
    s = subscription['attributes']
    shot = get(f"/v1/subscriptions/{subscription['id']}/appStoreReviewScreenshot", allow=(404,))
    print('SUBSCRIPTION', s['productId'], s['state'], 'picture:', bool(shot))


if __name__ == '__main__':
    {'look': look}[sys.argv[2]]()
