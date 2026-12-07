#!/bin/sh
# score.sh <tree> <id>: the hidden check of a task, run on a copy of the tree with hidden/ laid over it. Prints PASS or FAIL, exits 0 on PASS.
here=$(cd "$(dirname "$0")" && pwd); t=$(mktemp -d)
cp -a "$1/." "$t" && cp -a "$here/tasks/$2/hidden/." "$t/"
if [ -f "$here/tasks/$2/score" ]; then run="sh $here/tasks/$2/score"; else run="python3 -m unittest discover -s tests -t . -q"; fi   # a task may bring its own hidden check
if (cd "$t" && PYTHONDONTWRITEBYTECODE=1 timeout 120 $run > "$t.out" 2>&1); then echo PASS; r=0; else echo FAIL; tail -5 "$t.out" >&2; r=1; fi
rm -rf "$t" "$t.out"; exit $r
