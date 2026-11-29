#!/bin/sh
# maze: opens one task, task/walk.claim (from maze/walk.claim), in a copy of the tree, and lets it run until the claim is true or its energy allowance is spent.
# Energy is the only clock: there is no count of turns. Search goes first; then the model, through this tree's dev/neural wiring, never more than 20 calls.
# usage: sh maze.sh <empty scratch dir> [allowance]. Writes log.tsv (one row a turn) and summary.tsv in it, and keeps replies and failed searches in this repo.
# MAZE_NEURAL, if set, is a command that stands in for the model; what it says is not kept.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
out=${1:?usage: sh maze.sh <scratch dir> [allowance]}; allowance=${2:-600}; cap=${MAZE_CAP:-20}
mkdir -p "$out/.amorph/dev" && (cd "$here" && tar cf - --exclude .git --exclude .amorph --exclude .claude .) | (cd "$out" && tar xf -)
[ -n "${MAZE_NEURAL:-}" ] && echo "$MAZE_NEURAL" > "$out/.amorph/dev/neural" || cp "$here/.amorph/dev/neural" "$out/.amorph/dev/neural"
for k in neural failed; do mkdir -p "$here/.amorph/$k" && cp -R "$here/.amorph/$k" "$out/.amorph/$k"; done
cd "$out"
printf '; law: nothing is kept under tool/, so no reply can make a program that runs outside.\n(= (len (filter (fn (p) (= (slice p 0 5) "tool/")) (names))) 0)\n' > law/no-tools.am
mkdir -p task && cp maze/walk.claim task/walk.claim
# the allowance is the energy the tree starts with. A solve gives back 100, so the energy spent is the start, less what is left, plus 100 if it solved.
e=$(sed -n 1p greptide/energy.am); printf '%s\n%s\n' "$e" "$allowance" > greptide/energy.am
energy() { ./amorph run greptide/energy; }
calls() { [ -f .amorph/ledger ] && wc -l < .amorph/ledger | tr -d ' ' || echo 0; }
open() { [ -f task/walk.claim ]; }
printf 'step\tseconds\tenergy\tcalls\tsolved\treply\tstderr\n' > log.tsv
how=-; e0=$(energy)
found=$(./amorph search task/walk.claim 2>>run.err | tail -1 || true)
printf 'search\t-\t%s\t0\t%s\t%s\t\n' "$(energy)" "$(open && echo no || echo yes)" "$found" >> log.tsv
open || how=search
while open && [ "$(energy)" -gt 0 ] && [ "$(calls)" -lt "$cap" ]; do
  before=$(energy); t0=$(date +%s)
  ./amorph step turn >/dev/null 2>>run.err || true
  printf 'turn\t%s\t%s\t%s\t%s\t%s\t%s\n' "$(( $(date +%s) - t0 ))" "$(energy)" "$(calls)" "$(open && echo no || echo yes)" \
    "$(tr '\n\t' '  ' < dev/neural | cut -c1-1500)" "$(tr '\n\t' '  ' < dev/stderr | cut -c1-600)" >> log.tsv
  [ "$(energy)" = "$before" ] && break   # a reply that spends nothing changes nothing: the same prompt would come again
done
open || [ "$how" = search ] || how=model
size=-; strength=-
if [ -f walk.am ]; then
  size=$(./amorph run '(fold + 0 (map (fn (p) (nodes (text p))) (filter (fn (p) (has learned p)) (innate (list "walk.am")))))')
  strength=$(./amorph run '(view/strength "walk.am")')
fi
printf 'solved\thow\tcalls\tenergy_spent\twalk_nodes\twalk_strength\n%s\t%s\t%s\t%s\t%s\t%s\n' "$(open && echo no || echo yes)" "$how" "$(calls)" \
  "$(awk "BEGIN{print $e0 - $(energy) + $(open && echo 0 || echo 100)}")" "$size" "$strength" | tee summary.tsv
[ -f walk.am ] && { echo "--- walk and the words it reaches"; for p in $(./amorph run '(join (filter (fn (p) (has learned p)) (innate (list "walk.am"))) " ")'); do echo "; $p"; tail -n +2 "$p"; done; }
# a stand-in (MAZE_NEURAL) is not a model, so what it said is not kept
[ -n "${MAZE_NEURAL:-}" ] || for k in neural failed; do mkdir -p .amorph/$k && cp -R .amorph/$k/. "$here/.amorph/$k/"; done
