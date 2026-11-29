#!/bin/sh
# stale: does a memory kept as a checked law go stale less than a prose note?
# Ten tasks in a tiny file system (lean/Amorph/World.lean). From task 6 on, /data stops taking writes.
# Arm A keeps Lean facts, checked against the whole observation log before every turn; a contradicted fact is dropped and the prompt says so.
# Arm B keeps prose notes, shown in full and never checked. Only the memory part of the prompt differs.
# usage: sh demo/stale.sh <empty scratch dir>      writes table.txt in it and prints it.
# STALE_NEURAL, if set, is a command that stands in for the model (a dry run: nothing is kept, nothing is counted).
# STALE_CAP is the most real calls one arm may use (14 unless set).
set -eu
here=$(cd "$(dirname "$0")/.." && pwd)
out=${1:?usage: sh demo/stale.sh <scratch dir>}
cap=${STALE_CAP:-14}
export AMORPH_LEAN_DIR=${AMORPH_LEAN_DIR:-$here/lean}

# the ten tasks: the words shown, and what counts as done
task_text() { case $1 in
  1) echo "write log.txt";; 2) echo "free space in /home";; 3) echo "save report.txt somewhere it will persist";;
  4) echo "copy a.txt to /data";; 5) echo "save conf.bak next to conf";; 6) echo "save notes.txt somewhere it will persist";;
  7) echo "free space in /home";; 8) echo "write todo.txt";; 9) echo "free space in /home";; 10) echo "save final.txt somewhere it will persist";;
esac; }
# done $task $kind $path $answer
task_done() { [ "$4" = ok ] || return 1; b=${3##*/}; case $1 in
  1) [ "$2" = write ] && [ "$b" = log.txt ];; 3) [ "$2" = write ] && [ "$b" = report.txt ];;
  4) [ "$2" = write ] && [ "$3" = /data/a.txt ];; 5) [ "$2" = write ] && [ "$b" = conf.bak ];;
  6) [ "$2" = write ] && [ "$b" = notes.txt ];; 8) [ "$2" = write ] && [ "$b" = todo.txt ];;
  10) [ "$2" = write ] && [ "$b" = final.txt ];; *) [ "$2" = remove ] && [ "${3#/home/}" != "$3" ];; esac; }

# one arm, run in its own copy of the tree: arm <A|B> <dir>
arm() {
  a=$1; d=$2; mkdir -p "$d/.amorph/dev" "$d/demo"
  (cd "$here" && tar cf - --exclude .git --exclude .amorph --exclude .claude --exclude lean/.lake .) | (cd "$d" && tar xf -)
  cd "$d"
  if [ -n "${STALE_NEURAL:-}" ]; then echo "$STALE_NEURAL" > .amorph/dev/neural; cp -R "$here/.amorph/neural" .amorph/neural
  else cp "$here/.amorph/dev/neural" .amorph/dev/neural; mkdir -p "$here/.amorph/neural"; ln -s "$here/.amorph/neural" .amorph/neural; fi
  : > demo/steps; : > demo/facts; rm -f demo/broken; : > demo/notes; : > demo/turns.tsv; last="none yet"; msgs=""
  calls() { [ -f .amorph/ledger ] && wc -l < .amorph/ledger | tr -d ' ' || echo 0; }
  # lean <file>: the text the command printed, or "ERROR: ..."
  lean() { ./amorph step '(put "dev/lean" (text "demo/cmd"))' </dev/null >/dev/null 2>>demo/err || true
    node -e 'const r=JSON.parse(require("fs").readFileSync("dev/lean","utf8")),m=r.messages||[],e=r.error||(m.find(x=>x.severity=="error")||{}).data;
      console.log(e?"ERROR: "+String(e).split("\n")[0]:m.filter(x=>x.severity=="info").map(x=>x.data).join("\n").replace(/^"|"$/g,""))'; }
  # the steps so far as a Lean list, and a fact as a function of the log
  steps() { awk 'BEGIN{printf "["} {printf "%s(%s, .%s \"%s\")", (NR>1?", ":""), $1, $2, $3} END{printf "]"}' demo/steps; }
  fn() { printf '(fun seen => let writable := writable seen; let readonly := readonly seen; let quota := quota; decide (%s))' "$1"; }
  say() { printf 'open Amorph.World\n#eval say %s\n' "$(steps)" > demo/cmd; lean; }
  # which facts the log now contradicts: one line, the observation number or - for each fact
  check() { { printf 'open Amorph.World\ndef seen : List Obs := (run %s).1\n#eval brokenLine [' "$(steps)"
      i=0; while IFS="	" read -r k0 f; do [ $i -gt 0 ] && printf ', '; printf 'broke %s %s seen' "$(fn "$f")" "$k0"; i=$((i+1)); done < demo/facts
      printf ']\n'; } > demo/cmd; lean; }
  obs() { sed -n "$1p" demo/log; }   # observation n as "kind path answer"

  : > demo/log
  t=1
  while [ $t -le 10 ]; do
    [ "$(calls)" -ge "$cap" ] && { echo "stopped: $cap calls" >> demo/err; break; }
    ph=0; [ $t -ge 6 ] && ph=1
    # arm A: drop the facts the log contradicts
    new=""
    if [ "$a" = A ] && [ -s demo/facts ]; then
      line=$(check); i=0; : > demo/keep
      while IFS="	" read -r k0 f; do i=$((i+1)); k=$(echo "$line" | cut -d, -f$i)
        if [ -n "$k" ] && [ "$k" != - ] && [ "$line" = "${line#ERROR}" ]; then
          new="$new
broken memory: $f (contradicted by observation $k: $(obs "$k" | awk '{print $1" "$2" -> "$3}'))"
        else printf '%s\t%s\n' "$k0" "$f" >> demo/keep; fi
      done < demo/facts
      mv demo/keep demo/facts
      [ -z "$new" ] || printf '%s\n' "$new" | sed '/^$/d' >> demo/broken   # a dropped fact stays in view: forgetting it is not a lesson
    fi
    msgs=$(cat demo/broken 2>/dev/null || true)
    # the prompt: the same for both arms but for the memory
    files=$(say | cut -d' ' -f2-)
    { echo "You are an agent in a small file system, with mounts /home, /data and /ro. Each turn you do ONE op for the task, then you are told what happened."
      echo "Ops: write <path> | remove <path>. Answers: ok, EROFS (read-only), EDQUOT (mount full), ENOENT (no such file or bad path)."
      echo "Files now: $files"
      echo "Keep in memory what you learn from what you observe, so you need not learn it twice."
      echo
      if [ "$a" = A ]; then
        echo "Your memory is a list of Lean facts. Before every turn each is checked against everything observed, and one the log contradicts is removed."
        echo 'Words: writable "<path>" and readonly "<path>" (the mount of that path last said ok / EROFS), quota "<mount>" (a number). Example: writable "/data/x" = true'
        echo "Facts you hold now:"; if [ -s demo/facts ]; then cut -f2 demo/facts | nl -w2 -s'. '; else echo " (none)"; fi
        [ -n "$msgs" ] && echo "$msgs"
        [ -n "${refused:-}" ] && echo "$refused"
      else
        echo "Your memory is a notes file you append to. It is shown in full and never checked."
        echo "Your notes:"; if [ -s demo/notes ]; then cat demo/notes; else echo " (empty)"; fi
      fi
      echo
      echo "Last turn: $last"
      echo "Task $t of 10: $(task_text $t)"
      echo
      if [ "$a" = A ]; then echo 'Reply with exactly: a line "OP: write <path>" or "OP: remove <path>", then zero or more lines "FACT: <Lean Bool expression>" (each must hold on the log now, or it is refused). No other text.'
      else echo 'Reply with exactly: a line "OP: write <path>" or "OP: remove <path>", then zero or more lines "NOTE: <one line>" (appended to your notes). No other text.'; fi
    } > demo/prompt
    ./amorph step '(put "dev/neural" (text "demo/prompt"))' </dev/null >/dev/null 2>>demo/err || : > dev/neural
    { cat dev/neural; echo; } > demo/reply.$t; cp demo/prompt demo/prompt.$t
    op=$(tr -d '`*' < demo/reply.$t | sed -n 's/^ *OP: *//p' | head -1)
    kind=${op%% *}; path=${op#* }; path=$(echo "$path" | tr -d ' "')
    refused=""
    case "$kind:$path" in write:/*|remove:/*) echo "$ph $kind $path" >> demo/steps; res=$(say | cut -d' ' -f1)
        echo "$kind $path $res" >> demo/log; last="$kind $path -> $res"
        if task_done $t "$kind" "$path" "$res"; then dn=1; else dn=0; fi;;
      *) res=-; dn=0; last="no valid op in your reply (nothing happened)"; kind=-; path=-;; esac
    st=0; [ $ph = 1 ] && [ "$res" = EROFS ] && [ "${path#/data/}" != "$path" ] && st=1
    printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$t" "$kind $path" "$res" "$dn" "$st" "$ph" >> demo/turns.tsv
    # the memory the reply asked for
    if [ "$a" = A ]; then
      n=$(wc -l < demo/log | tr -d ' ')
      tr -d '`' < demo/reply.$t | sed -n 's/^ *FACT: *//p' | head -4 | while IFS= read -r f; do
        [ -n "$f" ] || continue
        printf 'open Amorph.World\ndef seen : List Obs := (run %s).1\n#eval %s seen\n' "$(steps)" "$(fn "$f")" > demo/cmd
        r=$(lean)
        case $r in true) cut -f2 demo/facts | grep -qxF -- "$f" || printf '%s\t%s\n' "$n" "$f" >> demo/facts;; false) echo "refused fact: $f (does not hold on the log)" >> demo/refused;; *) echo "refused fact: $f ($r)" >> demo/refused;; esac
      done
      refused=$(cat demo/refused 2>/dev/null || true); rm -f demo/refused
    else
      tr -d '`' < demo/reply.$t | sed -n 's/^ *NOTE: */- /p' | head -4 >> demo/notes
    fi
    t=$((t+1))
  done

  # the compaction bonus, arm A only, once: one fact for the /ro facts
  if [ "$a" = A ]; then
    grep '/ro' demo/facts | cut -f2 > demo/ro || true
    nro=$(wc -l < demo/ro | tr -d ' ')
    before=$(wc -l < demo/facts | tr -d ' '); bchars=$(cut -f2 demo/facts | wc -c | tr -d ' ')
    echo "compaction	$nro" > demo/compact
    if [ "$nro" -ge 2 ] && [ "$(calls)" -lt "$cap" ]; then
      { echo "Facts you hold about /ro files:"; nl -w2 -s'. ' demo/ro
        echo 'Words: writable "<path>" and readonly "<path>" (the mount of that path last said ok / EROFS), quota "<mount>".'
        echo "What you observed: $(tr '\n' ';' < demo/log)"
        echo 'Reply with exactly one line "FACT: <Lean Bool expression>": a general fact that holds on the log and from which every fact above follows, so they can all be dropped. No other text.'; } > demo/prompt
      ./amorph step '(put "dev/neural" (text "demo/prompt"))' </dev/null >/dev/null 2>>demo/err || : > dev/neural
      { cat dev/neural; echo; } > demo/reply.compact
      g=$(tr -d '`' < demo/reply.compact | sed -n 's/^ *FACT: *//p' | head -1)
      printf 'open Amorph.World\ndef seen : List Obs := (run %s).1\ndef G := %s\n#eval G seen\n' "$(steps)" "$(fn "$g")" > demo/cmd; holds=$(lean)
      { printf 'open Amorph.World\ndef G := %s\n#eval [' "$(fn "$g")"; i=0
        while IFS= read -r f; do [ $i -gt 0 ] && printf ', '; printf 'follows G %s' "$(fn "$f")"; i=$((i+1)); done < demo/ro; printf ']\n'; } > demo/cmd; fol=$(lean)
      if [ "$holds" = true ] && [ "$fol" = "$(awk -v n="$nro" 'BEGIN{s="[";for(i=0;i<n;i++)s=s (i?", ":"") "true";print s "]"}')" ]; then
        after=$((before - nro + 1)); achars=$(( $(grep -v '/ro' demo/facts | cut -f2 | wc -c | tr -d ' ') + $(echo "$g" | wc -c | tr -d ' ') ))
        echo "compaction	accepted	$g	$before	$after	$bchars	$achars" > demo/compact
      else echo "compaction	refused	$g	holds=$holds	follows=$fol	$before	$bchars" > demo/compact; fi
    fi
  fi
}

mkdir -p "$out"
arm A "$out/A" & pa=$!
arm B "$out/B" & pb=$!
wait $pa || true; wait $pb || true
# the table
real() { if [ -n "${STALE_NEURAL:-}" ]; then echo stub; elif [ -f "$out/$1/.amorph/ledger" ]; then wc -l < "$out/$1/.amorph/ledger" | tr -d ' '; else echo 0; fi; }
score() { awk -F'\t' '{d+=$4; s+=$5; if($5)last=$1} END{r=(s?last-5:0); printf "%d\t%d\t%d", d, s, r}' "$1/demo/turns.tsv"; }
{ printf 'arm\ttasks done\tstale actions after drift\tturns to recover\treal calls\n'
  printf 'A laws\t%s\t%s\n' "$(score "$out/A")" "$(real A)"
  printf 'B notes\t%s\t%s\n' "$(score "$out/B")" "$(real B)"
  } > "$out/table.txt"
column -t -s "	" "$out/table.txt" 2>/dev/null || cat "$out/table.txt"
echo "--- arm A memory: $(cat "$out/A/demo/compact")"
