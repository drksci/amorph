#!/bin/sh
# dev/sh for the bench: the sandbox, outside the world. The kernel hands over the script on stdin and the directory of a throwaway copy of
# the work tree in $AMORPH_TREE. Here the sandbox is only a time cap and no stdin; a container with no network would replace this line (doc/tools.md).
s="$AMORPH_TREE.sh"; cat > "$s"
cd "$AMORPH_TREE" && PYTHONDONTWRITEBYTECODE=1 timeout "${BENCH_SH_TIMEOUT:-60}" bash "$s" < /dev/null; c=$?
rm -f "$s"; exit $c
