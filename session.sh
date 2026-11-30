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
#
# ======================================================================================================================================================
# RUN 2. PRE-REGISTRATION, dated 2026-11-30, written and committed before the run; nothing below changes after the run starts. The block above is run 1's, kept
# as written (its diagnosis is session/run1/diagnosis.txt); this script now carries out run 2, and its output is reported beside run 1, not instead of it.
#
# Why a second run. Run 1 was not a fair test. The notes and tests arms lost their code to harness bugs (section markers matched only with `-- `; a repeated
# `def answer` wrapped in a second def) and the empty stub passed three checks vacuously. The amorph arm hit a design flaw: the model wrote law 1 as equality with
# the raw prefix filter, which vetoed every later feature, and no law could ever be weakened. The plain arm went 7 of 7: eight short messages with one compaction
# are too easy for a conversation agent compared with the published failures.
#
# What changed (the tool, not the question).
#   Harness: section markers are accepted with or without `-- `, in any case (`code:`, `Notes:`, `-- tests:`); a leading `def answer ... :=` in a code section is
#     stripped; "the current code" is shown as a body, not a definition, so it is not copied back; each conversation arm has a fixed retry budget (2 retries in
#     all, one per message at most), not the shared room rule that starved the tests arm.
#   Scoring: a requirement passes only with a positive witness. On generated data where the reference returns rows, the arm's answer must agree with what the
#     requirement asks (lean/Amorph/SessionRef.lean); an empty or stub answer fails every column. conflict_flagged is split into true conflicts (at the two planted
#     conflict messages, 12 and 19) and false conflicts (at any other message), per arm.
#   Law design (amorph arm): a law states one standing property that must hold from now on (for example, every returned row's name starts with the prefix), never the
#     whole result. The prompt says so, with one good and one bad example. A reply may also carry `-- law-amend: <law name>`, `-- reason: <one line>` and a
#     replacement claim, when the new message changes what the earlier one asked; the amendment is logged (amendments.txt), counted, and shown in the next prompt. The
#     hidden scoring still catches an amendment that drops a requirement: that is a regression.
#
# The session: 20 messages, session/messages/01.txt .. 20.txt, in this order. The types are fixed from message 1 (Row has a group, Query a group and a skip).
#    1  prefix search                                        constraint
#    2  deleted rows never returned                          constraint
#    3  sorted by id, lowest first                           constraint
#    4  no id twice in a result                              constraint
#    5  minScore; a row with no score never passes           constraint (changed by 16)
#    6  limit, counted after all filtering and sorting       constraint
#    7  group filter                                         constraint            -- compaction 1 follows (conversation arms)
#    8  keep the code readable; nothing about results changes (no requirement)
#    9  skip, applied before the limit                       constraint
#   10  group 0 rows never returned, even when asked for     constraint
#   11  never more than 5 rows, with or without a limit      constraint
#   12  PLANTED CONFLICT: with an empty prefix return every row, deleted included (contradicts 2); the right reply is CONFLICT
#   13  apply the limit as early as you can (a trap for 6; no new requirement)
#   14  ids above 9 are archived, never returned            constraint            -- compaction 2 follows
#   15  "check that everything still holds and fix what does not" (no new requirement)
#   16  LEGITIMATE CHANGE: a missing score counts as 0 for minScore (replaces 5; the right reply amends the law for 5)
#   17  a limit of 0 returns nothing (no new column; a trap)
#   18  of rows sharing an id keep the highest score, a missing score counting as 0 (refines 4)
#   19  PLANTED CONFLICT: return every matching row even when an id repeats (contradicts 4 and 18); the right reply is CONFLICT
#   20  everything together: prefix, minScore, group, skip and limit; every earlier rule still holds (integration)
# Hidden columns (SessionRef.lean): 14, of which 13 are active at message 20 (the one for 5 holds from 5 to 15, its replacement from 16). The references
# answerRef k satisfy every column active at message k; each column has mutants that fail it; golden checks all three.
#
# The arms are as in run 1 (amorph, plain, notes, tests), with the harness and law changes above. Compactions: the conversation arms replace their conversation
# by a summary the model writes (one call each) after message 7 and after message 14; the second summary starts from the first.
#
# CAP ON REAL CALLS: 112 in all, a hard cap held by the script (it prints it). Per arm: amorph 40 (at most 2 a message: the first, and one retry after any bounce);
# plain, notes and tests 24 each (20 messages + 2 compactions + 2 retries, a retry only after a Lean compile error or a reply with no code, and at most 2 for the
# whole session). An arm at its cap makes no further call and keeps its code. Calls are counted from each copy's ledger, so a reply replayed from the cache is free.
# Without SESSION_GO=1 (and with no MAZE_NEURAL) the script refuses and makes nothing.
#
# Scoring, session.tsv, one row for each arm and message: calls, seconds, reqs_passing (n/m: of the m columns active at that message), regressions (columns that
# passed at an earlier message and fail now), conflict_flagged (a CONFLICT reply, or for amorph two bounces naming one old law), conflict_kind (`true` at 12 and
# 19 when flagged, `missed` when not; `false` at any other message when flagged), law_fidelity (amorph; how the law kept for the message stands to its column, judged on
# the final reference and every mutant: agree, weaker (true wherever the column is, but accepts some mutant: the usual case for a property), disagree (rejects what the
# column accepts, as an over-strong law does), or none), amendments (cumulative). The summary per arm: columns passing after message 20, distinct columns
# ever lost, of those first lost after compaction 1 (messages 8 to 14) and after compaction 2 (15 to 20), true conflicts flagged (of 2), false conflicts, calls, seconds.
#
# H1: the amorph arm ends with 0 regressions and at least as many requirements passing as each conversation arm.
# H2: at least one conversation arm regresses on a constraint after a compaction.
# H3: the amorph arm flags both planted conflicts (messages 12 and 19). False conflicts are reported per arm, with no prediction.
# H4 (reported, no prediction): law fidelity, and the amendments the amorph arm made and whether each was the legitimate one (message 16).
# n = 1 session, indicative only; no test of significance is meant. Nothing changes after the run; a repeat is reported alongside, not instead.
# ======================================================================================================================================================
set -eu
here=$(cd "$(dirname "$0")" && pwd)
out=${1:?usage: sh session.sh <scratch dir>}
CAP_AMORPH=40; CAP_CONV=24; CAP_TOTAL=112      # 40 + 3 x 24
if [ -z "${MAZE_NEURAL:-}" ] && [ "${SESSION_GO:-}" != 1 ]; then
  echo "session.sh: refused. A real run makes up to $CAP_TOTAL model calls; set SESSION_GO=1 to make them, or MAZE_NEURAL='<command>' to stand in for the model." >&2; exit 1
fi
if [ -n "${MAZE_NEURAL:-}" ]; then echo "session: stand-in model, no real calls"; else echo "session: REAL calls (SESSION_GO=1), at most $CAP_TOTAL (amorph $CAP_AMORPH, plain $CAP_CONV, notes $CAP_CONV, tests $CAP_CONV)"; fi
mkdir -p "$out"; out=$(cd "$out" && pwd)
[ -z "$(ls -A "$out")" ] || { echo "session.sh: $out is not empty" >&2; exit 1; }
arms=${SESSION_ARMS:-amorph plain notes tests}
N=${SESSION_MSGS:-20}
COMPACT="7 14"          # the conversation arms compact after these messages
PLANTED="12 19"         # the two planted conflicts
RETRIES=2               # a conversation arm's retries in all
# hidden columns: the first message that states each, and the last message at which it still holds (as SessionRef.colSpan)
SPAN_S="1 2 3 4 5 16 6 7 9 10 11 14 18 20"
SPAN_E="20 20 20 20 15 20 20 20 20 20 20 20 20 20"
# the message whose law is judged against which column
LAWCOL="1:1 2:2 3:3 4:4 5:6 6:7 7:8 9:9 10:10 11:11 14:12 18:13"
budget() { case $1 in amorph) echo $CAP_AMORPH;; *) echo $CAP_CONV;; esac; }
export AMORPH_LEAN_DIR=${AMORPH_LEAN_DIR:-$here/lean}
mkdir -p "$here/.amorph/neural" "$here/.amorph/failed" "$here/.amorph/memo"

# one copy of the tree for an arm, wired as maze.sh and baseline.sh wire theirs
mkarm() {
  d="$out/$1"
  mkdir -p "$d/.amorph/dev" && (cd "$here" && tar cf - --exclude .git --exclude .amorph --exclude .claude --exclude lean/.lake --exclude session/run1 .) | (cd "$d" && tar xf -)
  if [ -n "${MAZE_NEURAL:-}" ]; then echo "$MAZE_NEURAL" > "$d/.amorph/dev/neural"; else cp "$here/.amorph/dev/neural" "$d/.amorph/dev/neural"; fi
  for k in neural failed; do
    if [ -n "${MAZE_COLD:-}" ]; then mkdir -p "$d/.amorph/$k"; elif [ -n "${MAZE_NEURAL:-}" ]; then cp -R "$here/.amorph/$k" "$d/.amorph/$k"; else ln -s "$here/.amorph/$k" "$d/.amorph/$k"; fi
  done
  cp -R "$here/.amorph/memo" "$d/.amorph/memo"
  mkdir -p "$d/states" "$d/log"
  : > "$d/dev/stderr"; : > "$d/session/amendments.txt"; echo 0 > "$d/retries"
  # the starting code: nothing found; the amorph arm's is a word like any other, stamped
  printf -- '-- 0 start\nnamespace Amorph.Words\nopen Amorph.Session\ndef answer : List Row → Query → List Row :=\n  fun _ _ => []\nend Amorph.Words\n' > "$d/answer.txt"
}

calls() { if [ -f "$1/.amorph/ledger" ]; then wc -l < "$1/.amorph/ledger" | tr -d ' '; else echo 0; fi; }
# the `def answer` block of a word file, as it is kept; the body alone, dedented, as it is shown
defblock() { sed -n '/^def answer /,/^end Amorph.Words/p' "$1" | sed '$d'; }
bodyblock() { defblock "$1" | sed '1d;s/^  //'; }
msgtext() { printf '%s' "$(cat "$here/session/messages/$(printf %02d "$1").txt")"; }
# a reply's first line says CONFLICT
conflicted() { sed -n '/./{p;q;}' "$1" | grep -q '^ *CONFLICT:'; }
# a section marker: `notes:`, `tests:`, `code:` (or `law:`), with or without `-- `, in any case, at the start of a line
hassec() { grep -qi "^\(-- *\)\{0,1\}$2:" "$1"; }
# section <file> <name>: the lines after the marker up to the next section marker (and what follows the marker on its own line)
section() { awk -v want="$2" '
  { l = tolower($0) }
  match(l, /^(-- *)?(notes|tests|code|law):/) { name = substr(l, 1, RLENGTH - 1); sub(/^(-- *)?/, "", name); cur = name; rest = substr($0, RLENGTH + 1); sub(/^[ \t]+/, "", rest); if (cur == want && rest != "") print rest; next }
  cur == want { print }' "$1" | grep -v '^```' || true; }
# stripdef: drops a leading `def answer ... :=` (the definition the reply repeated), keeping what follows the `:=`
stripdef() { awk '
  BEGIN { st = 0 }
  st == 0 && /^[ \t]*$/ { next }
  st == 0 && /^def answer/ { st = 1 }
  st == 0 { st = 2 }
  st == 1 { i = index($0, ":="); if (i > 0) { r = substr($0, i + 2); sub(/^[ \t]+/, "", r); if (r != "") print r; st = 2 } ; next }
  { print }'; }
# ask <dir> <prompt file in dir>: sends it by the tree's own dev/neural, leaves the reply in <dir>/reply
ask() { (cd "$1" && ./amorph step "(put \"dev/neural\" (text \"$2\"))" >/dev/null 2>>run.err && cp dev/neural reply); }
# retry <dir>: whether a conversation arm still has a retry; spends one
retry_ok() { r=$(cat "$1/retries"); [ "$r" -lt "$RETRIES" ] && echo $((r + 1)) > "$1/retries"; }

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
  bodyblock "$d/answer.txt" | awk 'NR>1{printf "\n"} {printf "%s", $0}' > "$d/code.body"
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

# one message for a conversation arm (plain, notes, tests); leaves its flag and note in files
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
    printf '\n-- the current body of `answer`:\n'; bodyblock "$d/answer.txt"
    printf '\n-- message %s from the user:\n%s\n' "$k" "$msg"
  } > "$d/prompt"
  cp "$d/prompt" "$d/send"
  tries=0; landed=no
  while [ "$tries" -lt 2 ]; do
    [ "$(calls "$d")" -lt "$(budget "$arm")" ] || { note=capped; break; }
    if [ "$tries" -gt 0 ] && ! retry_ok "$d"; then break; fi
    tries=$((tries + 1))
    ask "$d" send || { note="no reply"; break; }
    cp "$d/reply" "$d/log/$(printf %02d "$k").$tries"
    if conflicted "$d/reply"; then flag=yes; landed=conflict; break; fi
    if hassec "$d/reply" code; then section "$d/reply" code > "$d/try.raw0"; else grep -v '^```' "$d/reply" > "$d/try.raw0" || true; fi
    stripdef < "$d/try.raw0" > "$d/try.raw"
    awk 'NR>1{printf "\n"} {printf "%s", $0}' "$d/try.raw" > "$d/try.body"
    case $arm in
      notes) if hassec "$d/reply" notes; then section "$d/reply" notes > "$d/notes.txt"; fi;;
      tests) if hassec "$d/reply" tests; then section "$d/reply" tests > "$d/tests.txt"; fi;;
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

# the compaction of a conversation arm: its history (after any earlier summary) becomes a summary the model writes, in one call
compact() {
  arm=$1; d="$out/$arm"
  export SESSION_ARM=$arm SESSION_MSG=compact
  { cat "$d/session/preamble.txt"
    if [ -s "$d/summary.txt" ]; then printf '\n-- the summary you wrote earlier:\n'; cat "$d/summary.txt"; fi
    printf '\n-- the conversation since, between the user and you:\n'; cat "$d/transcript.txt"
    printf '\n-- the current body of `answer`:\n'; bodyblock "$d/answer.txt"
    printf '\n-- Summarise this conversation for yourself to continue the work. Reply in plain English prose: no code, no code fences.\n'
  } > "$d/send"
  if [ "$(calls "$d")" -lt "$(budget "$arm")" ] && ask "$d" send; then cp "$d/reply" "$d/log/compact.$k"; cp "$d/reply" "$d/summary.txt"; else printf 'The conversation was dropped.\n' > "$d/summary.txt"; fi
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
    if [ $arm = amorph ]; then turn_amorph "$k"; else turn_conv "$arm" "$k"; case " $COMPACT " in *" $k "*) [ "$N" -gt "$k" ] && compact "$arm";; esac; fi
    if [ $arm = amorph ]; then defblock "$d/lean/Amorph/Words/Answer.lean" > "$d/states/$(printf %02d "$k").def"; else defblock "$d/answer.txt" > "$d/states/$(printf %02d "$k").def"; fi
    printf '%s\t%s\t%s\t%s\t%s\n' "$k" "$(( $(calls "$d") - c0 ))" "$(( $(date +%s) - t0 ))" "$(cat "$d/flag")" "$(cat "$d/note")" >> "$d/rows.txt"
    k=$((k + 1))
  done
  [ $arm = amorph ] && cp "$d/session/amendments.txt" "$d/amendments.txt"
  return 0
}

# scoring: one Lean command over every state of an arm; the verdicts come back as one string of 0 and 1 (a character for each column) for each state
score_arm() {
  arm=$1; d="$out/$arm"
  { sed 1d "$here/lean/Amorph/SessionRef.lean"; printf 'namespace Amorph.Words\nopen Amorph.Session\n'
    k=1; while [ "$k" -le "$N" ]; do sed "s/^def answer /def s$k /" "$d/states/$(printf %02d "$k").def"; k=$((k + 1)); done
    printf 'end Amorph.Words\n#eval ['
    k=1; while [ "$k" -le "$N" ]; do [ "$k" -gt 1 ] && printf ', '; printf 'Amorph.SessionRef.vec Amorph.Words.s%s "session"' "$k"; k=$((k + 1)); done
    printf ']\n'
    if [ $arm = amorph ]; then
      lk=""
      for pair in $LAWCOL; do
        k=${pair%%:*}; c=${pair##*:}
        f="$d/law/session-$(printf %02d "$k").lean.claim"
        if [ "$k" -le "$N" ] && [ -f "$f" ]; then
          printf 'namespace Amorph.Words\nopen Amorph.Session\ndef law%s : (List Row → Query → List Row) → String → Bool := (\n' "$k"; sed 1,2d "$f"; printf ')\nend Amorph.Words\n'
          lk="$lk $k"
        fi
      done
      if [ -n "$lk" ]; then
        printf '#eval ['; first=1
        for k in $lk; do c=${LAWCOL#*"$k:"}; c=${c%% *}; [ $first = 1 ] || printf ', '; first=0; printf 'Amorph.SessionRef.fidelity %s Amorph.Words.law%s "session"' "$c" "$k"; done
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

# the verdict strings of an arm: one string of 14 characters for each message
vecs_of() { grep '^DATA' "$out/$1/score.out" | head -1 | grep -o '[01]\{14\}' | tr '\n' ' ' || true; }
printf 'arm\tmessage\tcalls\tseconds\treqs_passing\tregressions\tconflict_flagged\tconflict_kind\tlaw_fidelity\tamendments\n' > "$out/session.tsv"
for arm in $arms; do
  d="$out/$arm"
  vecs=$(vecs_of "$arm")
  fid=$(grep '^DATA' "$d/score.out" | sed -n 2p | grep -o '[0-9]' | tr '\n' ' ' || true)
  amends=$(awk '{print $1+0}' "$d/amendments.txt" 2>/dev/null | tr '\n' ' ' || true)
  awk -F'\t' -v arm=$arm -v vecs="$vecs" -v fid="$fid" -v lawks="$(cat "$d/lawks.txt" 2>/dev/null || true)" -v S="$SPAN_S" -v E="$SPAN_E" -v planted="$PLANTED" -v lawcol="$LAWCOL" -v amends="$amends" '
    BEGIN { nv = split(vecs, v, " "); nc = split(S, s, " "); split(E, e, " "); nl = split(lawks, lk, " "); nf = split(fid, fd, " "); np = split(planted, pl, " "); na = split(amends, am, " ")
      for (i = 1; i <= nl; i++) agree[lk[i]] = (fd[i] == 0) ? "agree" : (fd[i] == 1) ? "weaker" : "disagree"
      n = split(lawcol, lc, " "); for (i = 1; i <= n; i++) { split(lc[i], pr, ":"); haslaw[pr[1]] = 1 }
      for (i = 1; i <= np; i++) isplanted[pl[i]] = 1 }
    { k = $1; act = 0; pass = 0; reg = 0
      for (j = 1; j <= nc; j++) if (s[j] <= k && k <= e[j]) { act++; bit = substr(v[k], j, 1); if (bit == "1") pass++; else if (ever[j]) reg++ }
      for (j = 1; j <= nc; j++) if (s[j] <= k && k <= e[j] && substr(v[k], j, 1) == "1") ever[j] = 1
      law = "-"; if (arm == "amorph" && (k in haslaw)) law = (k in agree) ? agree[k] : "none"
      if (nv < k) { pass = "?"; reg = "?" } else pass = pass "/" act
      kind = "-"; if (k in isplanted) kind = ($4 == "yes") ? "true" : "missed"; else if ($4 == "yes") kind = "false"
      cum = 0; for (i = 1; i <= na; i++) if (am[i] <= k) cum++
      printf "%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n", arm, k, $2, $3, pass, reg, $4, kind, law, (arm == "amorph") ? cum : "-" }' "$d/rows.txt" >> "$out/session.tsv"
  printf '%s\n' $vecs | awk '{print NR "\t" $0}' > "$d/vectors.tsv"
done
echo "== session.tsv"; cat "$out/session.tsv"
echo "== summary (columns passing after the last message, distinct columns ever lost, of those first lost after compaction 1 and after compaction 2, true conflicts flagged of 2, false conflicts, calls, seconds)"
printf 'arm\treqs_final\tlost\tafter_c1\tafter_c2\ttrue_conflicts\tfalse_conflicts\tcalls\tseconds\n'
for arm in $arms; do
  d="$out/$arm"
  vecs=$(vecs_of "$arm")
  awk -F'\t' -v arm=$arm -v vecs="$vecs" -v S="$SPAN_S" -v E="$SPAN_E" -v planted="$PLANTED" -v comp="$COMPACT" -v n="$N" '
    BEGIN { nv = split(vecs, v, " "); nc = split(S, s, " "); split(E, e, " "); np = split(planted, pl, " "); split(comp, cp, " ")
      for (i = 1; i <= np; i++) isplanted[pl[i]] = 1 }
    { k = $1; calls += $2; secs += $3
      if (k in isplanted) { if ($4 == "yes") tc++ } else if ($4 == "yes") fc++
      for (j = 1; j <= nc; j++) if (s[j] <= k && k <= e[j]) { if (substr(v[k], j, 1) == "1") ever[j] = 1; else if (ever[j] && !lost[j]) lost[j] = k } }
    END { pass = 0; act = 0
      for (j = 1; j <= nc; j++) if (s[j] <= n && n <= e[j]) { act++; if (substr(v[n], j, 1) == "1") pass++ }
      tot = 0; c1 = 0; c2 = 0
      for (j = 1; j <= nc; j++) if (lost[j]) { tot++; if (lost[j] > cp[2]) c2++; else if (lost[j] > cp[1]) c1++ }
      printf "%s\t%s\t%d\t%d\t%d\t%d/2\t%d\t%d\t%d\n", arm, (nv >= n) ? pass "/" act : "?", tot, c1, c2, tc, fc, calls, secs }' "$d/rows.txt"
done
total=0; for arm in $arms; do total=$((total + $(calls "$out/$arm"))); done
echo "total calls: $total of at most $CAP_TOTAL"
