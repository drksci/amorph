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
printf 'task\tsolved\thow\tmodel_calls\tterm_size\tcandidates\tenergy\n' > summary.tsv

# each task has two claims: name.claim, example cases search can read, and name-prop.claim, a property over generated inputs that a lookup table of the cases cannot satisfy. Both must hold.
# each task: search first, which needs no model; then act while the task is open, until its energy allowance is spent (or a reply spends nothing). summary.tsv says how each was solved.
allowance=12
energy() { ./amorph run greptide/energy; }
calls() { [ -f .amorph/ledger ] && wc -l < .amorph/ledger | tr -d ' ' || echo 0; }
task() {
  name=$1; printf '%s\n' "$2" > "task/$name.claim"; printf '%s\n' "$3" > "task/$name-prop.claim"; turns=0; start=$(calls); how=-; size=-; tried=-
  found=$(./amorph search "task/$name.claim" 2>>run.err | tail -1 || true)
  [ -n "$found" ] && tried=$(printf '%s' "$found" | cut -f3)
  if [ ! -f "task/$name.claim" ] && [ ! -f "task/$name-prop.claim" ]; then how=search; size=$(printf '%s' "$found" | cut -f2); fi
  e0=$(energy); e=$e0
  while { [ -f "task/$name.claim" ] || [ -f "task/$name-prop.claim" ]; } && [ "$(awk "BEGIN{print $e0 - $e}")" -lt "$allowance" ] && [ "$(energy)" -gt 0 ]; do
    turns=$((turns + 1)); before=$(energy)
    ./amorph step turn >/dev/null 2>>run.err || true
    e=$(energy); [ "$e" = "$before" ] && e=$(awk "BEGIN{print $e0 - $allowance}")
    printf '%s\t%s\t%s\t%s\t%s\n' "$name" "$turns" "$([ -f "task/$name.claim" ] || [ -f "task/$name-prop.claim" ] && echo no || echo yes)" \
      "$(tr '\n\t' '  ' < dev/neural | cut -c1-900)" "$(tr '\n\t' '  ' < dev/stderr | cut -c1-400)" >> log.tsv
  done
  if [ -f "task/$name.claim" ] || [ -f "task/$name-prop.claim" ]; then rm -f "task/$name.claim" "task/$name-prop.claim"; ok=no; how=-
  else ok=yes; [ "$how" = search ] || how=model; fi
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$name" "$ok" "$how" "$(( $(calls) - start ))" "$size" "$tried" "$(energy)" | tee -a summary.tsv
}
cases() { printf "(all (fn (c) (= %s (nth c 1))) '%s)" "$1" "$2"; }
# property claims: inputs are built in the claim (map and filter over a seed), then every one must satisfy the property.
seed="'(0 1 2 3 4 5 6 7)"
gen="(map (fn (n) (map (fn (j) (- (* (- j 3) (- j 3)) (* n j))) (filter (fn (k) (< k n)) $seed))) $seed)"
nonempty="(filter (fn (l) (< 0 (len l))) $gen)"
odd="(filter (fn (l) (< 0 (len (filter (fn (j) (= (* j 2) (+ (len l) 1))) $seed)))) $gen)"
every() { printf "(all (fn (b) b) (list %s))" "$*"; }
prop() { printf "(all (fn (l) %s) %s)" "$1" "$2"; }
# l is ordered by f (a comparison of neighbours), same length, same sum, same count of each item
sorted() { every "(all (fn (i) (not ($1 (nth $2 (+ i 1)) (nth $2 i)))) (filter (fn (i) (< (+ i 1) (len $2))) $seed))" "(= (len $2) (len l))" "(= (fold + 0 $2) (fold + 0 l))" "(all (fn (x) (= (len (filter (fn (y) (= y x)) $2)) (len (filter (fn (y) (= y x)) l)))) l)"; }
# the k largest (cmp <) or smallest, in order, drawn from l, with fewer than k items beyond the last one
pick() { every "(= (len t) (if (< (len l) k) (len l) k))" "(all (fn (i) (not ($1 (nth t (+ i 1)) (nth t i)))) (filter (fn (i) (< (+ i 1) (len t))) $seed))" "(all (fn (x) (has l x)) t)" "(< (len (filter (fn (y) ($2 y (nth t (- (len t) 1)))) l)) k)"; }
topk() { printf "(all (fn (k) (all (fn (l) (let (t (%s k l)) %s)) %s)) '(1 2 3))" "$1" "$2" "$nonempty"; }

# first six: each can be built from the primitives and the ones before it
task max     "$(cases '(max (head c))'     '(((3 9 2) 9) ((7) 7) ((1 5 5 0) 5) ((-4 -2) -2))')" \
  "$(prop "$(every '(has l (max l))' '(all (fn (x) (not (< (max l) x))) l)')" "$nonempty")"
task reverse "$(cases '(reverse (head c))' '(((1 2 3) (3 2 1)) (() ()) ((7) (7)) ((1 1 2) (2 1 1)))')" \
  "$(prop "$(every '(= (reverse (reverse l)) l)' '(= (len (reverse l)) (len l))' '(= (fold + 0 (reverse l)) (fold + 0 l))' "(if (= (len l) 0) true (= (head (reverse l)) (nth l (- (len l) 1))))")" "$gen")"
task range   "$(cases '(range (head c))'   '((0 ()) (1 (0)) (4 (0 1 2 3)))')" \
  "$(printf "(all (fn (n) (let (r (range n)) %s)) %s)" "$(every '(= (len r) n)' '(all (fn (i) (= (nth r i) i)) r)')" "$seed")"
task sum     "$(cases '(sum (head c))'     '(((1 2 3) 6) (() 0) ((10) 10) ((-1 1) 0))')" \
  "$(prop "$(every '(= (sum l) (fold + 0 l))' '(= (sum (cons 5 l)) (+ 5 (sum l)))')" "$gen")"
task sort    "$(cases '(sort (head c))'    '(((3 1 2) (1 2 3)) (() ()) ((5 5 1) (1 5 5)) ((9 8 7 6) (6 7 8 9)))')" \
  "$(printf "(all (fn (l) (let (s (sort l)) %s)) %s)" "$(sorted '<' s)" "$gen")"
task top     "$(cases '(top (head (head c)) (nth (head c) 1))' '(((2 (3 9 1 7)) (9 7)) ((1 (4)) (4)) ((3 (1 2 3 4 5)) (5 4 3)))')" \
  "$(topk top "$(pick '(fn (a b) (< b a))' '(fn (a b) (< b a))')")"
# second six: close relatives, to see whether what was built is reused
task min     "$(cases '(min (head c))'     '(((3 9 2) 2) ((7) 7) ((1 5 5 0) 0) ((-4 -2) -4))')" \
  "$(prop "$(every '(has l (min l))' '(all (fn (x) (not (< x (min l)))) l)')" "$nonempty")"
task last    "$(cases '(last (head c))'    '(((1 2 3) 3) ((7) 7) ((4 4 9) 9))')" \
  "$(prop "$(every '(= (last l) (nth l (- (len l) 1)))' '(= (last (cons 99 l)) (last l))')" "$nonempty")"
task product "$(cases '(product (head c))' '(((1 2 3) 6) (() 1) ((10) 10) ((-1 4) -4))')" \
  "$(prop "$(every '(= (product l) (fold * 1 l))' '(= (product (cons 3 l)) (* 3 (product l)))')" "$gen")"
task sortdown "$(cases '(sortdown (head c))' '(((3 1 2) (3 2 1)) (() ()) ((5 5 1) (5 5 1)) ((6 7 8 9) (9 8 7 6)))')" \
  "$(printf "(all (fn (l) (let (s (sortdown l)) %s)) %s)" "$(sorted '(fn (a b) (< b a))' s)" "$gen")"
task median  "$(cases '(median (head c))'  '(((3 1 2) 2) ((5) 5) ((9 1 5 7 3) 5))')" \
  "$(prop "$(every '(has l (median l))' '(< (* 2 (len (filter (fn (x) (< x (median l))) l))) (len l))' '(< (* 2 (len (filter (fn (x) (< (median l) x)) l))) (len l))')" "$odd")"
task bottom  "$(cases '(bottom (head (head c)) (nth (head c) 1))' '(((2 (3 9 1 7)) (1 3)) ((1 (4)) (4)) ((3 (5 4 3 2 1)) (1 2 3)))')" \
  "$(topk bottom "$(pick '<' '<')")"

echo "--- words it made"; for w in max reverse range sum sort top min last product sortdown median bottom; do [ -f "$w.am" ] && { echo "; $w"; tail -n +2 "$w.am"; }; done
echo "--- strength"; ./amorph run use
echo "--- greptides (frustration satisfaction energy fatigue curiosity)"; ./amorph run mood
echo "--- model calls"; [ -f .amorph/ledger ] && wc -l < .amorph/ledger || echo 0
# keep the replies, so the same run can be replayed from the repo
for k in neural failed; do mkdir -p .amorph/$k && cp -R .amorph/$k/. "$here/.amorph/$k/"; done
