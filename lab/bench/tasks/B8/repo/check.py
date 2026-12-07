import json, sys
# the check: plan.txt is a legal plan from instance.json's initial stacks to its goal stacks (stacks bottom to top; "move X Y", Y a block or table)
inst = json.load(open('instance.json'))
stacks = [list(s) for s in inst['init']]
where = lambda b: next((i for i, s in enumerate(stacks) if b in s), None)
try: lines = [l.split() for l in open('plan.txt').read().splitlines() if l.strip()]
except FileNotFoundError: sys.exit('no plan.txt')
for n, l in enumerate(lines, 1):
    if len(l) != 3 or l[0] != 'move': sys.exit(f'line {n}: not "move X Y": {" ".join(l)}')
    x, y = l[1], l[2]; i = where(x)
    if i is None or stacks[i][-1] != x: sys.exit(f'line {n}: {x} is not a clear block')
    if y != 'table':
        j = where(y)
        if j is None or stacks[j][-1] != y or y == x: sys.exit(f'line {n}: {y} is not a clear block')
    stacks[i].pop()
    if y == 'table': stacks.append([x])
    else: stacks[where(y)].append(x)
    stacks = [s for s in stacks if s]
if sorted(map(tuple, stacks)) != sorted(map(tuple, inst['goal'])): sys.exit(f'after {len(lines)} moves the stacks are {stacks}, not the goal')
print(f'ok: {len(lines)} moves')
