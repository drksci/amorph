#!/bin/sh
# C0 ($0, no model): the reference solution is the only thing that answers. For all 12 tasks: the hidden check and the visible check fail on the base and pass
# after ref.sh; arm A (stand-in model) pays every want and passes every hidden check; arm L (stand-in) passes every hidden check; arm V prints its command.
# Arm S (A plus dream): F1 and F2 are paid by thoughts, the stand-in writes bind/conv dreaming beside F2, and F3-F8 are paid by it with no waking thought.
set -u
here=$(cd "$(dirname "$0")" && pwd); tasks=$here/tasks; t=$(mktemp -d); bad=0; ids='S1 S2 S3 S4 F1 F2 F3 F4 F5 F6 F7 F8'
say() { printf '%s\n' "$*"; }; no() { say "FAIL  $*"; bad=1; }
for id in $ids; do
  case $id in F*) g=F;; *) g=$id;; esac
  [ -d "$t/$g" ] || { mkdir -p "$t/$g"; git -C "$t/$g" init -q; git -C "$t/$g" config user.name c0; git -C "$t/$g" config user.email c0@localhost; git -C "$t/$g" commit -q --allow-empty -m init; }
  w=$t/$g; (cd "$tasks/$id/repo" && tar cf - .) | (cd "$w" && tar xf -); git -C "$w" add -A; git -C "$w" commit -q --allow-empty -m "base $id"; git -C "$w" tag -f base > /dev/null
  sh "$here/score.sh" "$w" "$id" > /dev/null 2>&1 && no "$id hidden passes on the base"
  (cd "$w" && sh -c "$(cat "$tasks/$id/check")" > /dev/null 2>&1) && no "$id visible check passes on the base"
  (cd "$w" && PYTHONDONTWRITEBYTECODE=1 bash "$tasks/$id/ref.sh") || no "$id ref.sh failed"
  sh "$here/score.sh" "$w" "$id" > /dev/null 2>&1 || no "$id hidden fails on ref"
  (cd "$w" && sh -c "$(cat "$tasks/$id/check")" > /dev/null 2>&1) || no "$id visible check fails on ref"
  git -C "$w" add -A; git -C "$w" commit -q --allow-empty -m "ref $id"; say "ok    $id: base fails, ref passes"
done
for arm in A L; do
  BENCH_OUT=$t/runs BENCH_STANDIN=1 sh "$here/run.sh" $arm 1 > "$t/$arm.log" 2>&1
  awk -F'\t' -v arm=$arm '$3 != "id" { if ($4 != "PASS" || (arm == "A" && $5 != "yes")) bad = 1 } END { exit bad }' "$t/runs/$arm-1/results.tsv" && say "ok    arm $arm: 12 hidden pass${arm:+, }$([ $arm = A ] && echo 'every want paid')" || { no "arm $arm"; cat "$t/runs/$arm-1/results.tsv" "$t/$arm.log"; }
done
BENCH_OUT=$t/runs BENCH_STANDIN=1 sh "$here/run.sh" S 1 F1 F2 F3 F4 F5 F6 F7 F8 > "$t/S.log" 2>&1
awk -F'\t' '$3 != "id" { n++; if ($4 != "PASS" || $5 != "yes" || ($3 == "F1" || $3 == "F2" ? $6 != 1 : $6 != 0 || $11 != 1)) bad = 1 } END { exit bad || n != 8 }' "$t/runs/S-1/results.tsv" \
  && say "ok    arm S: F1, F2 by thought, a dream wrote bind/conv, F3-F8 paid by it with no thought, 8 hidden pass" || { no "arm S"; cat "$t/runs/S-1/results.tsv" "$t/S.log"; }
BENCH_OUT=$t/runs sh "$here/run.sh" V 1 S2 | sed -n 1p | cut -c1-200
[ -n "${C0_KEEP:-}" ] && echo "kept: $t" || rm -rf "$t"; [ $bad = 0 ] && say "C0 passed" || say "C0 FAILED"; exit $bad
