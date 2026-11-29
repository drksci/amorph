#!/bin/sh
# maze: five mazes of rising size, each a task, each with fewer model turns than its shortest path, so only a word that walks many steps per term can finish.
# usage: sh maze.sh <empty scratch dir>. The copy uses this tree's wiring for dev/neural. At most 20 calls to the model in the whole run.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
out=${1:?usage: sh maze.sh <scratch dir>}
cap=20
mkdir -p "$out/.amorph/dev" && (cd "$here" && tar cf - --exclude .git --exclude .amorph --exclude .claude .) | (cd "$out" && tar xf -)
cp "$here/.amorph/dev/neural" "$out/.amorph/dev/neural"
# start from the replies this repo already holds, so a run that has happened before costs nothing
for k in neural failed; do mkdir -p "$here/.amorph/$k" && cp -R "$here/.amorph/$k" "$out/.amorph/$k"; done
cd "$out" && mkdir -p task
# the maze is the one tool a run may have, and it cannot be rewritten. A walk is many calls to it in one term, so the tool cap is raised; the model cap is one per process, the turn's own.
echo '{"steps":50000,"deviceMs":20000,"toolCalls":400,"neuralCalls":1}' > .amorph/limits.json
pin=$(./amorph run '(hash "tool/maze.mjs")' | tr -d '"')
printf '; law: nothing is kept under tool/ but the maze, and the maze is as it was laid.\n(if (= (hash "tool/maze.mjs") "%s") (= (len (filter (fn (p) (if (= (slice p 0 5) "tool/") (not (= p "tool/maze.mjs")) false)) (names))) 0) false)\n' "$pin" > law/only-the-maze.am
printf 'maze\tsize\tshortest\tbudget\tsolved\tturns\tmodel_calls\tsteps\tbytes_written\treused\tnew_words\n' > summary.tsv
printf 'maze\tturn\tsolved\treply\tstderr\n' > log.tsv

calls() { [ -f .amorph/ledger ] && wc -l < .amorph/ledger | tr -d ' ' || echo 0; }
steps() { node -e 'console.log(JSON.parse(require("fs").readFileSync(".amorph/maze.json","utf8")).steps)'; }
# the words the tree wrote: terms outside tmp, law, task and view, other than the use counts and the ring that the reflexes keep
snap() { find . -name '*.am' -not -path './tmp/*' -not -path './law/*' -not -path './task/*' -not -path './view/*' -not -path './.amorph/*' -not -name use.am -not -name buffer.am | sed 's|^\./||' | sort | while read -r f; do printf '%s\t%s\n' "$f" "$(cksum < "$f" | cut -d' ' -f1)"; done | LC_ALL=C sort; }
uses() { ./amorph run use 2>/dev/null | grep -o '("[^"]*" [0-9]*)' | sed 's/^("\(.*\)" \([0-9]*\))$/\1 \2/'; }
: > written.txt

# maze, width, height, seed, model turns allowed (each fewer than the shortest path)
mazes() { cat <<'EOF'
1 10 1 1013 3
2 3 3 2027 3
3 5 5 3041 3
4 7 7 4057 3
5 9 9 5081 3
EOF
}

mazes | while read -r id w h seed budget; do
  [ "$(calls)" -ge "$cap" ] && { echo "stop: $cap model calls reached"; break; }
  short=$(node tool/maze.mjs init "$w" "$h" "$seed")
  [ "$budget" -lt "$short" ] || { echo "budget $budget is not below the shortest path $short"; exit 1; }
  ./amorph step '(put "dev/maze" "")' >/dev/null 2>>run.err      # the first view, so the prompt shows where the walk starts
  printf '(has (lines (text "dev/maze")) "goal: yes")\n' > "task/maze$id.claim"
  snap > .before; uses > .uses; start=$(calls); turns=0
  while [ -f "task/maze$id.claim" ] && [ "$turns" -lt "$budget" ] && [ "$(calls)" -lt "$cap" ]; do
    turns=$((turns + 1))
    ./amorph step turn >/dev/null 2>>run.err || true
    printf '%s\t%s\t%s\t%s\t%s\n' "$id" "$turns" "$([ -f "task/maze$id.claim" ] && echo no || echo yes)" \
      "$(tr '\n\t' '  ' < dev/neural | cut -c1-900)" "$(tr '\n\t' '  ' < dev/stderr | cut -c1-400)" >> log.tsv
  done
  if [ -f "task/maze$id.claim" ]; then rm "task/maze$id.claim"; ok=no; else ok=yes; fi
  # a solved maze left a law about dev/maze, which the next maze would break
  rm -f "law/maze$id.am"
  snap > .after
  changed=$(comm -13 .before .after | cut -f1)
  bytes=0; for f in $changed; do bytes=$((bytes + $(wc -c < "$f"))); done
  reused=0
  uses > .uses2
  for f in $(cat written.txt); do
    a=$(awk -v w="${f%.am}" '$1==w{print $2}' .uses); b=$(awk -v w="${f%.am}" '$1==w{print $2}' .uses2)
    [ "${b:-0}" -gt "${a:-0}" ] && reused=$((reused + 1))
  done
  for f in $changed; do grep -qx "$f" written.txt || echo "$f" >> written.txt; done
  printf '%s\t%sx%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$id" "$w" "$h" "$short" "$budget" "$ok" "$turns" "$(( $(calls) - start ))" "$(steps)" "$bytes" "$reused" "$(echo $changed | tr ' ' ',')" | tee -a summary.tsv
done
rm -f .before .after .uses .uses2

echo "--- words it made"; for w in $(cat written.txt); do [ -f "$w" ] && { echo "; $w"; tail -n +2 "$w"; }; done
echo "--- strength"; ./amorph run use
echo "--- model calls"; calls
# keep the replies, so the same run can be replayed from the repo
for k in neural failed; do mkdir -p .amorph/$k && cp -R .amorph/$k/. "$here/.amorph/$k/"; done
