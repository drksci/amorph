#!/bin/sh
# dev/sh for the bench: the sandbox, outside the world. The kernel hands over the script on stdin and the directory of a throwaway copy of
# the work tree in $AMORPH_TREE. Here the sandbox is only a time cap and no stdin; a container with no network would replace this line (doc/tools.md).
s="$AMORPH_TREE.sh"; cat > "$s"
# A run that is cut (doc/pulse.md) gets TERM: it is passed on to the script and what the script started, through timeout.
cd "$AMORPH_TREE" || exit 1
PYTHONDONTWRITEBYTECODE=1 timeout "${BENCH_SH_TIMEOUT:-60}" bash "$s" < /dev/null & p=$!
trap 'kill -TERM $p 2> /dev/null' TERM
wait $p; c=$?
rm -f "$s"; exit $c
