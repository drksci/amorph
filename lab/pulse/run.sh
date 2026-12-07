#!/bin/sh
# pulse (doc/pulse.md): what concurrency buys a reflex, measured with no model. Five mornings of one job in one body, one want a morning, each posted
# when the one before is paid. A thought is a stand-in that takes PULSE_THINK seconds (default 3) and answers with the morning's reference method.
# The methods differ in how long they take and in what they fit:
#   d1  out = n      ref: sleep 4, n*n   (right for n = 1 only)        paid by a thought
#   d2  out = n      ref: sleep 1, n     (the general method)          the reflex has only the d1 method, which does not fit
#   d3  out = n + 1  ref: sleep 3, n+1   (the rule changed)            no method fits
#   d4  out = n      the newest method is slow and wrong, the one before it fast and right, the oldest slowest and wrong
#   d5  out = n      as d4
# usage: sh lab/pulse/run.sh <arm> <out dir>     arm: again (E17: the two latest methods, one after another) | par (the two latest, together, all awaited)
#   | race (every paid method at once, the first that passes wins, the rest are cut) | hedge (race, and tick launches the thought beside the reflex
#   when the last morning was not paid by reflex). PULSE_KERNEL=<file> runs another kernel.ts (the one before this change, for `again` and `par`).
set -eu
here=$(cd "$(dirname "$0")" && pwd); lab=$(cd "$here/.." && pwd)
arm=${1:?usage: sh lab/pulse/run.sh <again|par|race|hedge> <out dir>}; out=${2:?out dir}; [ ! -e "$out" ] || { echo "pulse: $out exists" >&2; exit 1; }
mkdir -p "$out"; out=$(cd "$out" && pwd); w=$out/body; tree=$w/.amorph/tree
mkdir -p "$w/.amorph/dev" && (cd "$lab/../body" && tar cf - --exclude .amorph .) | (cd "$w" && tar xf -)
[ -z "${PULSE_KERNEL:-}" ] || cp "$PULSE_KERNEL" "$w/kernel.ts"
rm -f "$w"/want/*.am "$w"/lib/lean/*.am; echo "(u etc/claims true '())" > "$w/etc/claims.am"
(cd "$lab/life/seasons/common" && tar cf - .) | (cd "$w" && tar xf -)
(cd "$lab/bench/arm-r" && tar cf - .) | (cd "$w" && tar xf -); rm -f "$w/bind/again-par.am"
case $arm in
  again) ;;
  par) sed 's|^(u bind/again-par |(u bind/again |' "$lab/bench/arm-r/bind/again-par.am" > "$w/bind/again.am";;
  race) cp "$here/arm/bind/again.am" "$w/bind/again.am";;
  hedge) cp "$here/arm/bind/again.am" "$w/bind/again.am"; cp "$here/arm/tick.am" "$w/tick.am";;
  *) echo "pulse: no such arm: $arm" >&2; exit 1;;
esac
g() { git -C "$tree" "$@"; }
mkdir -p "$tree"; g init -q; g config user.name pulse; g config user.email pulse@localhost; g commit -q --allow-empty -m init
echo "sh $lab/bench/sh.sh" > "$w/.amorph/dev/sh"
printf 'sleep %s; exec node %s/bench/standin.mjs\n' "${PULSE_THINK:-3}" "$lab" > "$out/think.sh"; echo "sh $out/think.sh" > "$w/.amorph/dev/think"
same='test "$(cat out.txt)" = "$(cat day.txt)"'; next='test "$(cat out.txt)" = "$(($(cat day.txt) + 1))"'
printf 'arm\tday\tpaid\tby\tseconds\tthoughts\tcut\tthink_cost\tcut_cost\tsh_runs\tsh_cut\n' > "$out/results.tsv"; priced=''
day() {  # day <id> <n> <check> <ref>
  id=$1; echo "$2" > "$tree/day.txt"; g add -A; g commit -q --allow-empty -m "base $id"
  printf '%s\n' "$3" > "$out/$id.check"; printf 'The daily job: write to out.txt what day.txt asks for.\n' > "$out/$id.task"; printf '%s\n' "$4" > "$out/$id.ref"
  node "$lab/bench/want.mjs" "$id" "$out/$id.check" "$out/$id.task" > "$w/want/$id.am"
  priced="$priced ($id 30000)"; printf "(u proc/price/want true '(%s))\n" "$priced" > "$w/proc/price/want.am"
  echo '{"energy": 1000000, "calls": 25, "hungry": 25, "opus": 0, "spend": 3000000}' > "$w/.amorph/limits.json"
  touch "$w/.amorph/arrivals.tsv" "$w/.amorph/ledger.tsv"; a0=$(wc -l < "$w/.amorph/arrivals.tsv"); l0=$(wc -l < "$w/.amorph/ledger.tsv"); t0=$(date +%s.%N)
  (cd "$w" && BENCH_WANT=want/$id BENCH_REF=$out/$id.ref timeout 300 ./amorph live) 2>> "$out/live.err" || echo "pulse: $id ended with an error" >&2
  t1=$(date +%s.%N); tail -n +$((a0 + 1)) "$w/.amorph/arrivals.tsv" > "$out/$id.arrivals.tsv"; tail -n +$((l0 + 1)) "$w/.amorph/ledger.tsv" > "$out/$id.ledger.tsv"
  paid=no; sed 's/.*(paid (\([^)]*\))).*/\1/' "$w/proc/ledger.am" | tr ' ' '\n' | grep -qx "$id" && paid=yes
  by=$(awk -F'\t' '$1 == "pay" {print ($4 ~ /^bind/) ? "reflex" : "thought"}' "$out/$id.ledger.tsv")
  awk -F'\t' -v arm="$arm" -v id="$id" -v paid="$paid" -v by="${by:--}" -v s="$(echo "$t1 $t0" | awk '{printf "%.1f", $1 - $2}')" '
    $1 == "think" {th++; tc -= $2} $1 == "cut" && NF > 3 {ct++; cc -= $2} $1 == "sh" {sh++} $1 == "cut" && NF == 3 {sc++}
    END {printf "%s\t%s\t%s\t%s\t%s\t%d\t%d\t%d\t%d\t%d\t%d\n", arm, id, paid, by, s, th, ct, tc, cc, sh, sc}' "$out/$id.ledger.tsv" | tee -a "$out/results.tsv"
}
day d1 1 "$same" 'sleep 4; n=$(cat day.txt); echo $((n * n)) > out.txt'
day d2 5 "$same" 'sleep 1; cat day.txt > out.txt'
day d3 5 "$next" 'sleep 3; echo $(($(cat day.txt) + 1)) > out.txt'
day d4 7 "$same" 'false'
day d5 9 "$same" 'false'
awk -F'\t' 'NR > 1 {s += $5; t += $6; c += $8 + $9} END {printf "total\t%.1f s\t%d thoughts\t%d micro-dollars of thought\n", s, t, c}' "$out/results.tsv"
