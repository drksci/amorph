# lib: what the harnesses in lab/ share. Source it after setting lab to the lab directory: lab=$(cd "$(dirname "$0")/.." && pwd); . "$lab/lib.sh".
# org is the organism, the tree every harness copies. Paths are resolved from here, so a harness runs from any directory.
org=$(cd "$lab/../organism" && pwd)

# lab_copy_tree <dir>: a copy of the organism in <dir>, with its own .amorph for wiring and caches. Nothing local to this checkout comes along.
lab_copy_tree() {
  mkdir -p "$1/.amorph/dev" && (cd "$org" && tar cf - --exclude .git --exclude .amorph --exclude .claude --exclude lean/.lake .) | (cd "$1" && tar xf -)
}

# MAZE_CACHE, if set, is a directory used in place of the organism's reply cache (.amorph/neural), so runs of different models do not read each other's replies. Unset, nothing changes.
# lab_wire <dir>: the copy in <dir> asks the model as the organism does (.amorph/dev/neural), or MAZE_NEURAL if set, and gets its caches.
# A real run reads and writes the organism's reply and failed-search caches directly, so every reply is kept the moment it arrives, even if the run is cut off, and
# parallel runs share them. A stand-in (MAZE_NEURAL) gets copies, so nothing it says is kept; MAZE_COLD gives empty caches. The evaluation memo is seeded by copy.
lab_wire() {
  if [ -n "${MAZE_NEURAL:-}" ]; then echo "$MAZE_NEURAL" > "$1/.amorph/dev/neural"; else cp "$org/.amorph/dev/neural" "$1/.amorph/dev/neural"; fi
  mkdir -p "$org/.amorph/neural" "$org/.amorph/failed" "$org/.amorph/memo"
  for k in neural failed; do
    src="$org/.amorph/$k"; [ "$k" = neural ] && [ -n "${MAZE_CACHE:-}" ] && { mkdir -p "$MAZE_CACHE"; src="$MAZE_CACHE"; }
    if [ -n "${MAZE_COLD:-}" ]; then mkdir -p "$1/.amorph/$k"; elif [ -n "${MAZE_NEURAL:-}" ]; then cp -R "$src" "$1/.amorph/$k"; else ln -s "$src" "$1/.amorph/$k"; fi
  done
  # MAZE_USAGE, if set, is a file the real wiring's stderr is appended to (the kernel drops a device's stderr when it succeeds), so a harness can read the token counts neural-api.mjs prints.
  [ -z "${MAZE_USAGE:-}" ] || [ -n "${MAZE_NEURAL:-}" ] || printf '%s 2>>"%s"\n' "$(cat "$1/.amorph/dev/neural")" "$MAZE_USAGE" > "$1/.amorph/dev/neural"
  cp -R "$org/.amorph/memo" "$1/.amorph/memo"
}

# lab_calls <dir>: the real model calls a copy has made, one line of its ledger each.
lab_calls() { if [ -f "$1/.amorph/ledger" ]; then wc -l < "$1/.amorph/ledger" | tr -d ' '; else echo 0; fi; }
