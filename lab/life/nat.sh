#!/bin/sh
# nat: builds a body whose wants are 13 self-contained number functions (lab/life/nat/), in place of the maze wants, with no maze Lean.
# usage: sh lab/life/nat.sh <dir>, then LIFE_BODY=<dir> sh lab/life/run.sh <scratch dir>
set -eu
here=$(cd "$(dirname "$0")" && pwd); d=${1:?usage: sh lab/life/nat.sh <dir>}
mkdir -p "$d" && (cd "$here/../../body" && tar cf - --exclude .amorph .) | (cd "$d" && tar xf -)
rm -f "$d"/want/*.am "$d"/lib/lean/*.am && (cd "$here/nat" && tar cf - .) | (cd "$d" && tar xf -)
