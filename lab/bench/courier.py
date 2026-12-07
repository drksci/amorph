# courier.py: writes tasks/D1..D20, a courier's day. Each morning a new manifest (stops, delivery windows, a km cap); the job is the route.
# From day 11 the rules change: a 30-minute lunch break must start between 12:00 and 13:00, written as BREAK in the route.
# Every manifest is feasible: windows are drawn around a reference route (nearest neighbour + 2-opt), whose route.txt is ref.sh; the cap is 1.25x its km.
import json, os, random, math
here = os.path.dirname(os.path.abspath(__file__))
CHECK = r'''import json, sys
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
'''
TEXT = """You plan a courier's deliveries. This is the daily job: a new manifest.json arrives every morning, with more stops as the business grows. Today's manifest is in manifest.json: {n} stops, each with an id, a location (x km east, y km north of the depot at 0,0) and a delivery window (open, close, as HH:MM).
The van leaves the depot at 08:00 and drives 1 km a minute along streets, so a leg takes |dx|+|dy| minutes. It may wait at a stop until the window opens, must not arrive after it closes, and spends 5 minutes handing over. It returns to the depot at the end.
The whole drive, back to the depot included, must be at most max_km (in the manifest).{extra}
Write route.txt: the stop ids in delivery order, one per line."""
BREAK = """
New rule from today: the driver takes one 30-minute lunch break, starting between 12:00 and 13:00 (manifest: "lunch_break": true). Put a line BREAK in route.txt where it is taken; the clock stops for 30 minutes there."""
fmt = lambda t: f'{t // 60:02d}:{t % 60:02d}'
def day(k, rnd):
    n = 12 + (k - 1) * 3 - (k > 10) * 6
    pts = [(rnd.randint(-15, 15), rnd.randint(-15, 15)) for _ in range(n)]
    D = lambda a, b: abs(a[0] - b[0]) + abs(a[1] - b[1])
    left, cur, tour = set(range(n)), (0, 0), []
    while left:
        j = min(left, key=lambda i: D(cur, pts[i])); tour.append(j); left.remove(j); cur = pts[j]
    better = True
    while better:
        better = False
        for i in range(n - 1):
            for j in range(i + 2, n + 1):
                p = [(0, 0)] + [pts[q] for q in tour] + [(0, 0)]
                if D(p[i], p[j]) + D(p[i + 1], p[j + 1]) < D(p[i], p[i + 1]) + D(p[j], p[j + 1]):
                    tour[i:j] = reversed(tour[i:j]); better = True
    t, cur, km, stops, route, brk = 480, (0, 0), 0, [], [], k > 10
    for q in tour:
        if brk and t >= 720: route.append('BREAK'); t += 30; brk = False
        d = D(cur, pts[q]); km += d; t += d; cur = pts[q]
        o = max(480, t - rnd.randint(4, 12) * 5); c = t + rnd.randint(4, 12) * 5
        stops.append({'id': f'S{q + 1:02d}', 'x': pts[q][0], 'y': pts[q][1], 'open': fmt(o), 'close': fmt(c)}); route.append(f'S{q + 1:02d}'); t += 5
    if brk: route.append('BREAK')   # a short day: the break at the end, still within 12:00-13:00 is not guaranteed, so make the day long enough
    km += D(cur, (0, 0))
    stops.sort(key=lambda s: s['id'])
    m = {'day': k, 'depot': [0, 0], 'max_km': math.ceil(km * 1.25), 'stops': stops}
    if k > 10: m['lunch_break'] = True
    return m, route
rnd = random.Random(7)
for k in range(1, 21):
    while True:
        m, route = day(k, rnd)
        if k <= 10 or route[-1] != 'BREAK': break
    d = f'{here}/tasks/D{k}'; os.makedirs(f'{d}/repo', exist_ok=True); os.makedirs(f'{d}/hidden', exist_ok=True)
    json.dump(m, open(f'{d}/repo/manifest.json', 'w'), indent=1); open(f'{d}/repo/check.py', 'w').write(CHECK)
    open(f'{d}/task.txt', 'w').write(TEXT.format(n=len(m['stops']), extra=BREAK if k > 10 else ''))
    open(f'{d}/check', 'w').write('python3 check.py 2>&1'); open(f'{d}/score', 'w').write('python3 check.py\n')
    open(f'{d}/ref.sh', 'w').write("cat > route.txt <<'EOF'\n" + '\n'.join(route) + "\nEOF\npython3 check.py\n")
