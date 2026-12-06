#!/bin/sh
# food: draws body/food/, body/proc/price/food.am and body/etc/claims.am from the organism's maze claims (doc/colony.md, "Cost"). Run by hand, once; the output is committed.
# Every .lean.claim in organism/maze is one food unit: 41 standard (Curriculum, Study, Tasks), 30000 energy each, and 8 frontier, 120000 each (scaled 20 times when the seed moved from Haiku to Sonnet, JOURNAL E10).
# What the body is shown is a type and two cases (decision 2: no description). Each case is computed here by a reference implementation
# (organism/lean/Amorph/StudyRef.lean, FrontierRef.lean, and a few lines below for the Curriculum and Tasks claims), on open3, the open 3 by 3 grid,
# or cut3, the same grid with cell (1,0) walled off. A case that has more than one right answer is shown through a projection (.length, .contains, ...).
# The hidden claim, run on mazes drawn from the unit's address, goes to etc/claims.am, which the kernel reads and `food` does not show.
# Needs the Lean toolchain ($HOME/.elan/bin) and the organism's built Lean project; writes nothing in organism/.
set -eu
here=$(cd "$(dirname "$0")/../.." && pwd); L=$here/organism/lean; out=$here/body
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
PATH=$HOME/.elan/bin:$PATH
# name | lhs 1 | lhs 2 | reference. F stands for the word: its name in what is shown, the reference in what is computed.
cat > "$tmp/table" <<'T'
neighbours|F (1,1) open3|F (0,0) cut3|fun p see => Amorph.Curriculum.nbrs see p
reachable|(F (0,0) open3).length|(F (0,0) cut3).contains (1,0)|R.region
dist|F (0,0) (2,0) open3|F (0,0) (1,0) cut3|R.distTo
shortest|(F (0,0) (2,2) open3).length|(F (0,0) (2,0) cut3).length|fun s t see => (R.pathBetween s t see).getD []
hops|F (0,0) (2,2) open3|F (0,0) (2,0) cut3|fun s t see => (R.distTo s t see).getD 0
deadEnds|F (0,0) open3|F (0,0) cut3|fun s see => (R.deadEndCells s see).length
via|(F (0,0) (2,0) (2,2) open3).length|(F (0,0) (1,1) (2,2) open3).contains (1,1)|fun s v t see => R.joinPaths ((R.pathBetween s v see).getD []) ((R.pathBetween v t see).getD [])
far2|F (0,0) open3|F (0,0) cut3|fun s see => (R.farthestCell s see).2
nearest|F (0,0) [(2,2), (1,0)] open3|F (0,0) [(1,0)] cut3|fun s gs see => (gs.filterMap fun g => R.distTo s g see).min?
avoid|(F (0,0) (2,0) (1,0) open3).map List.length|(F (0,0) (2,2) (1,1) cut3).map List.length|fun s t x see => R.avoidSet s t [x] see
allReach|F 3 (0,0) open3|F 3 (0,0) cut3|fun n s see => (R.region s see).length == n * n
tour|(F (0,0) [(2,0), (0,2)] open3).length|(F (0,0) [(2,2)] open3).getLast?|fun s gs see => R.errand s (gs.dropLast) (gs.getLast?.getD s) see
walk|(F (0,0) (2,2) open3).getLast?|(F (0,0) (2,2) open3).head?|fun s t see => (R.pathBetween s t see).getD []
route|(F (0,0) (2,2) open3).length|(F (0,0) (2,0) cut3).length|fun s t see => (R.pathBetween s t see).getD []
steps|F (0,0) (2,2) open3|F (0,0) (2,0) cut3|fun s t see => (R.distTo s t see).getD 0
moveBy|F (1,1) 0|F (1,1) 1|R.moveBy
inBounds|F 3 (2,1)|F 3 (3,0)|R.inBounds
openCount|F (1,1) open3|F (0,0) cut3|R.openCount
isDeadEnd|F (0,0) cut3|F (1,1) open3|R.isDeadEnd
isJunction|F (1,1) open3|F (0,0) open3|R.isJunction
adjacent|F (0,0) (1,0) open3|F (0,0) (1,0) cut3|R.adjacent
joinPaths|F [(0,0), (1,0)] [(1,0), (2,0)]|F [(0,0)] [(0,0), (0,1)]|R.joinPaths
freshNbrs|(F (1,1) [(1,0)] open3).length|(F (1,1) [(1,0)] open3).contains (1,0)|R.freshNbrs
spread|(F [(0,0)] [(0,0)] open3).length|(F [(0,0)] [(0,0)] open3).contains (1,0)|R.spread
distMap|(F (0,0) open3).length|(F (0,0) open3).lookup (2,2)|R.distMap
region|(F (0,0) open3).length|(F (0,0) cut3).contains (1,0)|R.region
regionSize|F (0,0) open3|F (0,0) cut3|R.regionSize
distTo|F (0,0) (2,2) open3|F (0,0) (1,0) cut3|R.distTo
pathBetween|(F (0,0) (2,2) open3).map List.length|(F (0,0) (1,0) cut3).map List.length|R.pathBetween
sealCells|(F [(1,0)] open3 (0,0)).length|(F [(1,0)] open3 (1,1)).length|R.sealCells
pathToNearest|(F (0,0) [(2,2), (1,0)] open3).map List.length|(F (0,0) [(1,0)] cut3).map List.length|R.pathToNearest
deadEndCells|(F (0,0) cut3).length|(F (0,0) open3).length|R.deadEndCells
components|(F 3 open3).length|(F 3 cut3).length|R.components
legsTotal|F (0,0) [(2,0), (0,2)] open3|F (0,0) [(2,2)] cut3|R.legsTotal
lostIfSealed|F (0,0) (1,1) open3|F (0,0) (0,1) cut3|R.lostIfSealed
errand|(F (0,0) [(2,0)] (2,2) open3).length|(F (0,0) [(2,0)] (2,2) open3).getLast?|R.errand
avoidSet|(F (0,0) (2,0) [(1,0)] open3).map List.length|(F (0,0) (2,0) [(1,0), (1,1), (1,2)] open3).map List.length|R.avoidSet
farthestCell|(F (0,0) open3).2|(F (0,0) cut3).2|R.farthestCell
withinSteps|F 1 (1,1) open3|F 2 (0,0) open3|R.withinSteps
checkpoint|(F (0,0) (2,0) (2,2) open3).map List.length|(F (0,0) (2,2) (0,2) cut3).map List.length|R.checkpoint
sweep|(F (0,0) open3).head?|(F (0,0) cut3).getLast?|R.sweep
keyDoors|F (0,0) (2,0) [(0,2)] [(1,0)] open3|F (0,0) (2,0) [(2,2)] [(1,1)] open3|Q.keyDoors
tourAny|F (0,0) [(2,0), (0,2)] open3|F (0,0) [(2,2)] cut3|Q.tourAny
countShortest|F (0,0) (2,2) open3|F (0,0) (2,0) open3|Q.countShortest
breakWalls|F 3 (0,0) (2,2) open3|F 3 (0,0) (1,0) cut3|Q.breakWalls
cutCells|(F (0,0) (2,0) open3).length|(F (0,0) (2,0) cut3).length|Q.cutCells
patrol|F (0,0) (2,0) [(1,0), (1,1)] open3|F (0,0) (2,2) [(0,2)] open3|Q.patrol
farthestPair|(F (0,0) open3).2.2|(F (0,0) cut3).2.2|Q.farthestPair
nested|F (0,0) [[(2,0)], [(0,2)]] (2,2) open3|F (0,0) [[(2,0), (0,2)]] (2,2) open3|Q.nested
T
# the references, then one #eval per case
{ echo 'import Amorph'; sed '/^import /d' "$L/Amorph/StudyRef.lean"; sed '/^import /d' "$L/Amorph/FrontierRef.lean"
  printf 'namespace Amorph.BodyFood\nopen Amorph.Maze\nabbrev See := Pos → List Nat\n'
  printf 'def open3 : See := fun p => [0, 1, 2, 3].filter fun d => (d != 2 || 0 < p.2) && (d != 3 || 0 < p.1) && (step p d).1 < 3 && (step p d).2 < 3\n'
  printf 'def cut3 : See := fun p => (open3 p).filter fun d => step p d != (1, 0)\n'
  while IFS='|' read -r n a b r; do
    ref=$(echo "$r" | sed 's/\bR\./Amorph.StudyRef./g; s/\bQ\./Amorph.FrontierRef./g')
    for lhs in "$a" "$b"; do printf '#eval %s\n' "$(printf '%s' "$lhs" | sed "s|\bF\b|($ref)|")"; done
  done < "$tmp/table"
  echo 'end Amorph.BodyFood'; } > "$tmp/gen.lean"
(cd "$L" && lake env lean "$tmp/gen.lean") > "$tmp/values" 2>&1 || { cat "$tmp/values" >&2; exit 1; }
[ "$(wc -l < "$tmp/values")" = $(( 2 * $(wc -l < "$tmp/table") )) ] || { echo "food.sh: expected one line per case" >&2; cat "$tmp/values" >&2; exit 1; }
# food/<name>.am: (u food/<name> (lean "name : type" "case" "case") (_)), a hole to fill; proc/price/food.am: the price of each; etc/claims.am: (u etc/claims true '((name "the hidden claim") ...))
i=0; mkdir -p "$out/food"; rm -f "$out"/food/*.am; : > "$tmp/prices"
while IFS='|' read -r n a b r; do
    f=$(grep -l "^cognition $n : " "$here"/organism/maze/*.lean.claim)
    ty=$(sed -n "s/^cognition $n : //p" "$f" | sed 's/Amorph\.Maze\.//g; s/Amorph\.Tasks\.//g; s/(Pos → List Nat)/See/g')
    price=30000; grep -q '^claim Amorph.Frontier\.' "$f" && price=120000
    i=$((i + 1)); v1=$(sed -n "$((2 * i - 1))p" "$tmp/values"); v2=$(sed -n "$((2 * i))p" "$tmp/values")
    c1=$(printf '%s' "$a" | sed "s/\bF\b/$n/"); c2=$(printf '%s' "$b" | sed "s/\bF\b/$n/")
    printf '(u food/%s (lean "%s : %s" "%s = %s" "%s = %s") (_))\n' "$n" "$n" "$ty" "$c1" "$v1" "$c2" "$v2" > "$out/food/$n.am"
    printf ' (%s %s)\n' "$n" "$price" >> "$tmp/prices"
done < "$tmp/table"
mkdir -p "$out/proc/price"; { printf "(u proc/price/food true '(\n"; cat "$tmp/prices"; printf '))\n'; } > "$out/proc/price/food.am"
{ printf "(u etc/claims true '(\n"; while IFS='|' read -r n a b r; do
    printf ' (%s "%s")\n' "$n" "$(sed -n 's/^claim //p' "$(grep -l "^cognition $n : " "$here"/organism/maze/*.lean.claim)")"
  done < "$tmp/table"; printf '))\n'; } > "$out/etc/claims.am"
node "$here/lab/colony/lean.mjs"
echo "food.sh: $(wc -l < "$tmp/table" | tr -d ' ') food units, $(grep -c ' 120000)' "$tmp/prices") frontier"
