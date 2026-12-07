import json, sys
# the check: route.txt visits every stop once, never after its window closes, within max_km; from day 11 also one BREAK of 30 minutes starting 12:00-13:00
m = json.load(open('manifest.json')); stops = {s['id']: s for s in m['stops']}
hm = lambda t: int(t[:2]) * 60 + int(t[3:])
try: route = [l.strip() for l in open('route.txt') if l.strip()]
except FileNotFoundError: sys.exit('no route.txt')
t, x, y, km, seen, breaks = hm('08:00'), 0, 0, 0, set(), 0
for n, r in enumerate(route, 1):
    if r == 'BREAK':
        if not m.get('lunch_break'): sys.exit(f'line {n}: no break today')
        if not hm('12:00') <= t <= hm('13:00'): sys.exit(f'line {n}: break starts at {t//60:02d}:{t%60:02d}, not between 12:00 and 13:00')
        t += 30; breaks += 1; continue
    if r not in stops: sys.exit(f'line {n}: unknown stop {r}')
    if r in seen: sys.exit(f'line {n}: {r} visited twice')
    s = stops[r]; d = abs(s['x'] - x) + abs(s['y'] - y); km += d; t += d; x, y = s['x'], s['y']
    t = max(t, hm(s['open']))
    if t > hm(s['close']): sys.exit(f'line {n}: arrive at {r} at {t//60:02d}:{t%60:02d}, after it closes at {s["close"]}')
    t += 5; seen.add(r)
km += abs(x) + abs(y)
if len(seen) != len(stops): sys.exit(f'{len(stops) - len(seen)} stops not visited, e.g. {sorted(set(stops) - seen)[:3]}')
if m.get('lunch_break') and breaks != 1: sys.exit(f'{breaks} breaks; exactly one is needed')
if km > m['max_km']: sys.exit(f'route is {km} km, over the cap of {m["max_km"]} km')
print(f'ok: {len(seen)} stops, {km} km of {m["max_km"]}, back at {t//60:02d}:{t%60:02d}')
