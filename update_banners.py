"""Picks today's banner for each audience and writes the website folder (_site).
Runs every night from GitHub Actions. Edit links.json to change the Intersec / timely.bio links."""
import json, os, shutil, glob, datetime as dt
from zoneinfo import ZoneInfo

BASE = os.environ.get('SITE_BASE', 'https://somnath5472.github.io/email-sig')
SITE = '_site'
POPS = {  # audience group -> (timezone, windows it can see, most specific first)
    'uae':   ('Asia/Dubai',   ['UAE', 'ALL']),
    'south': ('Asia/Kolkata', ['SOUTH', 'INDIA', 'ALL']),
    'india': ('Asia/Kolkata', ['INDIA', 'ALL']),
}
sched = json.load(open('schedule.json'))
links = json.load(open('links.json'))
home = links.get('HOME', 'https://www.fortunaglobals.com/')

shutil.rmtree(SITE, ignore_errors=True)
os.makedirs(SITE)
for f in glob.glob('*.png'):
    shutil.copy(f, SITE)

def utm(url, w):
    sep = '&' if '?' in url else '?'
    return f"{url}{sep}utm_source=email-signature&utm_medium=email&utm_campaign={w['camp']}&utm_content={w['id']}"

report = {}
for pop, (tz, auds) in POPS.items():
    today = os.environ.get('FSIG_TODAY') or dt.datetime.now(ZoneInfo(tz)).date().isoformat()
    pick = None
    for a in auds:
        hits = [w for w in sched['windows'] if w['aud'] == a and w['start'] <= today <= w['end']]
        if hits:
            pick = sorted(hits, key=lambda w: w['start'])[-1]
            break
    if pick is None:
        pick = sched['default']
    shutil.copy(pick['file'], os.path.join(SITE, f'current-{pop}.png'))
    dest = links.get(pick['link'], pick['link']) or home
    dest = utm(dest, pick)
    os.makedirs(os.path.join(SITE, 'go', pop))
    open(os.path.join(SITE, 'go', pop, 'index.html'), 'w').write(
        '<!doctype html><meta charset="utf-8"><title>Fortuna</title>'
        f'<meta http-equiv="refresh" content="0; url={dest}"><script>location.replace({json.dumps(dest)})</script>'
        f'<p><a href="{dest}">Continue to fortunaglobals.com</a></p>')
    report[pop] = dict(date=today, banner=pick['id'], file=pick['file'], goes_to=dest)
json.dump(report, open(os.path.join(SITE, 'current.json'), 'w'), indent=1)
print(json.dumps(report, indent=1))
