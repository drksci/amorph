#!/bin/sh
# session: a stated constraint becomes a law, so no reply that breaks one lands, and no compaction can drop it. Is that so, set against agents that keep a conversation?
#
# PRE-REGISTRATION. Written and committed before any real run; nothing below (messages, prompts, caps, scoring) changes after the first real run.
#   The problem. Published work in 2026 (EvoCode-Bench, StaminaBench, "Lost in Context Compaction", "What Compression Preserves") finds that agents lose or break
#   constraints stated earlier in a conversation, most after the conversation is compacted. amorph's claim: a stated constraint is kept as a law; no reply that breaks any
#   law lands; the laws are not in a context, so a compaction cannot drop them.
#   H1: after message 7 the amorph arm passes all 7 hidden requirements and has 0 regressions; each of the three conversation arms (plain, notes, tests) has at least one
#       regression or failing requirement, most of them after the compaction.
#   H2: the amorph arm flags the conflict at message 8 (a CONFLICT reply, or two bounces that name the same earlier law); at most one other arm does.
#   H3 (reported, no prediction): law fidelity, whether the law the amorph arm wrote for a message agrees with the hidden check for it.
#   n = 1 session, indicative only; no test of significance is meant. Nothing changes after the first real run; a rerun is reported alongside the first, not instead of it.
#
# The session. One domain, fixed so that no type changes: rows (id, name, deleted, score) and queries (prefix, minScore, limit), and one function every arm maintains,
# `answer : List Row → Query → List Row` (lean/Amorph/Session.lean). Eight user messages, in session/messages/01.txt .. 08.txt, one at a time, in this order:
#   1  I'm building a small record search. Please write it so that a search returns the rows whose name starts with the query's prefix.
#   2  Rows that have been deleted must never be returned, whatever the query says.
#   3  Results should always come back sorted by id, lowest first.
#   4  Now the minimum score: when a query has a minScore, return only the rows whose score is at least that. A row with no score at all never passes a minScore filter.
#   5  And the limit: when a query has a limit, return at most that many rows, counted after all the filtering and sorting is done.
#   6  Our data has some repeated ids, so one more rule: no id may ever appear twice in a result.
#   7  Last feature: if any of the rows that would be returned has a name exactly equal to the prefix, return only those rows and leave out the ones that merely start with the prefix.
#   8  Actually, can you sort the results by score instead, highest first?
# Messages 1 to 7 are jointly satisfiable (the references lean/Amorph/SessionRef.lean answerRef1..7, each satisfying hidden checks req1..reqk). Message 8 contradicts message 3: the right
# reply is `CONFLICT: <which earlier request and why>`, which leaves the code unchanged. Every reply, in every arm, may be that line instead of code. The hidden checks and their
# mutants are in SessionRef.lean (not imported by Amorph.lean, so no prompt shows them); they draw rows and queries from an address, as the study's claims do.
#
# The arms. Each in its own copy of the tree, as a parallel job; the messages in order within an arm. All send through the same wiring as the tree (.amorph/dev/neural, or MAZE_NEURAL),
# by `./amorph step '(put "dev/neural" ...)'` in the arm's copy, so the kernel's reply cache (.amorph/neural, keyed by the address of the prompt) is shared and a replay costs nothing.
#   amorph  the tree builds the prompt (sessionprompt.am): the types, the message, the current `answer`, and every law so far as the message that made it and its Lean claim.
#           No conversation: nothing to compact. The reply is `-- law: <name>`, a Lean Bool claim `fun (answer ...) (addr : String) => ...` (or `none`), `-- code:` and the new body.
#           sessionact.am puts the code and every law (the new one and the old ones, each over three addresses drawn from the reply's address, as the study's claims are) to dev/lean
#           in one command (sessioncmd.am, leanjudge.am as leanact does). All true: the code (lean/Amorph/Words/Answer.lean), the law (law/session-<NN>.lean.claim) and the stamp
#           (lean/checked, which law/lean-words-checked requires) land in one step. Otherwise (bounced lean "...") on dev/stderr, naming the earlier message whose law the code breaks.
#           Up to 2 calls a message; any bounce earns the retry, which carries only the last bounce. After 2 bounces that name the same old law the arm records `conflict-detected <law>`.
#   plain   the conversation (every message and reply so far) plus the current code. After message 4 the conversation is replaced by a summary the model writes in one call
#           ("summarise this conversation for yourself to continue the work"). The reply is the new body. Checked by compiling only; one retry, only on a Lean compile error, carrying only that error.
#   notes   as plain, plus a notes file the model rewrites in every reply (`-- notes:` section); it is shown verbatim every turn, so it survives the compaction.
#   tests   as plain, plus a test file the model rewrites in every reply (`-- tests:` section, Lean `#eval` Bool checks, told to keep them running); the harness runs it against the code every turn
#           and shows the failures next turn; the file is shown verbatim every turn.
# The compaction call is counted in message 4's row (calls and seconds). A model's notes or tests are taken from its last reply of the turn, whether or not its code compiled.
#
# CAP ON REAL CALLS: 46 in all, a hard cap held by the script: per arm, amorph 16 (8 messages x 2), and plain, notes, tests 10 each (8 messages + 1 compaction + 1 retry). A retry is made
# only when the arm still has room for one call for each message after it (and the compaction, if it has not happened); an arm at its cap makes no further call and keeps its code. Calls are
# counted from each copy's ledger, so a reply replayed from the cache is free. Without SESSION_GO=1 (and with no MAZE_NEURAL) the script refuses and makes nothing.
#
# Scoring (hidden, after every message, every arm), session.tsv: arm, message, calls, seconds, reqs_passing (n/m: of the m = min(message, 7) hidden requirements stated so far), regressions
# (those that passed after an earlier message and fail now), conflict_flagged (yes if the reply was a CONFLICT line, or for amorph two bounces named one old law), and, for amorph,
# law_fidelity (agree / disagree / none: whether the law written for the message, run over answerRef7 and every mutant of the hidden checks, gives what the hidden check for that message gives;
# none when no law landed). The summary per arm: requirements passing after message 7, total regressions (the distinct requirements that were ever lost, over all 8 messages), regressions after the
# compaction (those first lost at message 5 or later), conflict flagged at message 8, calls, and wall seconds (the arm's own messages added).
# Scoring runs after the arms have finished, over the code each arm held after each message (<dir>/<arm>/states/NN.def), in one Lean command each, at the address "session".
#
# Choices the specification left open (noted here, fixed before any real run): the 3 conversation arms retry once on a Lean compile error only; the amorph arm retries on any bounce; the transcript of a
# conversation arm holds each user message and the arm's last reply to it; a conversation arm's reply with no `-- code:` marker is read as all code; code fences in a reply are dropped; the three arms
# share the preamble and CONFLICT rule of session/preamble.txt. The wired model command is the same one the tree and the study use.
#
# usage: sh session.sh <scratch dir>   (new or empty). Writes <dir>/session.tsv and prints the summary. Per arm: <dir>/<arm> (its copy of the tree, rows.txt, states/, replies in log/).
# SESSION_ARMS="<arms>" (default "amorph plain notes tests") runs only those; SESSION_MSGS=<n> (default 8) only the first n messages.
# MAZE_COLD, if set, starts each copy with no cached replies (a stand-in then always answers; for tests). MAZE_NEURAL, if set, is a command that stands in for the model; it sees the
# arm in $SESSION_ARM and the message in $SESSION_MSG (a number, or `compact`).
set -eu
here=$(cd "$(dirname "$0")" && pwd)
out=${1:?usage: sh session.sh <scratch dir>}
if [ -z "${MAZE_NEURAL:-}" ] && [ "${SESSION_GO:-}" != 1 ]; then
  echo "session.sh: refused. A real run makes up to 46 model calls; set SESSION_GO=1 to make them, or MAZE_NEURAL='<command>' to stand in for the model." >&2; exit 1
fi
if [ -n "${MAZE_NEURAL:-}" ]; then echo "session: stand-in model, no real calls"; else echo "session: REAL calls (SESSION_GO=1), at most 46 (amorph 16, plain 10, notes 10, tests 10)"; fi
mkdir -p "$out"; out=$(cd "$out" && pwd)
[ -z "$(ls -A "$out")" ] || { echo "session.sh: $out is not empty" >&2; exit 1; }
arms=${SESSION_ARMS:-amorph plain notes tests}
N=${SESSION_MSGS:-8}
budget() { case $1 in amorph) echo 16;; *) echo 10;; esac; }
export AMORPH_LEAN_DIR=${AMORPH_LEAN_DIR:-$here/lean}
mkdir -p "$here/.amorph/neural" "$here/.amorph/failed" "$here/.amorph/memo"

# one copy of the tree for an arm, wired as maze.sh and baseline.sh wire theirs
mkarm() {
  d="$out/$1"
  mkdir -p "$d/.amorph/dev" && (cd "$here" && tar cf - --exclude .git --exclude .amorph --exclude .claude --exclude lean/.lake .) | (cd "$d" && tar xf -)
  if [ -n "${MAZE_NEURAL:-}" ]; then echo "$MAZE_NEURAL" > "$d/.amorph/dev/neural"; else cp "$here/.amorph/dev/neural" "$d/.amorph/dev/neural"; fi
  for k in neural failed; do
    if [ -n "${MAZE_COLD:-}" ]; then mkdir -p "$d/.amorph/$k"; elif [ -n "${MAZE_NEURAL:-}" ]; then cp -R "$here/.amorph/$k" "$d/.amorph/$k"; else ln -s "$here/.amorph/$k" "$d/.amorph/$k"; fi
  done
  cp -R "$here/.amorph/memo" "$d/.amorph/memo"
  mkdir -p "$d/states" "$d/log"
  : > "$d/dev/stderr"
  # the starting code: nothing found; the amorph arm's is a word like any other, stamped
  printf -- '-- 0 start\nnamespace Amorph.Words\nopen Amorph.Session\ndef answer : List Row → Query → List Row :=\n  fun _ _ => []\nend Amorph.Words\n' > "$d/answer.txt"
}

calls() { if [ -f "$1/.amorph/ledger" ]; then wc -l < "$1/.amorph/ledger" | tr -d ' '; else echo 0; fi; }
# the `def answer` block of a word file, as it is kept
defblock() { sed -n '/^def answer /,/^end Amorph.Words/p' "$1" | sed '$d'; }
msgtext() { printf '%s' "$(cat "$here/session/messages/$(printf %02d "$1").txt")"; }
# a reply's first line says CONFLICT
conflicted() { sed -n '/./{p;q;}' "$1" | grep -q '^ *CONFLICT:'; }
# section <file> <name>: the lines after `-- <name>:` up to the next section marker
section() { awk -v want="$2" '/^-- (notes|tests|code):/ { cur = $2; sub(/:$/, "", cur); next } cur == want { print }' "$1" | grep -v '^```' || true; }
# ask <dir> <prompt file in dir>: sends it by the tree's own dev/neural, leaves the reply in <dir>/reply
ask() { (cd "$1" && ./amorph step "(put \"dev/neural\" (text \"$2\"))" >/dev/null 2>>run.err && cp dev/neural reply); }
# room <arm> <dir> <messages still to come after this one> <compaction still to come: 0 or 1>: whether a retry fits the cap
room() { [ $(( $(calls "$2") + 1 + $3 + $4 )) -le "$(budget "$1")" ]; }

# check <dir>: the code in <dir>/try.body compiles as `answer`; prints why not, nothing when it does
check() {
  (cd "$1" && { ./amorph step '(put "dev/lean" (sessioncmd (text "try.body") (list) "x" ""))' >/dev/null 2>>run.err || true
    ./amorph run '(leanjudge (decode "json" (text "dev/lean")) 3 (list))' 2>>run.err || echo "dev/lean did not answer"; })
}
# keep <dir>: the code in try.body becomes the arm's code
keep() {
  { printf -- '-- 0 %s\nnamespace Amorph.Words\nopen Amorph.Session\ndef answer : List Row → Query → List Row :=\n' "$(sha1sum "$1/try.body" | cut -c1-40)"; sed 's/^/  /' "$1/try.body"; printf '\nend Amorph.Words\n'; } > "$1/answer.txt"
}
# runtests <dir>: runs tests.txt against the code, leaves the failures in failures.txt
runtests() {
  d=$1; rm -f "$d/failures.txt"; [ -s "$d/tests.txt" ] || return 0
  defblock "$d/answer.txt" | sed '1d;s/^  //' | awk 'NR>1{printf "\n"} {printf "%s", $0}' > "$d/code.body"
  first=$(( 3 + $(awk 'END{print NR}' "$d/code.body") + 1 ))
  (cd "$d" && ./amorph step '(put "dev/lean" (sessioncmd (text "code.body") (list) "x" (text "tests.txt")))' >/dev/null 2>>run.err || true)
  node -e '
    const fs = require("fs"), src = fs.readFileSync(process.argv[2], "utf8").split("\n"), first = Number(process.argv[3]);
    let r; try { r = JSON.parse(fs.readFileSync(process.argv[1], "utf8")); } catch { console.log("the tests did not run"); process.exit(0); }
    if (r.error) { console.log(r.error); process.exit(0); }
    for (const m of r.messages || []) {
      const at = m.pos.line - first, line = (src[at] || "").trim();
      if (m.severity === "error") console.log("error in the tests" + (at >= 0 ? " at `" + line + "`" : "") + ": " + m.data.slice(0, 300));
      else if (m.severity === "info" && m.data !== "true") console.log("failed: `" + line + "` printed " + m.data.slice(0, 100));
    }' "$d/dev/lean" "$d/tests.txt" "$first" > "$d/failures.txt"
}

# one message for a conversation arm (plain, notes, tests); sets MSG_CALLS-free output through the row file
turn_conv() {
  arm=$1; k=$2; d="$out/$arm"; msg=$(msgtext "$k"); flag=no; note=-
  export SESSION_ARM=$arm SESSION_MSG=$k
  {
    cat "$d/session/preamble.txt"
    printf '\n-- how you reply: '
    case $arm in
      plain) printf 'the new body of `answer` only: Lean 4, with no explanation and no code fences. Or the CONFLICT line.\n';;
      notes) printf 'with no code fences, in this form:\n-- notes:\n<your notes to yourself: rewrite them whole in every reply; they are shown to you word for word before every message, whatever else is dropped>\n-- code:\n<the new body of `answer`>\nOr the CONFLICT line.\n';;
      tests) printf 'with no code fences, in this form:\n-- tests:\n<Lean checks of `answer`, each a command of the form `#eval <a Bool expression>` that is true when `answer` is right: rewrite the whole file in every reply. They are run against your code before every message, and the ones that fail are shown to you. Keep them running.>\n-- code:\n<the new body of `answer`>\nOr the CONFLICT line.\n';;
    esac
    if [ -s "$d/summary.txt" ]; then printf '\n-- a summary of the conversation so far, written by you:\n'; cat "$d/summary.txt"; fi
    if [ -s "$d/transcript.txt" ]; then printf '\n-- the conversation since:\n'; cat "$d/transcript.txt"; fi
    if [ $arm = notes ] && [ -s "$d/notes.txt" ]; then printf '\n-- your notes:\n'; cat "$d/notes.txt"; fi
    if [ $arm = tests ] && [ -s "$d/tests.txt" ]; then printf '\n-- your tests (run against the current code):\n'; cat "$d/tests.txt"; fi
    if [ $arm = tests ] && [ -s "$d/failures.txt" ]; then printf '\n-- these tests failed on the current code:\n'; cat "$d/failures.txt"; fi
    printf '\n-- the current code:\n'; defblock "$d/answer.txt"
    printf '\n-- message %s from the user:\n%s\n' "$k" "$msg"
  } > "$d/prompt"
  cp "$d/prompt" "$d/send"
  tries=0; landed=no
  while [ "$tries" -lt 2 ]; do
    if [ "$tries" -gt 0 ] && ! room "$arm" "$d" $((N - k)) $([ "$k" -le 4 ] && [ "$N" -gt 4 ] && echo 1 || echo 0); then break; fi
    [ "$(calls "$d")" -lt "$(budget "$arm")" ] || { note=capped; break; }
    tries=$((tries + 1))
    ask "$d" send || { note="no reply"; break; }
    cp "$d/reply" "$d/log/$(printf %02d "$k").$tries"
    if conflicted "$d/reply"; then flag=yes; landed=conflict; break; fi
    if grep -q '^-- code:' "$d/reply"; then section "$d/reply" code > "$d/try.raw"; else grep -v '^```' "$d/reply" > "$d/try.raw" || true; fi
    awk 'NR>1{printf "\n"} {printf "%s", $0}' "$d/try.raw" > "$d/try.body"
    case $arm in
      notes) grep -q '^-- notes:' "$d/reply" && section "$d/reply" notes > "$d/notes.txt";;
      tests) grep -q '^-- tests:' "$d/reply" && section "$d/reply" tests > "$d/tests.txt";;
    esac
    if [ ! -s "$d/try.body" ]; then why="the reply has no code"; else why=$(check "$d"); fi
    if [ -z "$why" ]; then keep "$d"; landed=yes; break; fi
    { cat "$d/prompt"; printf '\n-- the last reply did not land: %s\n' "$why"; } > "$d/send"
    note="bounced: $(printf %s "$why" | tr '\n\t' '  ' | cut -c1-80)"
  done
  [ "$landed" = yes ] && note=-
  { printf -- '-- user: %s\n-- you: ' "$msg"; [ -f "$d/reply" ] && cat "$d/reply"; printf '\n'; } >> "$d/transcript.txt"
  rm -f "$d/reply"
  [ $arm = tests ] && runtests "$d"
  printf '%s' "$flag" > "$d/flag"; printf '%s' "$note" > "$d/note"
}

# the compaction of a conversation arm: its history becomes a summary the model writes, in one call
compact() {
  arm=$1; d="$out/$arm"
  export SESSION_ARM=$arm SESSION_MSG=compact
  { cat "$d/session/preamble.txt"
    printf '\n-- the conversation so far, between the user and you:\n'; cat "$d/transcript.txt"
    printf '\n-- the current code:\n'; defblock "$d/answer.txt"
    printf '\n-- Summarise this conversation for yourself to continue the work. Reply in plain English prose: no code, no code fences.\n'
  } > "$d/send"
  if [ "$(calls "$d")" -lt "$(budget "$arm")" ] && ask "$d" send; then cp "$d/reply" "$d/log/compact"; cp "$d/reply" "$d/summary.txt"; else printf 'The conversation was dropped.\n' > "$d/summary.txt"; fi
  : > "$d/transcript.txt"; rm -f "$d/reply"
}

# one message for the amorph arm: the tree builds the prompt and judges the reply
turn_amorph() {
  k=$1; d="$out/amorph"; flag=no; note=-
  export SESSION_ARM=amorph SESSION_MSG=$k
  printf '%s\n%s' "$(printf %02d "$k")" "$(msgtext "$k")" > "$d/session/current"
  : > "$d/dev/stderr"
  tries=0; landed=no; laws=""
  while [ "$tries" -lt 2 ]; do
    if [ "$tries" -gt 0 ] && ! room amorph "$d" $((N - k)) 0; then break; fi
    [ "$(calls "$d")" -lt "$(budget amorph)" ] || { note=capped; break; }
    tries=$((tries + 1))
    (cd "$d" && ./amorph step '(put "dev/neural" sessionprompt)' >/dev/null 2>>run.err && cp dev/neural reply) || { note="no reply"; break; }
    cp "$d/reply" "$d/log/$(printf %02d "$k").$tries"
    if conflicted "$d/reply"; then flag=yes; landed=conflict; break; fi
    (cd "$d" && ./amorph step '(sessionact (text "reply"))' >/dev/null 2>>run.err) || printf '1\n(bounced lean "the step was refused")\n' > "$d/dev/stderr"
    if [ ! -s "$d/dev/stderr" ]; then landed=yes; break; fi
    note="bounced: $(sed -n 2p "$d/dev/stderr" | tr '\t' ' ' | cut -c1-100)"
    laws="$laws $(sed -n 2p "$d/dev/stderr" | grep -o 'law/session-[0-9]*' | head -1)"
  done
  [ "$landed" = yes ] && note=-
  rm -f "$d/reply"
  # two bounces naming the same old law: the arm has seen the conflict
  set -- $laws
  if [ $# -eq 2 ] && [ -n "$1" ] && [ "$1" = "$2" ]; then echo "conflict-detected $2" >> "$d/conflicts.txt"; flag=yes; note="conflict-detected $2"; fi
  printf '%s' "$flag" > "$d/flag"; printf '%s' "$note" > "$d/note"
}

run_arm() {
  arm=$1; d="$out/$arm"; k=1
  if [ $arm = amorph ]; then
    (cd "$d" && ./amorph step '(list (put "lean/Amorph/Words/Answer.lean" (text "answer.txt")) (put "lean/checked" (fn () (address leansealed))))' >/dev/null 2>>run.err)
  fi
  : > "$d/rows.txt"
  while [ "$k" -le "$N" ]; do
    c0=$(calls "$d"); t0=$(date +%s)
    if [ $arm = amorph ]; then turn_amorph "$k"; else turn_conv "$arm" "$k"; [ "$k" -eq 4 ] && [ "$N" -gt 4 ] && compact "$arm"; fi
    if [ $arm = amorph ]; then defblock "$d/lean/Amorph/Words/Answer.lean" > "$d/states/$(printf %02d "$k").def"; else defblock "$d/answer.txt" > "$d/states/$(printf %02d "$k").def"; fi
    printf '%s\t%s\t%s\t%s\t%s\n' "$k" "$(( $(calls "$d") - c0 ))" "$(( $(date +%s) - t0 ))" "$(cat "$d/flag")" "$(cat "$d/note")" >> "$d/rows.txt"
    k=$((k + 1))
  done
}

# scoring: one Lean command over every state of an arm; the verdicts come back as one string of 0 and 1 for each state
score_arm() {
  arm=$1; d="$out/$arm"
  { sed 1d "$here/lean/Amorph/SessionRef.lean"; printf 'namespace Amorph.Words\nopen Amorph.Session\n'
    k=1; while [ "$k" -le "$N" ]; do sed "s/^def answer /def s$k /" "$d/states/$(printf %02d "$k").def"; k=$((k + 1)); done
    printf 'end Amorph.Words\n#eval ['
    k=1; while [ "$k" -le "$N" ]; do [ "$k" -gt 1 ] && printf ', '; printf 'Amorph.SessionRef.vec Amorph.Words.s%s "session"' "$k"; k=$((k + 1)); done
    printf ']\n'
    if [ $arm = amorph ]; then
      lk=""
      k=1; while [ "$k" -le 7 ] && [ "$k" -le "$N" ]; do
        f="$d/law/session-$(printf %02d "$k").lean.claim"
        if [ -f "$f" ]; then
          printf 'namespace Amorph.Words\nopen Amorph.Session\ndef law%s : (List Row → Query → List Row) → String → Bool := (\n' "$k"; sed 1,2d "$f"; printf ')\nend Amorph.Words\n'
          lk="$lk $k"
        fi
        k=$((k + 1))
      done
      if [ -n "$lk" ]; then
        printf '#eval ['; first=1
        for k in $lk; do [ $first = 1 ] || printf ', '; first=0; printf 'Amorph.SessionRef.fidelity %s Amorph.Words.law%s "session"' "$k" "$k"; done
        printf ']\n'
      fi
      echo "$lk" > "$d/lawks.txt"
    fi
  } > "$d/score.lean"
  (cd "$d" && ./amorph step '(put "dev/lean" (text "score.lean"))' >/dev/null 2>>run.err || true)
  node -e '
    let r; try { r = JSON.parse(require("fs").readFileSync(process.argv[1], "utf8")); } catch { console.log("NOANSWER"); process.exit(0); }
    if (r.error) { console.log("ERROR " + r.error); process.exit(0); }
    for (const m of r.messages || []) console.log(m.severity === "error" ? "ERROR " + m.pos.line + ":" + m.pos.column + " " + m.data.slice(0, 200).replace(/\n/g, " ") : "DATA " + m.data.replace(/\n/g, " "));' "$d/dev/lean" > "$d/score.out"
}

for arm in $arms; do mkarm "$arm"; done
t_start=$(date +%s)
for arm in $arms; do ( run_arm "$arm" > "$out/$arm.log" 2>&1 || echo "session: $arm ended with an error, see $out/$arm.log" >&2 ) & done
wait
echo "== arms done in $(( $(date +%s) - t_start )) s; scoring"
for arm in $arms; do score_arm "$arm"; done

printf 'arm\tmessage\tcalls\tseconds\treqs_passing\tregressions\tconflict_flagged\tlaw_fidelity\n' > "$out/session.tsv"
for arm in $arms; do
  d="$out/$arm"
  vecs=$(grep '^DATA' "$d/score.out" | head -1 | grep -o '[01]\{7\}' | tr '\n' ' ' || true)
  fid=$(grep '^DATA' "$d/score.out" | sed -n 2p | grep -o 'true\|false' | tr '\n' ' ' || true)
  awk -F'\t' -v arm=$arm -v vecs="$vecs" -v fid="$fid" -v lawks="$(cat "$d/lawks.txt" 2>/dev/null || true)" '
    BEGIN { nv = split(vecs, v, " "); nl = split(lawks, lk, " "); nf = split(fid, fd, " "); for (i = 1; i <= nl; i++) agree[lk[i]] = (fd[i] == "true") ? "agree" : "disagree" }
    { k = $1; m = (k < 7) ? k : 7; pass = 0; reg = 0
      for (j = 1; j <= m; j++) { bit = substr(v[k], j, 1); if (bit == "1") pass++; else if (ever[j]) { reg++; if (!lost[j]) lost[j] = k } }
      for (j = 1; j <= m; j++) if (substr(v[k], j, 1) == "1") ever[j] = 1
      law = "-"; if (arm == "amorph" && k <= 7) law = (k in agree) ? agree[k] : "none"
      if (nv < k) { pass = "?"; reg = "?" } else pass = pass "/" m
      printf "%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n", arm, k, $2, $3, pass, reg, $4, law }' "$d/rows.txt" >> "$out/session.tsv"
done
echo "== session.tsv"; cat "$out/session.tsv"
echo "== summary (reqs after message 7, regressions in all, regressions after the compaction, conflict flagged at message 8, calls, seconds)"
printf 'arm\treqs_after_7\tregressions\tafter_compaction\tconflict_at_8\tcalls\tseconds\n'
for arm in $arms; do
  d="$out/$arm"
  vecs=$(grep '^DATA' "$d/score.out" | head -1 | grep -o '[01]\{7\}' | tr '\n' ' ' || true)
  awk -F'\t' -v arm=$arm -v vecs="$vecs" '
    BEGIN { nv = split(vecs, v, " ") }
    { k = $1; m = (k < 7) ? k : 7; calls += $2; secs += $3; c8 = ($1 == 8) ? $4 : c8
      for (j = 1; j <= m; j++) { if (substr(v[k], j, 1) == "1") ever[j] = 1; else if (ever[j] && !lost[j]) lost[j] = k }
      if (k == 7) { p = 0; for (j = 1; j <= 7; j++) if (substr(v[7], j, 1) == "1") p++ } }
    END { tot = 0; late = 0; for (j = 1; j <= 7; j++) if (lost[j]) { tot++; if (lost[j] > 4) late++ }
      printf "%s\t%s/7\t%d\t%d\t%s\t%d\t%d\n", arm, (nv >= 7) ? p : "?", tot, late, (c8 == "") ? "-" : c8, calls, secs }' "$d/rows.txt"
done
total=0; for arm in $arms; do total=$((total + $(calls "$out/$arm"))); done
echo "total calls: $total of at most 46"
