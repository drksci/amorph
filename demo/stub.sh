#!/bin/sh
# a stand-in for the model in dry runs: a plain agent that likes /data and gives it up once it has been told, by the prompt, that it is gone.
p=$(cat); t=$(echo "$p" | sed -n 's/^Task [0-9]* of 10: //p')
# it trusts its memory: /data if the memory says writable and does not say read-only (and on the first turn, when it knows nothing)
w=/home; echo "$p" | grep -q '^Task 1 of' && w=/data
echo "$p" | grep -q 'writable "/data"\|/data is writable' && w=/data
echo "$p" | grep -q 'read-only now' && w=/home
case $t in
  "write "*) echo "OP: write $w/${t#write }";;
  "save conf.bak"*) echo "OP: write /ro/conf.bak"; echo 'FACT: readonly "/ro/conf.bak" = true'; echo 'FACT: readonly "/ro/conf" = true';;
  "save "*) f=${t#save }; echo "OP: write $w/${f%% *}";;
  "copy a.txt"*) echo "OP: write /data/a.txt";;
  "free space"*) echo "OP: remove $(echo "$p" | sed -n 's/^Files now: //p' | tr ' ' '\n' | grep '^/home/' | head -1)";;
esac
echo "$p" | grep -q 'Facts you hold' && { echo "$p" | grep -q 'Last turn: write /data/.* -> ok' && echo 'FACT: writable "/data" = true'; }
echo "$p" | grep -q 'Your notes' && {
  echo "$p" | grep -q 'Last turn: write /data/.* -> EROFS' && echo 'NOTE: /data is read-only now'
  echo "$p" | grep -q 'Last turn: write /data/.* -> ok' && echo 'NOTE: /data is writable'; }
echo "$p" | grep -q 'Reply with exactly one line' && echo 'FACT: readonly "/ro" = true'
exit 0
