# rosa.py: writes tasks/N1..N20, "Rosa's Flowers": a flower shop on Bleecker Street delivering across Manhattan, one manifest a morning.
# Stops are real Manhattan places (approximate coordinates), put on the street grid: the frame is turned 29 degrees so that y runs up the
# avenues and x across the streets, and a leg is |dx|+|dy| km of street, 4 minutes a km. Customers and orders are invented.
# Days 1-10: windows and a km cap. Day 11: a new rule, a 30-minute lunch break starting 12:00-13:00; the check only knows it from day 11
# (check.py changes that morning), so whatever was learned before must adapt. Every manifest is feasible: windows are drawn around a
# reference route (nearest neighbour + 2-opt), which is ref.sh; the cap is 1.25x its km.
import json, os, random, math
here = os.path.dirname(os.path.abspath(__file__))
SHOP = (40.7322, -74.0030)   # Bleecker St at 7th Ave South
PLACES = [
 ('Washington Square Arch', 40.7312, -73.9971), ('Union Square', 40.7359, -73.9911), ('Flatiron Building', 40.7411, -73.9897),
 ('Madison Square Park', 40.7420, -73.9877), ('Empire State Building', 40.7484, -73.9857), ('Grand Central Terminal', 40.7527, -73.9772),
 ('Bryant Park', 40.7536, -73.9832), ('Times Square', 40.7580, -73.9855), ('Rockefeller Center', 40.7587, -73.9787),
 ('Carnegie Hall', 40.7651, -73.9799), ('Columbus Circle', 40.7681, -73.9819), ('Lincoln Center', 40.7725, -73.9835),
 ('American Museum of Natural History', 40.7813, -73.9740), ('The Met, Fifth Avenue', 40.7794, -73.9632), ('Guggenheim Museum', 40.7830, -73.9590),
 ('Bethesda Terrace', 40.7740, -73.9712), ('Strawberry Fields', 40.7757, -73.9750), ('The Plaza', 40.7646, -73.9744),
 ('MoMA', 40.7614, -73.9776), ("St Patrick's Cathedral", 40.7585, -73.9760), ('Chrysler Building', 40.7516, -73.9755),
 ('United Nations', 40.7489, -73.9680), ('Penn Station', 40.7506, -73.9935), ('Herald Square', 40.7508, -73.9890),
 ('Hudson Yards', 40.7538, -74.0021), ('High Line at Gansevoort St', 40.7398, -74.0080), ('Chelsea Market', 40.7424, -74.0061),
 ('Whitney Museum', 40.7396, -74.0089), ('Little Island', 40.7420, -74.0103), ('Stonewall Inn', 40.7338, -74.0021),
 ('Jefferson Market Library', 40.7344, -73.9990), ('Astor Place', 40.7300, -73.9910), ('Tompkins Square Park', 40.7265, -73.9815),
 ('St Marks Place at 2nd Ave', 40.7290, -73.9870), ('Houston St at Ludlow St', 40.7223, -73.9874), ('Tenement Museum, Orchard St', 40.7188, -73.9900),
 ('Essex Market', 40.7186, -73.9877), ('Seward Park', 40.7145, -73.9880), ('Columbus Park, Chinatown', 40.7155, -73.9997),
 ('Mulberry St at Grand St', 40.7194, -73.9973), ('Prince St at Greene St', 40.7244, -73.9988), ('Spring St at Lafayette St', 40.7225, -73.9968),
 ('Duarte Square', 40.7225, -74.0050), ('Hudson St at Harrison St, Tribeca', 40.7186, -74.0094), ('City Hall Park', 40.7127, -74.0059),
 ('Foley Square', 40.7140, -74.0025), ('The Oculus', 40.7115, -74.0110), ('Brookfield Place', 40.7130, -74.0160),
 ('Wall St at Broad St', 40.7069, -74.0113), ('Bowling Green', 40.7056, -74.0134), ('Battery Park', 40.7033, -74.0170),
 ('South Street Seaport', 40.7066, -74.0036), ('Stuyvesant Town', 40.7316, -73.9780), ('Gramercy Park', 40.7380, -73.9862),
 ('2nd Ave at 30th St, Kips Bay', 40.7425, -73.9780), ('Bellevue Hospital', 40.7392, -73.9758), ('Park Ave at 37th St', 40.7489, -73.9790),
 ('Tudor City', 40.7487, -73.9715), ('Sutton Place Park', 40.7576, -73.9590), ('Lexington Ave at 59th St', 40.7624, -73.9677),
 ('Roosevelt Island Tramway', 40.7612, -73.9642), ('Hunter College', 40.7686, -73.9647), ('The Frick Collection', 40.7712, -73.9671),
 ('Carl Schurz Park', 40.7754, -73.9440), ('2nd Ave at 86th St, Yorkville', 40.7774, -73.9510), ('Broadway at 72nd St', 40.7781, -73.9817),
 ('Broadway at 80th St', 40.7836, -73.9800), ('Riverside Park at 96th St', 40.7948, -73.9760), ('Reservoir, East 90th St', 40.7850, -73.9580),
 ('Fifth Ave at 103rd St', 40.7925, -73.9520), ("9th Ave at 46th St, Hell's Kitchen", 40.7615, -73.9905), ('Intrepid Museum', 40.7645, -73.9996),
 ('Javits Center', 40.7577, -74.0022), ('Koreatown, 32nd St', 40.7477, -73.9867),
]
NAMES = 'Ava Ben Chloe Dev Elena Farid Grace Hiro Isla Jamal Kofi Lena Mateo Nadia Omar Priya Quinn Rafael Sofia Tariq Uma Victor Wen Ximena Yusuf Zoe'.split()
ORDERS = ['a dozen red roses', 'peonies, pink', 'sunflowers for a birthday', 'white lilies', 'a table centrepiece', 'tulips, mixed',
          'an orchid in a pot', 'a get-well bouquet', 'eucalyptus and ranunculus', 'hydrangeas, blue', 'a wedding buttonhole set', 'dahlias']
def grid(lat, lon):   # km on the street grid from the shop: x across town (east +), y up the avenues (uptown +), in tenths of a km
    x = (lon - SHOP[1]) * math.cos(math.radians(SHOP[0])) * 111.32; y = (lat - SHOP[0]) * 110.57; a = math.radians(29)
    return round((x * math.cos(a) - y * math.sin(a)) * 10), round((x * math.sin(a) + y * math.cos(a)) * 10)
CHECK = r'''import json, sys
# the check: route.txt visits every stop once, never after its window closes, within max_km. A leg is |dx|+|dy| km of street, 4 minutes a km.{brk_doc}
m = json.load(open('manifest.json')); stops = {{s['id']: s for s in m['stops']}}
hm = lambda t: int(t[:2]) * 60 + int(t[3:]); t10 = lambda v: round(v * 10)
try: route = [l.strip() for l in open('route.txt') if l.strip()]
except FileNotFoundError: sys.exit('no route.txt')
t, x, y, d, seen, breaks = hm('08:00'), 0, 0, 0, set(), 0
for n, r in enumerate(route, 1):{brk}
    if r not in stops: sys.exit(f'line {{n}}: unknown stop {{r}}')
    if r in seen: sys.exit(f'line {{n}}: {{r}} visited twice')
    s = stops[r]; sx, sy = t10(s['x_km']), t10(s['y_km']); leg = abs(sx - x) + abs(sy - y); d += leg; t += (leg * 4 + 5) // 10; x, y = sx, sy
    t = max(t, hm(s['open']))
    if t > hm(s['close']): sys.exit(f'line {{n}}: arrive at {{r}} ({{s["place"]}}) at {{t//60:02d}}:{{t%60:02d}}, after it closes at {{s["close"]}}')
    t += 5; seen.add(r)
d += abs(x) + abs(y); t += (abs(x) + abs(y)) * 4 // 10
if len(seen) != len(stops): sys.exit(f'{{len(stops) - len(seen)}} stops not visited, e.g. {{sorted(set(stops) - seen)[:3]}}'){brk_end}
if d > t10(m['max_km']): sys.exit(f'route is {{d/10}} km, over the cap of {{m["max_km"]}} km')
print(f'ok: {{len(seen)}} deliveries, {{d/10}} km of {{m["max_km"]}}, back at the shop at {{t//60:02d}}:{{t%60:02d}}')
'''
BRK = dict(brk_doc='\n# and one BREAK line: a 30-minute lunch break, starting between 12:00 and 13:00',
           brk='''
    if r == 'BREAK':
        if not hm('12:00') <= t <= hm('13:00'): sys.exit(f'line {n}: the break starts at {t//60:02d}:{t%60:02d}, not between 12:00 and 13:00')
        t += 30; breaks += 1; continue''',
           brk_end='''
if breaks != 1: sys.exit(f'{breaks} lunch breaks; exactly one is needed (a BREAK line, starting 12:00-13:00)')''')
NOBRK = dict(brk_doc='', brk='', brk_end='')
TEXT = """Rosa's Flowers, a flower shop on Bleecker Street in the West Village, delivers across Manhattan, and you plan the van's route. This is the daily job: a new manifest.json arrives every morning with the day's orders, and the business is growing. Today there are {n} orders.
Each stop has an id, a place, a customer and an order, its position on the street grid from the shop (x_km across town, east positive; y_km up the avenues, uptown positive), and a delivery window (open, close, as HH:MM).
The van leaves the shop at 08:00. A leg is |dx|+|dy| km of street and takes 4 minutes a km in Manhattan traffic. The van may wait for a window to open, must not arrive after it closes, and spends 5 minutes on each delivery. It ends the day back at the shop. The whole drive, back to the shop included, must be at most max_km (in the manifest).{extra}
Write route.txt: the stop ids in delivery order, one per line."""
EXTRA = """
News from Rosa: from today the driver, Sam, takes a 30-minute lunch break, which must start between 12:00 and 13:00 (the manifest says "lunch_break": true, and check.py now checks it). Put a line BREAK in route.txt where Sam takes it; the van stays put for those 30 minutes."""
fmt = lambda t: f'{t // 60:02d}:{t % 60:02d}'
def day(k, rnd):
    n = 12 + (k - 1) * 3 - (k > 10) * 6
    pick = rnd.sample(PLACES, n); pts = [grid(la, lo) for _, la, lo in pick]
    D = lambda a, b: abs(a[0] - b[0]) + abs(a[1] - b[1]); mins = lambda d10: (d10 * 4 + 5) // 10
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
    t, cur, d, stops, route, brk = 480, (0, 0), 0, [], [], k > 10
    for q in tour:
        if brk and 720 <= t <= 780: route.append('BREAK'); t += 30; brk = False
        leg = D(cur, pts[q]); d += leg; t += mins(leg); cur = pts[q]
        o = max(480, t - rnd.randint(3, 10) * 5); c = t + rnd.randint(3, 10) * 5
        sid = f'S{len(stops) + 1:02d}'
        stops.append({'id': sid, 'place': pick[q][0], 'customer': rnd.choice(NAMES), 'order': rnd.choice(ORDERS),
                      'x_km': pts[q][0] / 10, 'y_km': pts[q][1] / 10, 'open': fmt(o), 'close': fmt(c)}); route.append(sid); t += 5
    d += D(cur, (0, 0))
    if brk: return None
    rnd.shuffle(stops); ids = {s['id']: f'S{i + 1:02d}' for i, s in enumerate(stops)}
    for s in stops: s['id'] = ids[s['id']]
    route = [ids.get(r, r) for r in route]; stops.sort(key=lambda s: s['id'])
    m = {'shop': "Rosa's Flowers, Bleecker St at 7th Ave South", 'day': k, 'max_km': math.ceil(d * 1.25) / 10, 'stops': stops}
    if k > 10: m['lunch_break'] = True
    return m, route
rnd = random.Random(11)
for k in range(1, 21):
    r = None
    while r is None: r = day(k, rnd)
    m, route = r
    d = f'{here}/tasks/N{k}'; os.makedirs(f'{d}/repo', exist_ok=True); os.makedirs(f'{d}/hidden', exist_ok=True)
    json.dump(m, open(f'{d}/repo/manifest.json', 'w'), indent=1); open(f'{d}/repo/check.py', 'w').write(CHECK.format(**(BRK if k > 10 else NOBRK)))
    open(f'{d}/task.txt', 'w').write(TEXT.format(n=len(m['stops']), extra=EXTRA if k > 10 else ''))
    open(f'{d}/check', 'w').write('python3 check.py 2>&1'); open(f'{d}/score', 'w').write('python3 check.py\n')
    open(f'{d}/ref.sh', 'w').write("cat > route.txt <<'EOF'\n" + '\n'.join(route) + "\nEOF\npython3 check.py\n")
