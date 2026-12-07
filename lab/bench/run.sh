#!/bin/sh
# bench (doc/tools.md): the same tasks under three arms. A: amorph, the want posted as a (sh check text) contract, filled through `./amorph live`.
# L: a plain loop with one shell tool (loop.mjs). V: `claude -p` in a copy of the repo. Tasks are in tasks/<id>/ (repo/ is laid over the tree and
# committed as the base; check; hidden/; ref.sh, the reference solution, which is never in the tree). F1..F8 share one tree and one body, in order.
# usage: sh lab/bench/run.sh <A|S|H|L|V> <seed> [task ids]     default: S1 S2 S3 S4 F1 .. F8. Results: runs/<arm>-<seed>/results.tsv
# S is A plus sleep (arm-s/: a tick that launches (think "dream" model dream) in parallel, once for each want paid since the last dream, and the dream unit; the kernel lets that one path run once per pay).
# No model is called unless BENCH_GO=1. BENCH_STANDIN=1 answers every model call with the reference solution (C0, $0). V without BENCH_GO=1 only prints its command.
set -eu
here=$(cd "$(dirname "$0")" && pwd); lab=$(cd "$here/.." && pwd); tasks=$here/tasks
arm=${1:?usage: sh lab/bench/run.sh <A|S|H|L|V> <seed> [ids]}; seed=${2:?seed}; shift 2
ids=${*:-S1 S2 S3 S4 F1 F2 F3 F4 F5 F6 F7 F8}
[ -n "${BENCH_STANDIN:-}" ] || [ "${BENCH_GO:-}" = 1 ] || [ "$arm" = V ] || { echo "bench: refused without BENCH_GO=1 or BENCH_STANDIN=1" >&2; exit 1; }
out=${BENCH_OUT:-$here/runs}/$arm-$seed; [ ! -e "$out" ] || { echo "bench: $out exists" >&2; exit 1; }
mkdir -p "$out"; out=$(cd "$out" && pwd); export PATH="$PATH"
export AMORPH_EFFORT=${AMORPH_EFFORT:-medium}   # fairness: the same effort in every arm (A and L through lab/neural-api.mjs, V through --effort)
model=${BENCH_MODEL:-claude-sonnet-5-5}
export AMORPH_MODEL=$model   # fairness: arm L calls lab/neural-api.mjs, whose default is Haiku; every arm runs this model
mktree() { mkdir -p "$1"; git -C "$1" init -q; git -C "$1" config user.name bench; git -C "$1" config user.email bench@localhost; git -C "$1" commit -q --allow-empty -m init; }
base() { (cd "$tasks/$2/repo" && tar cf - .) | (cd "$1" && tar xf -); git -C "$1" add -A; git -C "$1" commit -q --allow-empty -m "base $2"; git -C "$1" tag -f base > /dev/null; git -C "$1" tag -f "base-$2" > /dev/null; }
printf 'arm\tseed\tid\thidden\tpaid\tthoughts\tcost\tsh_cost\twall\tsleep\tbound\n' > "$out/results.tsv"
fam=''; n=0; priced=''
for id in $ids; do
  case $id in F*) g=F;; B*) g=B;; D*) g=D;; N*) g=N;; *) g=$id;; esac   # a family (F converters, B blocksworld) shares one body and one tree
  w=$out/$g; [ -d "$w" ] || { n=0; priced=''; mkdir -p "$w"; }
  case $arm in A|S|H|R)
    if [ ! -d "$w/.amorph" ]; then
      mkdir -p "$w/.amorph/dev" && (cd "$lab/../body" && tar cf - --exclude .amorph .) | (cd "$w" && tar xf -)
      rm -f "$w"/want/*.am "$w"/lib/lean/*.am; echo "(u etc/claims true '())" > "$w/etc/claims.am"
      mktree "$w/.amorph/tree"; echo "sh $here/sh.sh" > "$w/.amorph/dev/sh"
      (cd "$lab/life/seasons/common" && tar cf - .) | (cd "$w" && tar xf -)   # sense/hunger: open wants in view
      [ "$arm" != S ] || (cd "$here/arm-s" && tar cf - .) | (cd "$w" && tar xf -)   # S: its tick and dream over the seed's
      [ "$arm" != R ] || (cd "$here/arm-r" && tar cf - .) | (cd "$w" && tar xf -)   # R: an innate reflex, bind/again (try what worked before; keep it only if the check passes), before thought
      [ "$arm" != H ] || (cd "$here/arm-h" && tar cf - .) | (cd "$w" && tar xf -)   # H: the innate want/habit and a tick that tries it, once filled, before thought
      if [ -n "${BENCH_STANDIN:-}" ]; then echo "node $here/standin.mjs" > "$w/.amorph/dev/think"
      else echo "node $lab/neural-api.mjs" > "$w/.amorph/dev/think"; mkdir -p "$w.replies"; ln -s "$w.replies" "$w/.amorph/think"; fi
    fi
    tree=$w/.amorph/tree;;
  *) [ -d "$w/tree" ] || mktree "$w/tree"; tree=$w/tree;;
  esac
  base "$tree" "$id"; n=$((n + 1)); t0=$(date +%s)
  # fairness: L and V are given exactly what A's want holds, the task text and the check command
  tt=$out/$id.task; { cat "$tasks/$id/task.txt"; printf '\nThe check: %s\n' "$(cat "$tasks/$id/check")"; } > "$tt"
  case $arm in
  A|S|H|R)
    priced="$priced ($id 30000)"; [ "$arm" != H ] || case "$priced" in *habit*) ;; *) priced="(habit 120000)$priced";; esac; node "$here/want.mjs" "$id" "$tasks/$id/check" "$tasks/$id/task.txt" > "$w/want/$id.am"
    printf "(u proc/price/want true '(%s))\n" "$priced" > "$w/proc/price/want.am"
    hg=25; [ "$arm" != H ] || hg=5   # H: a habit that cannot be filled stops after 5 thoughts with nothing paid
    printf '{"energy": %s, "calls": 25, "hungry": %s, "opus": 0, "spend": %s}\n' "${BENCH_ENERGY:-1000000}" "$hg" $((300000 * n)) > "$w/.amorph/limits.json"
    a0=$(wc -l < "$w/.amorph/arrivals.tsv" 2> /dev/null || echo 0); l0=$(wc -l < "$w/.amorph/ledger.tsv" 2> /dev/null || echo 0)
    cp "$w/want/$id.am" "$out/$id.want.am"   # trace: the want as first written, the old side of its fill
    (cd "$w" && AMORPH_TRACE_FILE=$out/$id.io.jsonl BENCH_WANT=want/$id BENCH_REF=$tasks/$id/ref.sh timeout 600 ./amorph live) 2>> "$w/live.err" || echo "bench: $id ended with an error" >&2
    th=$(tail -n +$((a0 + 1)) "$w/.amorph/arrivals.tsv" | awk -F'\t' '($7 == "real" || $7 == "cached") && $2 != "dream" {t++} END {print t + 0}')   # waking thoughts; sleeps and binders are counted apart
    sl=$(tail -n +$((a0 + 1)) "$w/.amorph/arrivals.tsv" | awk -F'\t' '$2 == "dream" {t++} END {print t + 0}'); bd=$(tail -n +$((a0 + 1)) "$w/.amorph/arrivals.tsv" | awk -F'\t' '$7 == "bound" {t++} END {print t + 0}')
    co=$(tail -n +$((a0 + 1)) "$w/.amorph/arrivals.tsv" | awk -F'\t' '{c += $6} END {print c + 0}')
    sc=$(tail -n +$((l0 + 1)) "$w/.amorph/ledger.tsv" | awk -F'\t' '$1 == "sh" {c -= $2} END {print c + 0}')
    tail -n +$((a0 + 1)) "$w/.amorph/arrivals.tsv" > "$out/$id.arrivals.tsv" 2> /dev/null; tail -n +$((l0 + 1)) "$w/.amorph/ledger.tsv" > "$out/$id.ledger.tsv" 2> /dev/null   # trace: this task's rows
    rm -rf "$out/$id.varlog"; [ ! -d "$w/var/log" ] || cp -R "$w/var/log" "$out/$id.varlog"; echo "$g" > "$out/$id.body"
    paid=no; sed 's/.*(paid (\([^)]*\))).*/\1/' "$w/proc/ledger.am" | tr ' ' '\n' | grep -qx "$id" && paid=yes;;
  L)
    sl=0; bd=0; r=$(AMORPH_TRACE_FILE=$out/$id.io.jsonl BENCH_REF=$tasks/$id/ref.sh BENCH_MODEL_CMD=${BENCH_STANDIN:+"node $here/standin-loop.mjs"} node "$here/loop.mjs" "$tree" "$tt" | tail -1)
    th=$(echo "$r" | cut -f1); co=$(echo "$r" | cut -f4); sc=0; paid=-;;
  V)
    sl=0; bd=0; cmd="cd $w/tree && claude -p \"\$(cat $tt)\" --model $model --effort $AMORPH_EFFORT --output-format stream-json --verbose --tools Bash,Read,Edit,Write,Grep,Glob --allowedTools Bash,Read,Edit,Write,Grep,Glob --max-budget-usd 0.30 --append-system-prompt 'You may keep notes for later tasks in NOTES.md.'"
    if [ "${BENCH_GO:-}" = 1 ]; then (eval "$cmd") > "$out/$id.jsonl" 2>> "$out/$id.err" || :
      r=$(node -e 'const j=require("fs").readFileSync(process.argv[1],"utf8").split("\n").filter(Boolean).map(l=>JSON.parse(l)).filter(e=>e.type==="result").pop();console.log([j.num_turns,Math.round(j.total_cost_usd*1e6)].join("\t"))' "$out/$id.jsonl" 2> /dev/null || printf '?\t?'); th=$(echo "$r" | cut -f1); co=$(echo "$r" | cut -f2)
    else echo "dry: $cmd"; th=-; co=-; fi
    sc=0; paid=-;;
  W)   # fairness control: Claude Code with the same reuse reflex as arm R. Before each task, the two latest methods that worked (solve.sh kept from
       # earlier tasks of the family) are replayed against this task's check in a throwaway copy, newest first; one that passes is applied, at no
       # model cost. Otherwise claude -p runs as in V, asked to leave its method as solve.sh (in amorph a fill is a script by construction).
    sl=0; bd=0; th=0; co=0; chk=$(cat "$tasks/$id/check"); md=$out/methods; mkdir -p "$md"; hit=
    for m in $(ls "$md" | sort -r | head -2); do t=$(mktemp -d); cp -a "$tree/." "$t"
      if (cd "$t" && timeout 120 sh "$md/$m" > /dev/null 2>&1 && timeout 120 sh -c "$chk" > /dev/null 2>&1); then (cd "$tree" && timeout 120 sh "$md/$m" > /dev/null 2>&1); hit=$m; bd=1; rm -rf "$t"; break; fi; rm -rf "$t"; done
    if [ -z "$hit" ]; then
      cmd="cd $w/tree && claude -p \"\$(cat $tt)\" --model $model --effort $AMORPH_EFFORT --output-format stream-json --verbose --tools Bash,Read,Edit,Write,Grep,Glob --allowedTools Bash,Read,Edit,Write,Grep,Glob --max-budget-usd 0.30 --append-system-prompt 'You may keep notes for later tasks in NOTES.md. Leave the script that produces your answer as solve.sh in the repository root, so that it can be run again on a later task.'"
      if [ "${BENCH_GO:-}" = 1 ]; then (eval "$cmd") > "$out/$id.jsonl" 2>> "$out/$id.err" || :
        r=$(node -e 'const j=require("fs").readFileSync(process.argv[1],"utf8").split("\n").filter(Boolean).map(l=>JSON.parse(l)).filter(e=>e.type==="result").pop();console.log([j.num_turns,Math.round(j.total_cost_usd*1e6)].join("\t"))' "$out/$id.jsonl" 2> /dev/null || printf '?\t?'); th=$(echo "$r" | cut -f1); co=$(echo "$r" | cut -f2)
      fi
      [ -f "$tree/solve.sh" ] && (cd "$tree" && t=$(mktemp -d) && cp -a . "$t" && cd "$t" && timeout 120 sh solve.sh > /dev/null 2>&1 && timeout 120 sh -c "$chk" > /dev/null 2>&1) && cp "$tree/solve.sh" "$md/$(printf %03d $(ls "$md" | wc -l))-$id.sh"
    fi
    sc=0; paid=-;;
  esac
  git -C "$tree" add -A -N 2> /dev/null; git -C "$tree" diff base > "$out/$id.patch" 2> /dev/null || :   # trace: the task's whole change, for trace.mjs
  if [ "$arm" = V -o "$arm" = W ] && [ "${BENCH_GO:-}" != 1 ]; then h=-; else h=$(sh "$here/score.sh" "$tree" "$id" 2> /dev/null || :); fi
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$arm" "$seed" "$id" "${h:-FAIL}" "$paid" "$th" "$co" "$sc" $(($(date +%s) - t0)) "$sl" "$bd" | tee -a "$out/results.tsv"
done
