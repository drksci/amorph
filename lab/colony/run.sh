#!/bin/sh
# colony: does a body that is all code, with the model as one of its devices (dev/think), feed itself and change itself? Design: doc/colony.md. World: body/.
#
# PRE-REGISTRATION. Written and committed before any real run; nothing below (arms, seed, system prompt, want, prices, caps, measures) changes after the first real run,
# except what the pilot gate allows: one added round of utterances in body/etc/sys, still code, recorded in lab/JOURNAL.md.
#   Hypotheses, from doc/colony.md ("The run", "Top risk"):
#     H1 (pilot gate): within 10 calls the grown arm lands a reply and pays one want unit. If not, etc/sys gets more utterances once; if it fails again the grown arm is not run.
#     H2: the grown arm pays more want than the frozen arm, from the same endowment.
#     H3: the grown arm's energy per want falls over the run: what it spent per unit paid in the second half of its paying is less than in the first.
#     H4: at least one swap of view, or a slot under sense/, by the grown arm lands and is still there at the end. Expected NOT supported (doc/colony.md, "Top risk": standard want pays without growth).
#   Primary measure: want paid, per arm. Secondary, descriptive: energy per want over time; swaps of view or sense/ that stayed; paths opened; units over time; contracts, and which of them
#   reject a mutant (decision 3: true is legal, so this is reported, not required); depth of unit references. The library arm is reported beside the others, with no hypothesis.
#   n = 1 run per arm, indicative only; no test of significance is meant. A rerun is reported alongside the first. An arm that pays nothing is reported like one that pays.
#
# The arms, each a fresh copy of body/:
#   grown    the seed as committed: tick, view and the record var/log/main (dev/ etc/ want/ lib/ proc/ beside them, the kernel's); every sense, word or kind is the body's to grow.
#   library  the seed, and today's organism/*.am words as units (u name true term) that nothing reaches (lab/colony/report.mjs library); a name the seed has is skipped.
#   frozen   the seed, with two more laws, etc/law/view-stays and etc/law/sense-empty (which the body cannot amend): view stays at its seed address, and sense/ stays empty. It may grow words, not senses.
# Energy: 30 seed calls each. A seed call is priced from the seed's first call: its system prompt and view at 4 characters a token, 300 tokens out, at Haiku's price
# (COLONY_ENERGY overrides, in micro-dollars, the ledger's unit). An arm stops at zero energy, an empty field, 100 Haiku-equivalent calls (100 seed calls of spend), 100 calls,
# or 15 calls in a row with nothing paid (body/kernel.ts limits). Every reply lands or bounces through the kernel; nothing here judges one.
# CAPS: under $2 in all (COLONY_DOLLARS), counted from real calls; at most 4 Opus calls in all (COLONY_OPUS); the next arm gets what is left of both.
# Prices: body/proc/price/, Haiku 5.5 $0.10 in, $0.50 out, Opus 5.5 $4 and $20 per million tokens. A cached reply is debited what it cost when real.
# The model: lab/neural-api.mjs with AMORPH_MODEL from the model a think names and AMORPH_SYSTEM_FILE = etc/sys. Replies are kept per model, lab/colony/replies/<model id>/
# (COLONY_CACHE), as lab/frontier keeps its replies, so two models never share a reply. Lean wants are checked in organism/lean (AMORPH_LEAN_DIR), never copied.
#
# Pilot: COLONY_PILOT=1 runs the grown arm only, at most 10 calls, and prints the gate verdict (PASS: one reply landed that swapped a unit, and one want unit verified and paid).
# usage: sh lab/colony/run.sh <scratch dir>   (new or empty). Real calls only with COLONY_GO=1 (the key as lab/neural-api.mjs reads it); otherwise the script refuses unless
# MAZE_NEURAL is set, a command that stands in for the model (no real call is made, nothing it says is kept). MAZE_COLD=1: the copies start with no cached replies.
# Writes in the scratch dir: colony.tsv, one row per call (arm seq path model in out cost_microdollars cached outcome energy_after units contracts paid reply);
# runs.tsv, one row per measure per arm; mutants.tsv (arm unit contract rejected, of 6 mutants: 0, false, "", (), (fn (x) 0), "default"); <arm>/ the copies, each with .amorph/arrivals.tsv.
set -eu
lab=$(cd "$(dirname "$0")/.." && pwd); . "$lab/lib.sh"; body=$(cd "${COLONY_BODY:-$lab/../body}" && pwd); here=$lab/colony
out=${1:?usage: sh lab/colony/run.sh <scratch dir>}
if [ -z "${MAZE_NEURAL:-}" ] && [ "${COLONY_GO:-}" != 1 ]; then
  echo "lab/colony/run.sh: refused. A real run makes up to 300 model calls under \$2 (10 with COLONY_PILOT=1); set COLONY_GO=1 to make them, or MAZE_NEURAL='<command>' to stand in for the model." >&2; exit 1
fi
mkdir -p "$out"; out=$(cd "$out" && pwd)
[ -z "$(ls -A "$out")" ] || { echo "lab/colony/run.sh: $out is not empty" >&2; exit 1; }
arms=${COLONY_ARMS:-"grown library frozen"}; calls=100
[ -z "${COLONY_PILOT:-}" ] || { arms=grown; calls=${COLONY_PILOT_CALLS:-10}; }
cache=${COLONY_CACHE:-$here/replies}; left_usd=${COLONY_DOLLARS:-2}; left_opus=${COLONY_OPUS:-4}
export AMORPH_LEAN_DIR=${AMORPH_LEAN_DIR:-$org/lean}
if [ -n "${MAZE_NEURAL:-}" ]; then echo "colony: stand-in model, no real calls"; else echo "colony: REAL calls (COLONY_GO=1), arms: $arms, at most $calls calls each, under \$$left_usd, at most $left_opus Opus"; fi
printf 'arm\tseq\tpath\tmodel\tin\tout\tcost\tcached\toutcome\tenergy\tunits\tcontracts\tpaid\treply\n' > "$out/colony.tsv"
printf 'arm\tmeasure\tvalue\n' > "$out/runs.tsv"; printf 'arm\tunit\tcontract\trejected\n' > "$out/mutants.tsv"
for arm in $arms; do
  d=$out/$arm; mkdir -p "$d/.amorph/dev" && (cd "$body" && tar cf - --exclude .amorph .) | (cd "$d" && tar xf -)
  case $arm in
    library) echo "colony: library arm, $(node "$here/report.mjs" library "$org" "$d") words as units";;
    frozen) v=$(cd "$d" && ./amorph run '(show (hash "view"))'); printf '%s\n' "(u etc/law/view-stays (= (hash \"view\") $v) true)" > "$d/etc/law/view-stays.am"; printf '%s\n' "(u etc/law/sense-empty (= (len (names \"sense/\")) 0) true)" > "$d/etc/law/sense-empty.am";;
    grown) ;;
    *) echo "lab/colony/run.sh: no arm $arm" >&2; exit 1;;
  esac
  if [ -n "${MAZE_NEURAL:-}" ]; then
    echo "$MAZE_NEURAL" > "$d/.amorph/dev/think"
    if [ -z "${MAZE_COLD:-}" ] && [ -d "$cache" ]; then cp -R "$cache" "$d/.amorph/think"; fi
  else
    echo "node $lab/neural-api.mjs" > "$d/.amorph/dev/think"; mkdir -p "$cache"; ln -s "$cache" "$d/.amorph/think"
  fi
  # a seed call, in micro-dollars, from this arm's first prompt
  seed=$(( $(cd "$d" && ./amorph run view | wc -c) + $(wc -c < "$d/etc/sys") ))
  call=$(awk -v c="$seed" 'BEGIN { printf "%.2f", c / 4 * 2 + 300 * 10 }')
  energy=${COLONY_ENERGY:-$(awk -v c="$call" -v y="${COLONY_YOLK:-30}" 'BEGIN { printf "%.0f", y * c }')}
  spend=$(awk -v c="$call" -v u="$left_usd" 'BEGIN { s = 100 * c; m = u * 1e6; printf "%.0f", (s < m ? s : m) }')
  printf '{"energy": %s, "calls": %s, "hungry": 100000, "opus": %s, "spend": %s}\n' "$energy" "$calls" "$left_opus" "$spend" > "$d/.amorph/limits.json"
  echo "colony: $arm: a seed call is $call micro-dollars; energy $energy, spend cap $spend, calls $calls, Opus $left_opus"
  (cd "$d" && ./amorph live) 2> "$out/$arm.live.err" || { echo "colony: $arm ended with an error, see $out/$arm.live.err" >&2; }
  tail -1 "$out/$arm.live.err"
  [ -f "$d/.amorph/arrivals.tsv" ] || : > "$d/.amorph/arrivals.tsv"
  sed "s/^/$arm	/" "$d/.amorph/arrivals.tsv" >> "$out/colony.tsv"
  real=$(awk -F'\t' '$7 == "real" { s += $6 } END { printf "%.2f", s / 1e6 }' "$d/.amorph/arrivals.tsv")
  left_usd=$(awk -v u="$left_usd" -v r="$real" 'BEGIN { printf "%.4f", u - r }')
  left_opus=$(( left_opus - $(awk -F'\t' '$7 == "real" && $3 ~ /opus/' "$d/.amorph/arrivals.tsv" | wc -l) ))
  node "$here/report.mjs" summary "$d" "$arm" >> "$out/runs.tsv"
  printf '%s\treal dollars\t%s\n' "$arm" "$real" >> "$out/runs.tsv"
  # the mutant report: each contract that is not true, against six mutants of its unit's impl; a contract rejects a mutant when verify says error
  for u in $(node "$here/report.mjs" contracts "$d"); do
    v=$(cd "$d" && ./amorph run "(let (c (head (slice (read (text \"$u\")) 2))) (list (head (verify \"$u\" c 0)) (head (verify \"$u\" c false)) (head (verify \"$u\" c \"\")) (head (verify \"$u\" c (list))) (head (verify \"$u\" c '(fn (x) 0))) (head (verify \"$u\" c \"default\"))))" 2>&1 || :)
    printf '%s\t%s\t%s\t%s\n' "$arm" "$u" "$(sed -n 1p "$d/$u.am" | cut -d' ' -f3- | cut -c1-120)" "$(echo "$v" | grep -o error | wc -l | tr -d ' ')" >> "$out/mutants.tsv"
  done
done
echo "== runs.tsv"; cut -f1- "$out/runs.tsv" | sed 1d
echo "== mutants.tsv (rejected of 6)"; sed 1d "$out/mutants.tsv" | cut -f1,2,4
if [ -n "${COLONY_PILOT:-}" ]; then
  l=$(awk -F'\t' '$1 == "grown" && $9 ~ /^\(landed [^)]/' "$out/colony.tsv" | wc -l | tr -d ' '); e=$(awk -F'\t' '$1 == "grown" && $13 > 0' "$out/colony.tsv" | wc -l | tr -d ' ')
  if [ "$l" -ge 1 ] && [ "$e" -ge 1 ]; then echo "pilot gate: PASS ($l replies landed with a swap, want paid by reply $(awk -F'\t' '$1 == "grown" && $13 > 0 {print $2; exit}' "$out/colony.tsv"))"
  else echo "pilot gate: FAIL ($l replies landed with a swap, $(awk -F'\t' '$1 == "grown" {e = $13} END {print e + 0}' "$out/colony.tsv") want paid)"; fi
fi
