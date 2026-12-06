#!/bin/sh
# lengths: the size, in characters, of each frontier task's reference written from scratch and written over the study's grow words (lean/Amorph/FrontierRef.lean).
# A definition is its `def` line down to the next blank line, helpers in its `where` included; comment lines are not counted.
# usage: sh lab/frontier/lengths.sh
lab=$(cd "$(dirname "$0")/.." && pwd)
f="$lab/../organism/lean/Amorph/FrontierRef.lean"
size() { awk -v sec="$1" -v name="$2" '
  /^namespace W/ {w = 1} /^end W/ {w = 0} /^namespace Wrong/ {w = 2}
  $0 ~ "^def " name " " && ((sec == "scratch" && w == 0) || (sec == "words" && w == 1)) {on = 1}
  on && /^$/ {on = 0}
  on && !/^ *\/?--/ {n += length($0) + 1}
  END {print n}' "$f"; }
printf 'task\tscratch\tover_words\n'
for t in keyDoors tourAny countShortest breakWalls cutCells patrol farthestPair nested; do printf '%s\t%s\t%s\n' "$t" "$(size scratch $t)" "$(size words $t)"; done
