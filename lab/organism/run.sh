#!/bin/sh
# organism: does a tree whose output binds to it grow words a model cannot write in one reply? Design and argument: doc/organism.md.
#
# PRE-REGISTRATION. Written and committed before any real run; nothing below (tasks, cap, passes, call limits, scoring) changes after the first real run.
#   Hypotheses.  H1: bound lands more of the 26 tasks than unbound, at equal calls per task.
#                H2: every task word bound lands after pass 1 calls an earlier word, and the longest chain of calls from a claim-holding word down to primitives is at least 3.
#                H3: at least one claimless word is called by a claim-holding word that lands (a stepping stone nobody supplied). Expected NOT supported.
#   Primary measure: the frontier, the tasks bound landed that unbound did not, at equal calls per task. Secondary, descriptive: tasks landed by pass; calls; bytes of the library;
#   depth (population.tsv); claimless words made, called and removed. Depth alone is not evidence: a wrapper adds depth and no frontier.
#   n = 1 run, one cap, one pool; indicative only, no test of significance is meant. A rerun is reported alongside the first. The unsolved are reported like the solved.
#
# The pool: the 26 study tasks (maze/*.lean.claim whose claim is Amorph.Study.*: 20 grow, 6 held out), all open from the start, tried in alphabetical order each pass.
# The cap: ORGANISM_CAP=400 characters (dev/cap; leanact counts characters, the kernel has no byte length), fixed from study run 1 before this run.
#
# bound:   passes over the open tasks. Each attempt is one real call in a fresh copy of the tree (lab/maze/run.sh, MAZE_TASK_CAP=1) seeded from the trunk library (MAZE_WORDS), library on.
#          A reply that lands, as the task's word or as a claimless def, is frozen back to the trunk as lab/study/run.sh freezes (words, law, stamp); a failed attempt leaves nothing.
#          At the end of a pass a claimless word is deleted if it is not called, directly or through other words, by a word that holds a claim, and it landed two or more passes ago;
#          the rest are renumbered in order and the stamp redrawn. Stop: a pass in which no word lands, or ORGANISM_PASSES=5 passes, or 60 real calls (ORGANISM_BOUND=60).
# unbound: the control that cannot bind its own output. AMORPH_LEAN_LIBRARY=off, same prompt, same cap, same permission to write a def; its words are written and never shown or carried.
#          Each task gets as many tries as bound made on it, in one copy with dev/stderr carried (so it has the retry information bound lacks), at most 40 real calls (ORGANISM_UNBOUND=40).
# CAP ON REAL CALLS: 100 in all, 60 + 40, from the copies' ledgers (a reply replayed from .amorph/neural is free). Opus makes no call here; it is the environment's author and auditor (doc/organism.md 4).
#
# usage: sh lab/organism/run.sh <scratch dir>   (new or empty). Real calls only with ORGANISM_GO=1; otherwise the script refuses unless MAZE_NEURAL is set, a command that stands in for the model.
# Writes in the scratch dir: organism.tsv (arm, task, landed, pass, tries, calls, reply chars), population.tsv (word, kind, pass landed, bytes, state, callers, depth), trunk/ (the library),
# bound/<pass>-<task> and unbound/<task> (the copies). MAZE_COLD=1 starts every copy with no cached replies (a stand-in then always answers; for tests).
set -eu
lab=$(cd "$(dirname "$0")/.." && pwd); . "$lab/lib.sh"; here=$org
out=${1:?usage: sh lab/organism/run.sh <scratch dir>}
if [ -z "${MAZE_NEURAL:-}" ] && [ "${ORGANISM_GO:-}" != 1 ]; then
  echo "lab/organism/run.sh: refused. A real run makes up to 100 model calls; set ORGANISM_GO=1 to make them, or MAZE_NEURAL='<command>' to stand in for the model." >&2; exit 1
fi
mkdir -p "$out"; out=$(cd "$out" && pwd)
[ -z "$(ls -A "$out")" ] || { echo "lab/organism/run.sh: $out is not empty" >&2; exit 1; }
cap=${ORGANISM_CAP:-400}; passes=${ORGANISM_PASSES:-5}; bmax=${ORGANISM_BOUND:-60}; umax=${ORGANISM_UNBOUND:-40}
pool=$(cd "$here/maze" && grep -l '^claim Amorph.Study\.' *.lean.claim | sed 's/\.lean\.claim$//' | sort)
[ -z "${ORGANISM_TASKS:-}" ] || pool=$(echo $ORGANISM_TASKS | tr ' ' '\n' | sort)   # a smaller pool, for tests
trunk=$out/trunk; W=$trunk/lean/Amorph/Words; mkdir -p "$W" "$trunk/law" "$out/bound" "$out/unbound" "$out/at" "$out/tries"
if [ -n "${MAZE_NEURAL:-}" ]; then echo "organism: stand-in model, no real calls"; else echo "organism: REAL calls (ORGANISM_GO=1), at most $((bmax + umax))"; fi
wfile() { echo "$W/$(echo "$1" | awk '{print toupper(substr($0,1,1)) substr($0,2)}').lean"; }
words() { ls "$W" | sed 's/\.lean$//' | awk '{print tolower(substr($0,1,1)) substr($0,2)}'; }
calls() { lab_calls "$1"; }
chars() { awk -F'\t' 'NR>1 && $2=="turn" {n += $9} END {print n + 0}' "$1/log.tsv"; }
calls_of() { sed 's/--.*//' "$(wfile "$1")" | grep -qw "$2"; }   # does word $1 mention word $2
stamp() { ( cd "$trunk" && { find law lean/Amorph/Words -type f | LC_ALL=C sort | while read -r f; do printf '%s\n' "$f"; cat "$f"; printf '\n'; done; } > ../sealed.txt
  { printf 'blob %d\0' "$(wc -c < ../sealed.txt)"; cat ../sealed.txt; } | sha1sum | cut -d' ' -f1 | tr -d '\n' > lean/checked ); }
# forget: claimless words not reached from a word that holds a claim, and landed two passes ago or more, go; the rest are renumbered in order; the stamp is redrawn
forget() {
  for w in $(words); do [ -f "$trunk/law/$w.lean.claim" ] && echo "$w" || :; done > "$out/keep"
  grew=1; while [ $grew = 1 ]; do grew=0
    for k in $(cat "$out/keep"); do for w in $(words); do grep -qx "$w" "$out/keep" || { calls_of "$k" "$w" && echo "$w" >> "$out/keep" && grew=1 || :; }; done; done
  done
  gone=0; for w in $(words); do
    grep -qx "$w" "$out/keep" || [ $(( $1 - $(cat "$out/at/$w") )) -lt 2 ] || { printf '%s\tclaimless\t%s\t%s\tremoved\t0\t0\n' "$w" "$(cat "$out/at/$w")" "$(wc -c < "$(wfile "$w")" | tr -d ' ')" >> "$out/gone.tsv"; rm "$(wfile "$w")"; gone=1; }
  done
  [ $gone = 0 ] || { i=0; for f in $(for w in $(words); do echo "$(sed -n '1s/^-- \([0-9]*\) .*/\1/p' "$(wfile "$w")") $(wfile "$w")"; done | sort -n | cut -d' ' -f2); do sed -i "1s/^-- [0-9]* /-- $i /" "$f"; i=$((i + 1)); done; stamp; }
}
# try <task> <dir> <extra env>: one attempt; sets used, won, made (the new word, if any)
try() {
  env MAZE_REPLY_CAP=$cap $3 sh "$lab/maze/run.sh" "$2" 1000 "$1.lean" > "$2.out" 2>&1 || echo "organism: $1 ended with an error, see $2.out" >&2
  used=$(calls "$2"); won=$(awk -F'\t' 'NR==2 {print $2}' "$2/summary.tsv" 2>/dev/null || echo no); made=""
  for f in "$2"/lean/Amorph/Words/*.lean; do [ -f "$f" ] && [ ! -f "$W/$(basename "$f")" ] && made=$(basename "$f" .lean | awk '{print tolower(substr($0,1,1)) substr($0,2)}') || :; done
}
printf 'arm\ttask\tlanded\tpass\ttries\tcalls\treply_chars\n' > "$out/organism.tsv"; : > "$out/gone.tsv"; : > "$out/landed"
# bound
bused=0; p=0
while [ $p -lt "$passes" ] && [ "$bused" -lt "$bmax" ]; do
  p=$((p + 1)); got=0
  for t in $pool; do
    grep -qx "$t" "$out/landed" && continue; [ "$bused" -lt "$bmax" ] || break
    d=$out/bound/p$p-$t; try "$t" "$d" "MAZE_WORDS=$trunk MAZE_TASK_CAP=1 MAZE_CAP=1 ${MAZE_COLD:+MAZE_COLD=1}"
    bused=$((bused + used)); echo $(( $(cat "$out/tries/$t" 2>/dev/null || echo 0) + 1 )) > "$out/tries/$t"
    if [ -n "$made" ]; then cp "$d/lean/Amorph/Words/"*.lean "$W/" ; cp "$d"/law/*.lean.claim "$trunk/law/" 2>/dev/null || :; cp "$d/lean/checked" "$trunk/lean/checked"; echo $p > "$out/at/$made"; got=$((got + 1)); fi
    [ "$won" = yes ] && echo "$t" >> "$out/landed"
    printf 'bound\t%s\t%s\t%s\t1\t%s\t%s\n' "$t" "$won" "$p" "$used" "$(chars "$d")" >> "$out/organism.tsv"
  done
  forget "$p"
  echo "pass $p: $(wc -l < "$out/landed" | tr -d ' ') of $(echo $pool | wc -w | tr -d ' ') tasks landed, $got words landed, $(words | wc -l | tr -d ' ') in the library, $bused calls"
  [ "$got" -gt 0 ] || break
done
# population: one row per word, those removed too. callers: words that hold a claim and mention it; depth: the longest chain of words below it, itself counted
for w in $(words); do echo 1 > "$out/at/d-$w"; done
for i in $(words); do for w in $(words); do for v in $(words); do [ "$w" != "$v" ] && calls_of "$w" "$v" && [ "$(cat "$out/at/d-$w")" -le "$(cat "$out/at/d-$v")" ] && echo $(( $(cat "$out/at/d-$v") + 1 )) > "$out/at/d-$w" || :; done; done; done
{ printf 'word\tkind\tpass\tbytes\tstate\tcallers\tdepth\n'
  for w in $(words); do
    k=claimless; [ -f "$trunk/law/$w.lean.claim" ] && k=task
    n=0; for c in $(words); do [ "$c" != "$w" ] && [ -f "$trunk/law/$c.lean.claim" ] && calls_of "$c" "$w" && n=$((n + 1)) || :; done
    printf '%s\t%s\t%s\t%s\tkept\t%s\t%s\n' "$w" "$k" "$(cat "$out/at/$w")" "$(wc -c < "$(wfile "$w")" | tr -d ' ')" "$n" "$(cat "$out/at/d-$w")"
  done; cat "$out/gone.tsv"; } > "$out/population.tsv"
# unbound
uused=0
for t in $pool; do
  n=$(cat "$out/tries/$t" 2>/dev/null || echo 0); [ "$n" -gt $((umax - uused)) ] && n=$((umax - uused)); [ "$n" -gt 0 ] || continue
  try "$t" "$out/unbound/$t" "AMORPH_LEAN_LIBRARY=off MAZE_TASK_CAP=$n MAZE_CAP=$n ${MAZE_COLD:+MAZE_COLD=1}"
  uused=$((uused + used)); printf 'unbound\t%s\t%s\t-\t%s\t%s\t%s\n' "$t" "$won" "$n" "$used" "$(chars "$out/unbound/$t")" >> "$out/organism.tsv"
done
b=$(awk -F'\t' '$1=="bound" && $3=="yes"' "$out/organism.tsv" | wc -l | tr -d ' '); u=$(awk -F'\t' '$1=="unbound" && $3=="yes"' "$out/organism.tsv" | wc -l | tr -d ' ')
f=$(awk -F'\t' '$1=="unbound" && $3=="yes" {print $2}' "$out/organism.tsv" | sort > "$out/u.txt"; sort "$out/landed" | comm -23 - "$out/u.txt" | wc -l | tr -d ' ')
echo "== organism.tsv, population.tsv: landed bound $b, unbound $u, frontier $f; claimless made $(awk -F'\t' '$2=="claimless"' "$out/population.tsv" | wc -l | tr -d ' '), removed $(wc -l < "$out/gone.tsv" | tr -d ' '); calls bound $bused, unbound $uused of at most $((bmax + umax))"
