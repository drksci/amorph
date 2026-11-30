#!/bin/sh
# study: does a library of Lean words grown on one set of tasks help on tasks held out from it? Three phases, one run.
#
# PRE-REGISTRATION. Written and committed before any real run; nothing below (tasks, prompts, caps) changes after the first real run.
#   Hypotheses.  H1: the evolved arm solves more of the 6 held-out tasks than the fresh arm and than the baseline.
#                H2: at equal solves, the evolved arm uses fewer calls and fewer seconds.
#   Primary measure: held-out tasks solved, of 6, per arm.
#   Secondary: model calls, seconds, reply characters (all replies together), per arm.
#   n is tiny: one run, 6 tasks, one sample of replies per cell. The result is indicative only; no test of significance is meant or made.
#   Any rerun is reported alongside the first run, not instead of it. The unsolved and the capped are reported like the solved.
#
# The tasks. Grow: the 20 tasks lean/Amorph/Study.lean numbers 1 to 20 (maze/<name>.lean.claim), easy first, each later one markedly easier given the earlier words.
# Test (held out, harder, each most naturally built from several grow words; their references, in lean/Amorph/StudyRef.lean, are not in the tree an arm sees): errand avoidSet farthestCell withinSteps checkpoint sweep.
#
# The phases.
#   1. grow:   maze.sh over the 20 grow tasks in order, library on, MAZE_TASK_CAP=2 (at most 2 calls on one task), MAZE_CAP=40 (at most 40 in all).
#   2. freeze: lean/Amorph/Words/*, law/*.lean.claim and lean/checked of the grown tree are copied to <dir>/frozen.
#   3. test:   each held-out task on its own, in a new copy of the tree each time, so held-out tasks never help each other; at most 2 calls each, in three arms:
#                evolved  maze.sh seeded with the frozen library (MAZE_WORDS), library on;
#                fresh    maze.sh, library on, no words;
#                baseline baseline.sh, 2 tries, no tree and no library.
# The allowance given to maze.sh is 1000, which is also the most energy a tree can hold (a solve gives back 100 and the top is 1000). A reply costs its number of
# lines, some tens at most, and at most 2 calls are made on a task, so energy never binds: MAZE_TASK_CAP and MAZE_CAP are the only limits.
#
# CAP ON REAL CALLS: 76 in all = 40 grow (20 tasks x 2) + 36 test (6 tasks x 3 arms x 2). The owner approved about 70; STUDY_CAP=70 holds the run to that
# (phases then stop short as the total reaches it). Calls are counted from each copy's ledger, and for the baseline as its tries.
#
# usage: sh study.sh <scratch dir>   (new or empty). Real calls only with STUDY_GO=1. Without it the script refuses unless MAZE_NEURAL is set: a command
# that stands in for the model, and then no real call is made. Writes study.tsv in the scratch dir (arm, task, solved, calls, seconds, reply_chars; one row
# per arm and held-out task) and prints a summary per arm. Also: <dir>/grow (the grown tree and its summary.tsv), <dir>/frozen, <dir>/test/<arm>-<task>.
# For a cheap trial: STUDY_GROW_N=<n> runs only the first n grow tasks, STUDY_TEST_N=<n> only the first n held-out ones.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
out=${1:?usage: sh study.sh <scratch dir>}
if [ -z "${MAZE_NEURAL:-}" ] && [ "${STUDY_GO:-}" != 1 ]; then
  echo "study.sh: refused. A real run makes up to 76 model calls; set STUDY_GO=1 to make them, or MAZE_NEURAL='<command>' to stand in for the model." >&2; exit 1
fi
if [ -n "${MAZE_NEURAL:-}" ]; then echo "study: stand-in model, no real calls"; else echo "study: REAL calls (STUDY_GO=1), at most ${STUDY_CAP:-76}"; fi
mkdir -p "$out"; out=$(cd "$out" && pwd)
[ -z "$(ls -A "$out")" ] || { echo "study.sh: $out is not empty" >&2; exit 1; }
cap=${STUDY_CAP:-76}
grow="moveBy inBounds openCount isDeadEnd isJunction adjacent joinPaths freshNbrs spread region regionSize distMap distTo pathBetween sealCells pathToNearest deadEndCells components legsTotal lostIfSealed"
test_="errand avoidSet farthestCell withinSteps checkpoint sweep"
pick() { n=$1; shift; i=0; for x in "$@"; do [ "$i" -lt "$n" ] && printf '%s ' "$x"; i=$((i + 1)); done; }
grow=$(pick "${STUDY_GROW_N:-20}" $grow); test_=$(pick "${STUDY_TEST_N:-6}" $test_)
used=0
room() { echo $((cap - used)); }
least() { [ "$1" -lt "$2" ] && echo "$1" || echo "$2"; }

# 1. grow
r=$(least 40 "$(room)")
growargs=""; for n in $grow; do growargs="$growargs $n.lean"; done
if [ "$r" -gt 0 ]; then
  echo "== grow: $(echo $grow | wc -w | tr -d ' ') tasks, at most $r calls"
  MAZE_TASK_CAP=2 MAZE_CAP=$r sh "$here/maze.sh" "$out/grow" 1000 $growargs > "$out/grow.out" 2>&1 || echo "study: grow ended with an error, see $out/grow.out" >&2
fi
g=0; [ -f "$out/grow/.amorph/ledger" ] && g=$(wc -l < "$out/grow/.amorph/ledger" | tr -d ' ')
used=$((used + g))
gs=0; [ -f "$out/grow/summary.tsv" ] && gs=$(awk -F'\t' 'NR>1 && $2=="yes"' "$out/grow/summary.tsv" | wc -l | tr -d ' ')
echo "grow: solved $gs of $(echo $grow | wc -w | tr -d ' '), $g calls"

# 2. freeze
mkdir -p "$out/frozen/lean/Amorph/Words" "$out/frozen/law"
if [ -d "$out/grow" ]; then
  cp "$out"/grow/lean/Amorph/Words/*.lean "$out/frozen/lean/Amorph/Words/" 2>/dev/null || true
  cp "$out"/grow/law/*.lean.claim "$out/frozen/law/" 2>/dev/null || true
  [ -f "$out/grow/lean/checked" ] && cp "$out/grow/lean/checked" "$out/frozen/lean/checked"
fi
echo "frozen: $(ls "$out/frozen/lean/Amorph/Words" | wc -l | tr -d ' ') words"

# 3. test
printf 'arm\ttask\tsolved\tcalls\tseconds\treply_chars\n' > "$out/study.tsv"
mkdir -p "$out/test"
row() { printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$1" "$2" "$3" "$4" "$5" "$6" >> "$out/study.tsv"; }
for t in $test_; do
  for arm in evolved fresh baseline; do
    c=$(least 2 "$(room)")
    if [ "$c" -le 0 ]; then row $arm "$t" no 0 0 0; continue; fi
    d="$out/test/$arm-$t"; t0=$(date +%s)
    if [ $arm = baseline ]; then
      sh "$here/baseline.sh" "$d" "$c" "$t.lean" > "$d.out" 2>&1 || echo "study: $arm $t ended with an error, see $d.out" >&2
      s=$(date +%s)
      if [ -f "$d/baseline.tsv" ]; then
        tail -n +2 "$d/baseline.tsv" | awk -F'\t' -v a=$arm -v t="$t" -v s=$((s - t0)) '{printf "%s\t%s\t%s\t%s\t%s\t%s\n", a, t, $2, $3, s, $5}' >> "$out/study.tsv"
        used=$((used + $(tail -n +2 "$d/baseline.tsv" | awk -F'\t' '{print $3}')))
      else row $arm "$t" no 0 $((s - t0)) 0; fi
    else
      if [ $arm = evolved ]; then MAZE_WORDS="$out/frozen"; else MAZE_WORDS=""; fi
      MAZE_WORDS=$MAZE_WORDS MAZE_TASK_CAP=$c MAZE_CAP=$c sh "$here/maze.sh" "$d" 1000 "$t.lean" > "$d.out" 2>&1 || echo "study: $arm $t ended with an error, see $d.out" >&2
      s=$(date +%s)
      if [ -f "$d/summary.tsv" ]; then
        n=$(awk -F'\t' 'NR==2{print $4}' "$d/summary.tsv")
        row $arm "$t" "$(awk -F'\t' 'NR==2{print $2}' "$d/summary.tsv")" "$n" $((s - t0)) "$(awk -F'\t' 'NR>1 && $2=="turn" {n += $9} END {print n + 0}' "$d/log.tsv")"
        used=$((used + n))
      else row $arm "$t" no 0 $((s - t0)) 0; fi
    fi
  done
done

echo "== test, of $(echo $test_ | wc -w | tr -d ' ') held-out tasks (study.tsv)"
printf 'arm\tsolved\tcalls\tseconds\treply_chars\n'
for arm in evolved fresh baseline; do
  awk -F'\t' -v a=$arm -v n="$(echo $test_ | wc -w | tr -d ' ')" '$1==a {s += ($3=="yes"); c += $4; t += $5; r += $6} END {printf "%s\t%d/%d\t%d\t%d\t%d\n", a, s, n, c, t, r}' "$out/study.tsv"
done
echo "total calls: $used of at most $cap"
