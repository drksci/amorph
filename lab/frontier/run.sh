#!/bin/sh
# frontier: does a small model with its own grown library close the gap to a large model on tasks a strong model writes in one go and a small one often gets wrong?
# Design and the tasks: lean/Amorph/Frontier.lean (the eight claims), FrontierRef.lean (references, both from scratch and over the study's grow words, and wrong answers); sizes: sh lab/frontier/lengths.sh.
#
# PRE-REGISTRATION. Written and committed before any real run; nothing below (tasks, arms, prompts, caps, price table) changes after the first real run.
#   Hypotheses.  H1: cold-opus solves at least 2 more of the 8 tasks than cold-haiku. This is the gap. If H1 fails the study is VOID: with no gap there is nothing to close, and the
#                other hypotheses are then reported but not read.
#                H2: grown solves at least 2 more than cold-haiku (the library helps the small model).
#                H3: grown is within 1 task of cold-opus (grown >= cold-opus - 1) at under a fifth of its estimated cost (cost(grown) * 5 < cost(cold-opus)).
#                H4 (reported, not tested): on the tasks where a grown reply calls a grown word, its replies are shorter than cold-haiku's on the same task (characters, summed).
#   Primary measure: tasks solved of 8, per arm. Secondary: calls, tokens in and out, seconds, reply characters, estimated cost, per arm, and which grown words each grown reply calls.
#   n is tiny: one run, 8 tasks, one sample of replies per cell, no test of significance is meant. Any rerun is reported alongside the first. The unsolved are reported like the solved.
#
# The tasks (maze/<name>.lean.claim, claims Amorph.Frontier.<name>Claim): keyDoors tourAny countShortest breakWalls cutCells patrol farthestPair nested.
# The arms, each task in a fresh copy of the tree (lab/maze/run.sh, MAZE_TASK_CAP=2: at most 2 calls on one task), the same prompt apart from what the library adds:
#   grown       Haiku (claude-haiku-5-5) with a frozen library: FRONTIER_TRUNK=<a dir with lean/Amorph/Words/*, law/*.lean.claim, lean/checked>; if unset, the library grown in study run 1,
#               lab/study/runs/1/frozen (20 words, none of them written for these tasks). Library on.
#   cold-haiku  Haiku, no words.
#   cold-opus   Opus (claude-opus-5-5), no words.
# The model is chosen per cell by AMORPH_MODEL (lab/neural-api.mjs). The kernel caches replies by the address of the prompt, so two models would be given each other's replies from one
# cache: each model has its own, lab/frontier/replies/<model>/ (MAZE_CACHE, lab/lib.sh), linked into each copy. Nothing in organism/.amorph is read or written for replies. The reply cap is the same
# for all arms (FRONTIER_MAX_TOKENS, default 16000: both models think before they write, and that counts against the cap).
# Cost is estimated from the tokens neural-api.mjs reports (MAZE_USAGE, lab/lib.sh) at PRICE_*, dollars per million tokens, the published prices of 2026-11-03:
#   Haiku 5.5 in 0.10 out 0.50 (prompts up to 100K tokens); Opus 5.5 in 4.00 out 20.00. Override with PRICE_HAIKU_IN, PRICE_HAIKU_OUT, PRICE_OPUS_IN, PRICE_OPUS_OUT. A reply replayed from the cache
#   costs no call and reports no tokens (column replayed); the cost of a replayed run is then understated.
#
# CAP ON REAL CALLS: 8 tasks x 3 arms x 2 calls = 48 at most, printed before a run. Real calls only with FRONTIER_GO=1; without it the script refuses unless MAZE_NEURAL is set, a command that
# stands in for the model (then no real call is made and no reply is kept).
#
# usage: sh lab/frontier/run.sh <scratch dir>   (new or empty). Writes frontier.tsv (arm, task, solved, calls, turns, replayed, in_tokens, out_tokens, seconds, reply_chars, words) and summary.txt in it,
# and prints the summary; the copies are <dir>/cells/<arm>-<task>, the library used <dir>/trunk.
# FRONTIER_ARMS="<arms>" and FRONTIER_TASKS="<tasks>" run a part. FRONTIER_JOBS=<n> (default 4) cells run at once, each in its own copy; seconds then include some contention.
# "words" is the grown words a reply mentions (a word of the library as a whole word in the first 1500 characters of any reply to the cell); a local name equal to a word's would count too.
set -eu
lab=$(cd "$(dirname "$0")/.." && pwd); . "$lab/lib.sh"
out=${1:?usage: sh lab/frontier/run.sh <scratch dir>}
all_tasks="keyDoors tourAny countShortest breakWalls cutCells patrol farthestPair nested"
tasks=${FRONTIER_TASKS:-$all_tasks}; arms=${FRONTIER_ARMS:-"grown cold-haiku cold-opus"}
max=$(( $(echo $tasks | wc -w) * $(echo $arms | wc -w) * 2 ))
if [ -z "${MAZE_NEURAL:-}" ] && [ "${FRONTIER_GO:-}" != 1 ]; then
  echo "lab/frontier/run.sh: refused. A real run makes up to $max model calls (8 tasks x 3 arms x 2); set FRONTIER_GO=1 to make them, or MAZE_NEURAL='<command>' to stand in for the model." >&2; exit 1
fi
if [ -n "${MAZE_NEURAL:-}" ]; then echo "frontier: stand-in model, no real calls"; else echo "frontier: REAL calls (FRONTIER_GO=1), at most $max"; fi
for t in $tasks; do [ -f "$org/maze/$t.lean.claim" ] || { echo "lab/frontier/run.sh: no task $t" >&2; exit 1; }; done
trunk=${FRONTIER_TRUNK:-$lab/study/runs/1/frozen}
case " $arms " in *" grown "*) [ -d "$trunk/lean/Amorph/Words" ] || { echo "lab/frontier/run.sh: no library for the grown arm: $trunk/lean/Amorph/Words is not a directory (set FRONTIER_TRUNK)" >&2; exit 1; };; esac
mkdir -p "$out"; out=$(cd "$out" && pwd)
[ -z "$(ls -A "$out")" ] || { echo "lab/frontier/run.sh: $out is not empty" >&2; exit 1; }
mkdir -p "$out/cells" "$out/trunk"; [ ! -d "$trunk" ] || cp -R "$trunk"/. "$out/trunk/"
cache=${FRONTIER_CACHE:-$lab/frontier/replies}
words=""; [ ! -d "$out/trunk/lean/Amorph/Words" ] || words=$(ls "$out/trunk/lean/Amorph/Words" | sed 's/\.lean$//' | awk '{print tolower(substr($0,1,1)) substr($0,2)}')
jobs=${FRONTIER_JOBS:-4}
export AMORPH_MAX_TOKENS=${FRONTIER_MAX_TOKENS:-16000}
printf 'arm\ttask\tsolved\tcalls\tturns\treplayed\tin_tokens\tout_tokens\tseconds\treply_chars\twords\n' > "$out/frontier.tsv"
# cell <arm> <task>: one task in a fresh copy; leaves its row in <dir>.row
cell() {
  arm=$1; t=$2; d="$out/cells/$arm-$t"
  case $arm in cold-opus) model=claude-opus-5-5;; *) model=claude-haiku-5-5;; esac
  case $arm in grown) w="$out/trunk";; *) w="";; esac
  : > "$d.usage"; t0=$(date +%s)
  AMORPH_MODEL=$model MAZE_CACHE="$cache/$model" MAZE_USAGE="$d.usage" MAZE_WORDS=$w MAZE_TASK_CAP=2 MAZE_CAP=2 sh "$lab/maze/run.sh" "$d" 1000 "$t.lean" > "$d.out" 2>&1 || echo "frontier: $arm $t ended with an error, see $d.out" >&2
  secs=$(( $(date +%s) - t0 ))
  solved=no; calls=0; turns=0; chars=0; mention="-"
  if [ -f "$d/summary.tsv" ]; then
    solved=$(awk -F'\t' 'NR==2{print $2}' "$d/summary.tsv"); calls=$(awk -F'\t' 'NR==2{print $4}' "$d/summary.tsv")
    turns=$(awk -F'\t' 'NR>1 && $2=="turn"' "$d/log.tsv" | wc -l | tr -d ' ')
    chars=$(awk -F'\t' 'NR>1 && $2=="turn" {n += $9} END {print n + 0}' "$d/log.tsv")
    if [ $arm = grown ]; then
      awk -F'\t' 'NR>1 && $2=="turn" {print $7}' "$d/log.tsv" > "$d.replies"; l=""
      for x in $words; do grep -qw -- "$x" "$d.replies" && l="$l,$x" || :; done; [ -z "$l" ] || mention=${l#,}
    fi
  fi
  tok=$(awk '/^neural-api: .* in [0-9]+ out [0-9]+/ {i += $4; o += $6} END {printf "%d\t%d", i, o}' "$d.usage")
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$arm" "$t" "$solved" "$calls" "$turns" "$((turns - calls))" "$tok" "$secs" "$chars" "$mention" > "$d.row"
}
pids=""
for t in $tasks; do for arm in $arms; do
  while :; do live=""; for p in $pids; do kill -0 "$p" 2>/dev/null && live="$live $p"; done; pids=$live; [ "$(echo $pids | wc -w)" -lt "$jobs" ] && break; sleep 1; done
  cell $arm "$t" & pids="$pids $!"
done; done
wait
for t in $tasks; do for arm in $arms; do cat "$out/cells/$arm-$t.row" >> "$out/frontier.tsv"; done; done

# summary
n=$(echo $tasks | wc -w | tr -d ' ')
pi_h=${PRICE_HAIKU_IN:-0.10}; po_h=${PRICE_HAIKU_OUT:-0.50}; pi_o=${PRICE_OPUS_IN:-4.00}; po_o=${PRICE_OPUS_OUT:-20.00}
{
printf 'frontier, %s tasks (frontier.tsv)\n' "$n"
printf 'arm\tsolved\tcalls\tin_tokens\tout_tokens\tseconds\treply_chars\test_cost_usd\n'
for arm in $arms; do
  case $arm in cold-opus) pi=$pi_o; po=$po_o;; *) pi=$pi_h; po=$po_h;; esac
  awk -F'\t' -v a=$arm -v n=$n -v pi=$pi -v po=$po '$1==a {s += ($3=="yes"); c += $4; i += $7; o += $8; t += $9; r += $10} END {printf "%s\t%d/%d\t%d\t%d\t%d\t%d\t%d\t%.4f\n", a, s, n, c, i, o, t, r, (i * pi + o * po) / 1000000}' "$out/frontier.tsv"
done
echo "prices, \$ per million tokens: haiku in $pi_h out $po_h; opus in $pi_o out $po_o"
sol() { awk -F'\t' -v a=$1 '$1==a {s += ($3=="yes")} END {print s + 0}' "$out/frontier.tsv"; }
cost() { case $1 in cold-opus) pi=$pi_o; po=$po_o;; *) pi=$pi_h; po=$po_h;; esac; awk -F'\t' -v a=$1 -v pi=$pi -v po=$po '$1==a {i += $7; o += $8} END {printf "%.6f", (i * pi + o * po) / 1000000}' "$out/frontier.tsv"; }
has_arm() { case " $arms " in *" $1 "*) return 0;; *) return 1;; esac; }
if has_arm cold-haiku && has_arm cold-opus; then
  h=$(sol cold-haiku); o=$(sol cold-opus)
  if [ "$o" -ge $((h + 2)) ]; then echo "H1 (gap: cold-opus >= cold-haiku + 2): supported, $o against $h"; else echo "H1 (gap: cold-opus >= cold-haiku + 2): NOT supported, $o against $h. The study is VOID: there is no gap to close; what follows is reported, not read."; fi
fi
if has_arm grown && has_arm cold-haiku; then
  g=$(sol grown); h=$(sol cold-haiku)
  if [ "$g" -ge $((h + 2)) ]; then echo "H2 (grown >= cold-haiku + 2): supported, $g against $h"; else echo "H2 (grown >= cold-haiku + 2): NOT supported, $g against $h"; fi
fi
if has_arm grown && has_arm cold-opus; then
  g=$(sol grown); o=$(sol cold-opus); cg=$(cost grown); co=$(cost cold-opus)
  fifth=$(awk -v g=$cg -v o=$co 'BEGIN {if (o > 0) print (g * 5 < o) ? "yes" : "no"; else print "n/a"}')
  if [ "$g" -ge $((o - 1)) ] && [ "$fifth" = yes ]; then v=supported; elif [ "$fifth" = n/a ]; then v="cost n/a (no tokens recorded)"; else v="NOT supported"; fi
  echo "H3 (grown within 1 task of cold-opus, at under a fifth of its cost): $v; solved $g against $o, est. cost \$$cg against \$$co, under a fifth: $fifth"
fi
if has_arm grown && has_arm cold-haiku; then
  echo "H4 (reported): reply characters where a grown reply mentions a grown word, grown against cold-haiku"
  awk -F'\t' '$1=="grown" && $11!="-" {g[$2] = $10; w[$2] = $11} $1=="cold-haiku" {c[$2] = $10} END {for (t in g) {printf "  %s\t%d\t%d\t%s\n", t, g[t], c[t], w[t]; sg += g[t]; sc += c[t]; k++} printf "  total over %d tasks\t%d\t%d\n", k + 0, sg, sc}' "$out/frontier.tsv" | sort
fi
} > "$out/summary.txt"
cat "$out/summary.txt"
