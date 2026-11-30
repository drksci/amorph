#!/bin/sh
# baseline: the plain arm to set the tree against. A conventional retry loop for the same Lean tasks: no tree to grow, no library, no greptides, no energy. Each task on its own: the prompt leanprompt builds for it with the library off and nothing on dev/stderr, plus on a retry the last error message and nothing else, sent through the same wiring as the tree (.amorph/dev/neural, or MAZE_NEURAL); the reply checked exactly as leanact checks its own claim (leancmd and leanjudge, put to dev/lean so the REPL and its cache are reused); up to <tries> tries. A solved task writes no word and learns nothing.
# Real replies are kept by the kernel under the address of the prompt, in this repo's .amorph/neural, shared with maze.sh: a replay costs nothing. A stand-in's replies are not kept.
# usage: sh baseline.sh <empty scratch dir> <tries> <name...>, names as maze.sh's Lean names (route.lean opens maze/route.lean.claim). Writes baseline.tsv in it: task, solved, tries, seconds, reply chars (all replies together).
# MAZE_COLD, if set, starts the copy with no cached replies and no failed searches (a stand-in then always answers; for tests).
# MAZE_NEURAL, if set, is a command that stands in for the model.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
out=${1:?usage: sh baseline.sh <scratch dir> <tries> <name...>}; tries=${2:?usage: sh baseline.sh <scratch dir> <tries> <name...>}
shift 2; [ $# -gt 0 ] || { echo "usage: sh baseline.sh <scratch dir> <tries> <name...>" >&2; exit 1; }
mkdir -p "$out/.amorph/dev" && (cd "$here" && tar cf - --exclude .git --exclude .amorph --exclude .claude --exclude lean/.lake .) | (cd "$out" && tar xf -)
[ -n "${MAZE_NEURAL:-}" ] && echo "$MAZE_NEURAL" > "$out/.amorph/dev/neural" || cp "$here/.amorph/dev/neural" "$out/.amorph/dev/neural"
mkdir -p "$here/.amorph/neural" "$here/.amorph/failed" "$here/.amorph/memo"
for k in neural failed; do
  if [ -n "${MAZE_COLD:-}" ]; then mkdir -p "$out/.amorph/$k"; elif [ -n "${MAZE_NEURAL:-}" ]; then cp -R "$here/.amorph/$k" "$out/.amorph/$k"; else ln -s "$here/.amorph/$k" "$out/.amorph/$k"; fi
done
cp -R "$here/.amorph/memo" "$out/.amorph/memo"
cd "$out"
export AMORPH_LEAN_DIR=${AMORPH_LEAN_DIR:-$here/lean}
echo off > dev/library
mkdir -p task bl
printf 'task\tsolved\ttries\tseconds\treply_chars\n' > baseline.tsv
for name in "$@"; do
  rm -f task/*.lean.claim; : > dev/stderr
  cp "maze/$name.claim" "task/$name.claim"
  ./amorph step '(put "bl/prompt" leanprompt)' >/dev/null 2>>run.err
  cp bl/prompt bl/send
  solved=no; n=0; chars=0; t0=$(date +%s)
  while [ "$n" -lt "$tries" ]; do
    n=$((n + 1))
    ./amorph step '(put "dev/neural" (text "bl/send"))' >/dev/null 2>>run.err || break
    chars=$((chars + $(wc -c < dev/neural)))
    ./amorph step '(put "dev/lean" (leancmd "" (head leantasks) (text "dev/neural") (list)))' >/dev/null 2>>run.err || true
    why=$(./amorph run '(leanjudge (decode "json" (text "dev/lean")) 3 (list "the claim is false"))' 2>>run.err || echo "dev/lean did not answer")
    [ -z "$why" ] && { solved=yes; break; }
    { cat bl/prompt; printf '\n-- the last reply did not land: %s\n' "$why"; } > bl/send
  done
  printf '%s\t%s\t%s\t%s\t%s\n' "$name" "$solved" "$n" "$(( $(date +%s) - t0 ))" "$chars" >> baseline.tsv
done
cat baseline.tsv
