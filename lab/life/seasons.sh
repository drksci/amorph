#!/bin/sh
# seasons: does what is learned once stop costing thought? (doc/binding.md) Rounds of number wants are posted one after another, each when the
# field is empty: repeats of earlier functions under new names with new cases, one new function a round, and in round 4 fibAt_4 keeps the
# type and stem of fibAt but its cases are the Lucas numbers (the perturbation). Arm A is seeded with a binding tick and one binder,
# bind/habit (lab/life/seasons/seed); arm B is the seed body unchanged. Energy is endowed once and carries across rounds.
# usage: sh lab/life/seasons.sh <scratch dir> [A|B]   real calls only with LIFE_GO=1, else MAZE_NEURAL='<command>' stands in for the model.
# Writes <dir>/seasons.tsv: round seq path model in out cost cached outcome energy paid
set -eu
here=$(cd "$(dirname "$0")" && pwd); lab=$(cd "$here/.." && pwd); . "$lab/lib.sh"
d=${1:?usage: sh lab/life/seasons.sh <dir> [A|B]}; arm=${2:-A}
[ -n "${MAZE_NEURAL:-}" ] || [ "${LIFE_GO:-}" = 1 ] || { echo "seasons: refused without LIFE_GO=1 or MAZE_NEURAL" >&2; exit 1; }
[ ! -e "$d" ] || { echo "seasons: $d exists" >&2; exit 1; }
mkdir -p "$d/.amorph/dev" && (cd "$here/../../body" && tar cf - --exclude .amorph .) | (cd "$d" && tar xf -) && d=$(cd "$d" && pwd)
rm -f "$d"/want/*.am "$d"/lib/lean/*.am; cp "$here/nat/etc/claims.am" "$d/etc/claims.am"
(cd "$here/seasons/common" && tar cf - .) | (cd "$d" && tar xf -)
[ "$arm" = B ] || (cd "$here/seasons/seed" && tar cf - .) | (cd "$d" && tar xf -)
export AMORPH_LEAN_DIR=${AMORPH_LEAN_DIR:-$org/lean}
if [ -n "${MAZE_NEURAL:-}" ]; then echo "$MAZE_NEURAL" > "$d/.amorph/dev/think"
else echo "node $lab/neural-api.mjs" > "$d/.amorph/dev/think"; c=${LIFE_CACHE:-$d.replies}; mkdir -p "$c"; ln -s "$(cd "$c" && pwd)" "$d/.amorph/think"; fi
printf '{"energy": %s, "calls": %s, "hungry": 20, "opus": 0, "spend": %s}\n' "${LIFE_ENERGY:-200000}" "${LIFE_CALLS:-15}" "${LIFE_SPEND:-1000000}" > "$d/.amorph/limits.json"
if [ -n "${SEASON_PRICE:-}" ]; then awk -v k="$SEASON_PRICE" '{ $(NF-1) = $(NF-1) * k; sub(/\)\)$/, "", $NF); $NF = $NF * k "))"; print }' "$d/proc/price/sonnet.am" > "$d/p.tmp" && mv "$d/p.tmp" "$d/proc/price/sonnet.am"; fi   # SEASON_PRICE: thought (Sonnet) costs k times its price in energy
printf 'round\tseq\tpath\tmodel\tin\tout\tcost\tcached\toutcome\tenergy\tpaid\n' > "$d/seasons.tsv"
for r in $(seq 1 ${SEASON_ROUNDS:-4}); do
  cp "$here/seasons/r$r/want/"*.am "$d/want/"
  { echo "(u proc/price/want true '("; for k in $(seq 1 $r); do cat "$here/seasons/r$k/price"; done; echo "))"; } > "$d/proc/price/want.am"
  n=$(cat "$d/.amorph/arrivals.tsv" 2>/dev/null | wc -l)
  (cd "$d" && ./amorph live) 2>> "$d/live.err" || echo "seasons: round $r ended with an error" >&2
  tail -n +$((n + 1)) "$d/.amorph/arrivals.tsv" | awk -F'\t' -v r=$r 'BEGIN{OFS="\t"} {print r,$1,$2,$3,$4,$5,$6,$7,substr($8,1,60),$9,$12}' >> "$d/seasons.tsv"
  echo "seasons $arm round $r: $(tail -1 "$d/live.err")"
done
awk -F'\t' 'NR>1 {t[$1]++; if ($8=="real"||$8=="cached") {th[$1]++; c[$1]+=$7}; if ($8=="bound") b[$1]++; p[$1]=$11}
  END {for (r=1;r<=8;r++) if (t[r]) printf "round %d: %d arrivals, %d thoughts, %d binds, paid to %d, $%.4f\n", r, t[r], th[r], b[r], p[r], c[r]/1e6}' "$d/seasons.tsv"
