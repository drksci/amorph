#!/bin/sh
# maze: opens tasks one after another in one copy of the tree, task/<name>.claim from maze/<name>.claim, and lets each run until its claim is true. A name ending in .lean (walk.lean) opens maze/walk.lean.claim, a Lean task whose reply is a Lean body: no search for it, and a word it solves is lean/Amorph/Words/Walk.lean.
# Energy is the only clock: there is no count of turns. The allowance is the energy the tree starts with, for all of them; a solve gives back 100.
# Each task: search goes first; then the model, through this tree's dev/neural wiring. Never more than MAZE_CAP calls in all (20 unless set).
# What one task learned stays for the next, so summary.tsv says, for each, which words learned before it the new word reaches.
# usage: sh maze.sh <empty scratch dir> [allowance] [name...]. Names default to walk. Writes log.tsv (one row a turn) and summary.tsv in it,
# and keeps replies and failed searches in this repo as they happen.
# AMORPH_LEAN_LIBRARY=off is the no-library arm: dev/library says off, so a learned Lean word is still written and still closes its task, but is not put ahead of later commands nor shown in later prompts (leanwords.am). Anything else is today's behaviour.
# MAZE_TASK_CAP, if set, is the most real calls one task may use before the run moves on to the next.
# MAZE_COLD, if set, starts the copy with no cached replies and no failed searches (a stand-in then always answers; for tests).
# MAZE_NEURAL, if set, is a command that stands in for the model; what it says is not kept.
# MAZE_REPLY_CAP, if set, is written to dev/cap: a reply longer than that many characters bounces, and a reply that begins `def ` may land as a claimless word (leanact, leanprompt; doc/organism.md). Unset, no dev/cap exists and nothing changes.
# MAZE_WORDS, if set, is a directory laid out like the tree (lean/Amorph/Words/*, law/*.lean.claim, lean/checked), copied over the new copy before the first task: a library grown elsewhere, with the laws and stamp that go with it, to start from.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
out=${1:?usage: sh maze.sh <scratch dir> [allowance] [name...]}; allowance=${2:-600}; cap=${MAZE_CAP:-20}
shift; [ $# -gt 0 ] && shift; [ $# -gt 0 ] || set -- walk
mkdir -p "$out/.amorph/dev" && (cd "$here" && tar cf - --exclude .git --exclude .amorph --exclude .claude --exclude lean/.lake .) | (cd "$out" && tar xf -)
if [ -n "${MAZE_WORDS:-}" ]; then [ -d "$MAZE_WORDS" ] || { echo "maze.sh: MAZE_WORDS is not a directory: $MAZE_WORDS" >&2; exit 1; }; cp -R "$MAZE_WORDS"/. "$out"/; fi
[ -n "${MAZE_NEURAL:-}" ] && echo "$MAZE_NEURAL" > "$out/.amorph/dev/neural" || cp "$here/.amorph/dev/neural" "$out/.amorph/dev/neural"
# caches: a real run reads and writes this repo's reply and failed-search caches directly, so every reply is kept the moment it
# arrives, even if the run is cut off, and parallel runs share them. A stand-in (MAZE_NEURAL) gets copies, so nothing it says is kept.
# The evaluation memo is shared too, but by copy: it is seeded from this repo's memo at the start and merged back at the end, each
# entry moved into place whole, because a memo entry is written in place and a parallel run must never read half of one. An entry
# holds the trace it was made from and is checked against the tree before use, so any tree can use any entry.
mkdir -p "$here/.amorph/neural" "$here/.amorph/failed" "$here/.amorph/memo"
for k in neural failed; do
  if [ -n "${MAZE_COLD:-}" ]; then mkdir -p "$out/.amorph/$k"; elif [ -n "${MAZE_NEURAL:-}" ]; then cp -R "$here/.amorph/$k" "$out/.amorph/$k"; else ln -s "$here/.amorph/$k" "$out/.amorph/$k"; fi
done
cp -R "$here/.amorph/memo" "$out/.amorph/memo"
cd "$out"
case "${AMORPH_LEAN_LIBRARY:-on}" in off) echo off > dev/library;; *) echo on > dev/library;; esac
[ -z "${MAZE_REPLY_CAP:-}" ] || echo "$MAZE_REPLY_CAP" > dev/cap
export AMORPH_LEAN_DIR=${AMORPH_LEAN_DIR:-$here/lean}   # the built Lean project, shared by every copy
printf '; law: nothing is kept under tool/, so no reply can make a program that runs outside.\n(= (len (filter (fn (p) (= (slice p 0 5) "tool/")) (names))) 0)\n' > law/no-tools.am
e=$(sed -n 1p greptide/energy.am); printf '%s\n%s\n' "$e" "$allowance" > greptide/energy.am
energy() { ./amorph run greptide/energy; }
calls() { [ -f .amorph/ledger ] && wc -l < .amorph/ledger | tr -d ' ' || echo 0; }
mkdir -p task
printf 'task\tstep\tseconds\tenergy\tcalls\tsolved\treply\tstderr\tchars\n' > log.tsv
printf 'task\tsolved\thow\tcalls\tenergy_spent\tnodes\tstrength\treuses\n' > summary.tsv
before_words=""; before_lean=""
for name in "$@"; do
  cp "maze/$name.claim" "task/$name.claim"
  open() { [ -f "task/$name.claim" ]; }
  how=-; e0=$(energy); c0=$(calls)
  case $name in *.lean) found=skip;; *) found=$(./amorph search "task/$name.claim" 2>>run.err | tail -1 || true);; esac
  printf '%s\tsearch\t-\t%s\t%s\t%s\t%s\t\n' "$name" "$(energy)" "$(calls)" "$(open && echo no || echo yes)" "$found" >> log.tsv
  open || how=search
  while open && [ "$(energy)" -gt 0 ] && [ "$(calls)" -lt "$cap" ] && [ "$(( $(calls) - c0 ))" -lt "${MAZE_TASK_CAP:-1000000}" ]; do
    before=$(energy); t0=$(date +%s)
    ./amorph step turn >/dev/null 2>>run.err || true
    printf '%s\tturn\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$name" "$(( $(date +%s) - t0 ))" "$(energy)" "$(calls)" "$(open && echo no || echo yes)" \
      "$(tr '\n\t' '  ' < dev/neural | cut -c1-1500)" "$(tr '\n\t' '  ' < dev/stderr | tail -c 600)" "$(wc -c < dev/neural | tr -d ' ')" >> log.tsv
    [ "$(energy)" = "$before" ] && break   # a reply that spends nothing changes nothing: the same prompt would come again
  done
  ok=yes; open && ok=no; [ $ok = yes ] && [ "$how" = - ] && how=model
  open && rm -f "task/$name.claim"
  nodes=-; strength=-; reuses=-
  if [ -f "$name.am" ]; then
    reach="(filter (fn (p) (has learned p)) (innate (list \"$name.am\")))"
    nodes=$(./amorph run "(fold + 0 (map (fn (p) (nodes (text p))) $reach))")
    strength=$(./amorph run "(view/strength \"$name.am\")")
    reuses=$(./amorph run "(join (filter (fn (p) (has (split \"$before_words\" \" \") p)) $reach) \" \")")
    [ -n "$reuses" ] || reuses=none
  fi
  case $name in *.lean)
    w=${name%.lean}; f=lean/Amorph/Words/$(echo "$w" | awk '{print toupper(substr($0,1,1)) substr($0,2)}').lean
    if [ -f "$f" ]; then
      nodes=$(wc -l < "$f" | tr -d ' '); reuses=""
      for b in $before_lean; do grep -qw "$b" "$f" && reuses="$reuses $b"; done; [ -n "$reuses" ] || reuses=none
      before_lean="$before_lean $w"
    fi;;
  esac
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$name" "$ok" "$how" "$(( $(calls) - c0 ))" \
    "$(awk "BEGIN{print $e0 - $(energy) + $([ $ok = yes ] && echo 100 || echo 0)}")" "$nodes" "$strength" "$reuses" >> summary.tsv
  before_words=$(./amorph run '(join learned " ")')
done
cat summary.tsv
for name in "$@"; do
  case $name in *.lean) w=${name%.lean}; f=lean/Amorph/Words/$(echo "$w" | awk '{print toupper(substr($0,1,1)) substr($0,2)}').lean; [ -f "$f" ] && { echo "--- $name"; cat "$f"; };; esac
  [ -f "$name.am" ] && { echo "--- $name and the learned words it reaches"; for p in $(./amorph run "(join (filter (fn (p) (has learned p)) (innate (list \"$name.am\"))) \" \")"); do echo "; $p"; tail -n +2 "$p"; done; }
done
for f in .amorph/memo/*; do [ -f "$f" ] && [ ! -f "$here/$f" ] && cp "$f" "$here/$f.$$" && mv "$here/$f.$$" "$here/$f"; done; true
