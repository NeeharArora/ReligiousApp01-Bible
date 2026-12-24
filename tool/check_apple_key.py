"""Check the App Store Connect key before a Mac is used, and save it in the form Xcode reads.

Usage: check_apple_key.py OUT.p8, with ASC_KEY_P8, ASC_KEY_ID, ASC_ISSUER_ID and BUNDLE_ID
in the environment. With --status it also shows what Apple has received. Repairs a key that was pasted without its first and last line, or with
its line breaks lost. Never prints any part of the key.
"""
import base64
import binascii
import json
import os
import re
import subprocess
import sys
import time
import urllib.error
import urllib.request


def stop(message):
    print(f'::error::{message}')
    sys.exit(1)


def clean_key(raw):
    """The key as proper PEM text."""
    body = re.sub(r'-+[^-]*(BEGIN|END)[^-]*-+', '', raw.replace('\\n', '\n').replace('\\r', ''))
    body = re.sub(r'[^A-Za-z0-9+/=]', '', body)
    try:
        size = len(base64.b64decode(body, validate=True))
    except binascii.Error:
        size = 0
    if not 100 <= size <= 200:
        stop(
            'ASC_KEY_P8 is not a complete Apple key '
            f'({len(raw)} characters, first line {"found" if "BEGIN" in raw else "missing"}, '
            f'last line {"found" if "END" in raw else "missing"}). '
            'Save all the text of the AuthKey .p8 file again.'
        )
    lines = [body[i:i + 64] for i in range(0, len(body), 64)]
    return '\n'.join(['-----BEGIN PRIVATE KEY-----', *lines, '-----END PRIVATE KEY-----', ''])


def b64url(data):
    return base64.urlsafe_b64encode(data).rstrip(b'=')


def raw_signature(der):
    """An ECDSA signature as the 64 bytes a web token needs, from openssl's DER form."""
    out, at = b'', 2
    for _ in range(2):
        length = der[at + 1]
        out += der[at + 2:at + 2 + length].lstrip(b'\0').rjust(32, b'\0')
        at += 2 + length
    return out


def token(path, key_id, issuer):
    now = int(time.time())
    head = {'alg': 'ES256', 'kid': key_id, 'typ': 'JWT'}
    claims = {'iss': issuer, 'iat': now, 'exp': now + 300, 'aud': 'appstoreconnect-v1'}
    text = b'.'.join(b64url(json.dumps(part).encode()) for part in (head, claims))
    done = subprocess.run(
        ['openssl', 'dgst', '-sha256', '-sign', path], input=text, capture_output=True
    )
    if done.returncode:
        stop('ASC_KEY_P8 could not be read as a private key. Save the text of the .p8 file again.')
    return (text + b'.' + b64url(raw_signature(done.stdout))).decode()


def ask(path, pass_, root='https://api.appstoreconnect.apple.com/v1', part='data', **if_missing):
    """What App Store Connect answers to a question that changes nothing."""
    request = urllib.request.Request(
        f'{root}/{path}',
        headers={'Authorization': f'Bearer {pass_}'},
    )
    try:
        return json.load(urllib.request.urlopen(request, timeout=30)).get(part)
    except urllib.error.HTTPError as error:
        if error.code == 404 and 'missing' in if_missing:
            return if_missing['missing']
        if error.code == 401:
            stop('Apple refused the key: ASC_KEY_ID, ASC_ISSUER_ID and ASC_KEY_P8 do not belong together.')
        stop(f'Apple answered with error {error.code}: {error.read().decode()[:500]}')


def show_purchase(item, pass_):
    """The parts of an in-app purchase that Apple needs before it can be sold."""
    root = 'https://api.appstoreconnect.apple.com'
    texts = ask(f'inAppPurchases/{item}/inAppPurchaseLocalizations', pass_, root + '/v2')
    print('  texts:', [(t['attributes']['locale'], t['attributes']['name'], t['attributes']['description'], t['attributes'].get('state')) for t in texts])
    prices = ask(f'inAppPurchasePriceSchedules/{item}/manualPrices?include=inAppPurchasePricePoint,territory', pass_, missing='none', part='included')
    print('  prices:', prices if prices == 'none' else [p['attributes'].get('customerPrice') or p['id'] for p in prices])
    picture = ask(f'inAppPurchases/{item}/appStoreReviewScreenshot', pass_, root + '/v2', missing=None)
    print('  review picture:', picture and picture['attributes'].get('assetDeliveryState'))
    places = ask(f'inAppPurchases/{item}/inAppPurchaseAvailability', pass_, root + '/v2', missing=None)
    if places:
        countries = ask(f"inAppPurchaseAvailabilities/{places['id']}/availableTerritories?limit=200", pass_)
        codes = [c['id'] for c in countries]
        print('  countries:', len(codes), 'with Canada' if 'CAN' in codes else 'without Canada', 'with China' if 'CHN' in codes else 'without China')
    else:
        print('  countries: none')


def show_status(app, pass_):
    """What Apple has: uploaded builds, purchases and test groups."""
    for part in ask(f"bundleIds?filter[identifier]={os.environ['BUNDLE_ID']}&include=bundleIdCapabilities", pass_, part='included') or []:
        print('  may use:', part['attributes']['capabilityType'])
    for build in ask(f'builds?filter[app]={app}&sort=-uploadedDate&limit=5', pass_):
        a = build['attributes']
        print('BUILD', a['version'], a['processingState'], 'expired' if a['expired'] else 'usable', a['uploadedDate'])
        icon = a.get('iconAssetToken') or {}
        print('BUILD icon:', icon and [icon.get('width'), icon.get('height'), icon.get('templateUrl')])
    for version in ask(f'apps/{app}/appStoreVersions?limit=5', pass_):
        a = version['attributes']
        print('BUILD for the store:', a['versionString'], a.get('appVersionState'))
    for group in ask(f'apps/{app}/subscriptionGroups', pass_):
        for item in ask(f"subscriptionGroups/{group['id']}/subscriptions", pass_):
            a = item['attributes']
            print('PURCHASE', a['productId'], a.get('subscriptionPeriod'), a.get('state'))
            images = ask(f"subscriptions/{item['id']}/images", pass_, missing=[])
            print('  images:', len(images or []))
    for upload in ask(f'apps/{app}/buildUploads', pass_):
        a = upload['attributes']
        state = a.get('state') or {}
        print('UPLOAD', a.get('cfBundleVersion'), state.get('state'), a.get('uploadedDate'))
        for kind in ('errors', 'warnings'):
            for note in state.get(kind) or []:
                print('UPLOAD', kind, note.get('code'), note.get('description'))
    for item in ask(f'apps/{app}/inAppPurchasesV2', pass_):
        a = item['attributes']
        print('PURCHASE', a['productId'], a['inAppPurchaseType'], a['state'])
        show_purchase(item['id'], pass_)
    for group in ask(f'apps/{app}/betaGroups', pass_):
        a = group['attributes']
        print('TEST GROUP', a['name'], 'internal' if a['isInternalGroup'] else 'external')


def main():
    out = sys.argv[1]
    key_id, issuer = os.environ['ASC_KEY_ID'].strip(), os.environ['ASC_ISSUER_ID'].strip()
    with open(os.open(out, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), 'w') as file:
        file.write(clean_key(os.environ['ASC_KEY_P8']))
    bundle = os.environ['BUNDLE_ID']
    apps = ask(f'apps?filter[bundleId]={bundle}', token(out, key_id, issuer))
    if not any(app['attributes']['bundleId'] == bundle for app in apps):
        stop(f'The key works, but App Store Connect has no app with the id {bundle}.')
    print('The key works, and Apple knows the app.')
    if '--status' in sys.argv:
        show_status(apps[0]['id'], token(out, key_id, issuer))


if __name__ == '__main__':
    main()
