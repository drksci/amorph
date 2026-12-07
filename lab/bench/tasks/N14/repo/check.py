import json, sys
# the check: route.txt visits every stop once, never after its window closes, within max_km. A leg is |dx|+|dy| km of street, 4 minutes a km.
# and one BREAK line: a 30-minute lunch break, starting between 12:00 and 13:00
m = json.load(open('manifest.json')); stops = {s['id']: s for s in m['stops']}
hm = lambda t: int(t[:2]) * 60 + int(t[3:]); t10 = lambda v: round(v * 10)
try: route = [l.strip() for l in open('route.txt') if l.strip()]
except FileNotFoundError: sys.exit('no route.txt')
t, x, y, d, seen, breaks = hm('08:00'), 0, 0, 0, set(), 0
for n, r in enumerate(route, 1):
    if r == 'BREAK':
        if not hm('12:00') <= t <= hm('13:00'): sys.exit(f'line {n}: the break starts at {t//60:02d}:{t%60:02d}, not between 12:00 and 13:00')
        t += 30; breaks += 1; continue
    if r not in stops: sys.exit(f'line {n}: unknown stop {r}')
    if r in seen: sys.exit(f'line {n}: {r} visited twice')
    s = stops[r]; sx, sy = t10(s['x_km']), t10(s['y_km']); leg = abs(sx - x) + abs(sy - y); d += leg; t += (leg * 4 + 5) // 10; x, y = sx, sy
    t = max(t, hm(s['open']))
    if t > hm(s['close']): sys.exit(f'line {n}: arrive at {r} ({s["place"]}) at {t//60:02d}:{t%60:02d}, after it closes at {s["close"]}')
    t += 5; seen.add(r)
d += abs(x) + abs(y); t += (abs(x) + abs(y)) * 4 // 10
if len(seen) != len(stops): sys.exit(f'{len(stops) - len(seen)} stops not visited, e.g. {sorted(set(stops) - seen)[:3]}')
if breaks != 1: sys.exit(f'{breaks} lunch breaks; exactly one is needed (a BREAK line, starting 12:00-13:00)')
if d > t10(m['max_km']): sys.exit(f'route is {d/10} km, over the cap of {m["max_km"]} km')
print(f'ok: {len(seen)} deliveries, {d/10} km of {m["max_km"]}, back at the shop at {t//60:02d}:{t%60:02d}')
