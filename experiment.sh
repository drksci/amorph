#!/bin/sh
# experiment: gives a copy of the tree tasks one at a time and records how many turns each takes.
# usage: sh experiment.sh <empty scratch dir>. The copy uses this tree's wiring for dev/neural.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
out=${1:?usage: sh experiment.sh <scratch dir>}
mkdir -p "$out/.amorph/dev" && (cd "$here" && tar cf - --exclude .git --exclude .amorph --exclude .claude .) | (cd "$out" && tar xf -)
cp "$here/.amorph/dev/neural" "$out/.amorph/dev/neural"
# start from the replies this repo already holds, so a run that has happened before costs nothing
for k in neural failed; do mkdir -p "$here/.amorph/$k" && cp -R "$here/.amorph/$k" "$out/.amorph/$k"; done
cd "$out" && mkdir -p task
# no tools in an unattended run
printf '; law: nothing is kept under tool/, so no reply can make a program that runs outside.\n(= (len (filter (fn (p) (= (slice p 0 5) "tool/")) (names))) 0)\n' > law/no-tools.am
printf 'task\tturn\tsolved\treply\tstderr\n' > log.tsv
printf 'task\tsolved\thow\tmodel_calls\tterm_size\tcandidates\n' > summary.tsv

# each task: search first, which needs no model; then at most 3 model turns. summary.tsv says how each was solved.
calls() { [ -f .amorph/ledger ] && wc -l < .amorph/ledger | tr -d ' ' || echo 0; }
task() {
  name=$1; printf '%s\n' "$2" > "task/$name.claim"; turns=0; start=$(calls); how=-; size=-; tried=-
  found=$(./amorph search "task/$name.claim" 2>>run.err | tail -1 || true)
  [ -n "$found" ] && tried=$(printf '%s' "$found" | cut -f3)
  if [ ! -f "task/$name.claim" ]; then how=search; size=$(printf '%s' "$found" | cut -f2); fi
  while [ -f "task/$name.claim" ] && [ "$turns" -lt 3 ]; do
    turns=$((turns + 1))
    ./amorph step turn >/dev/null 2>>run.err || true
    printf '%s\t%s\t%s\t%s\t%s\n' "$name" "$turns" "$([ -f "task/$name.claim" ] && echo no || echo yes)" \
      "$(tr '\n\t' '  ' < dev/neural | cut -c1-900)" "$(tr '\n\t' '  ' < dev/stderr | cut -c1-400)" >> log.tsv
  done
  if [ -f "task/$name.claim" ]; then rm "task/$name.claim"; ok=no; how=-
  else ok=yes; [ "$how" = search ] || how=model; fi
  printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$name" "$ok" "$how" "$(( $(calls) - start ))" "$size" "$tried" | tee -a summary.tsv
}
cases() { printf "(all (fn (c) (= %s (nth c 1))) '%s)" "$1" "$2"; }

# first six: each can be built from the primitives and the ones before it
task max     "$(cases '(max (head c))'     '(((3 9 2) 9) ((7) 7) ((1 5 5 0) 5) ((-4 -2) -2))')"
task reverse "$(cases '(reverse (head c))' '(((1 2 3) (3 2 1)) (() ()) ((7) (7)) ((1 1 2) (2 1 1)))')"
task range   "$(cases '(range (head c))'   '((0 ()) (1 (0)) (4 (0 1 2 3)))')"
task sum     "$(cases '(sum (head c))'     '(((1 2 3) 6) (() 0) ((10) 10) ((-1 1) 0))')"
task sort    "$(cases '(sort (head c))'    '(((3 1 2) (1 2 3)) (() ()) ((5 5 1) (1 5 5)) ((9 8 7 6) (6 7 8 9)))')"
task top     "$(cases '(top (head (head c)) (nth (head c) 1))' '(((2 (3 9 1 7)) (9 7)) ((1 (4)) (4)) ((3 (1 2 3 4 5)) (5 4 3)))')"
# second six: close relatives, to see whether what was built is reused
task min     "$(cases '(min (head c))'     '(((3 9 2) 2) ((7) 7) ((1 5 5 0) 0) ((-4 -2) -4))')"
task last    "$(cases '(last (head c))'    '(((1 2 3) 3) ((7) 7) ((4 4 9) 9))')"
task product "$(cases '(product (head c))' '(((1 2 3) 6) (() 1) ((10) 10) ((-1 4) -4))')"
task sortdown "$(cases '(sortdown (head c))' '(((3 1 2) (3 2 1)) (() ()) ((5 5 1) (5 5 1)) ((6 7 8 9) (9 8 7 6)))')"
task median  "$(cases '(median (head c))'  '(((3 1 2) 2) ((5) 5) ((9 1 5 7 3) 5))')"
task bottom  "$(cases '(bottom (head (head c)) (nth (head c) 1))' '(((2 (3 9 1 7)) (1 3)) ((1 (4)) (4)) ((3 (5 4 3 2 1)) (1 2 3)))')"

echo "--- words it made"; for w in max reverse range sum sort top min last product sortdown median bottom; do [ -f "$w.am" ] && { echo "; $w"; tail -n +2 "$w.am"; }; done
echo "--- strength"; ./amorph run use
echo "--- model calls"; [ -f .amorph/ledger ] && wc -l < .amorph/ledger || echo 0
# keep the replies, so the same run can be replayed from the repo
for k in neural failed; do mkdir -p .amorph/$k && cp -R .amorph/$k/. "$here/.amorph/$k/"; done
