#!/bin/sh
# golden: every property worth keeping, checked in a scratch copy. Needs node and nothing else.
set -eu
# GOLDEN="core lean labs session organism body" picks areas (default all). With none picked, the six run at once, each in its own scratch copy.
if [ -z "${GOLDEN:-}" ]; then
  o=$(mktemp -d); s=0
  for a in core lean labs session organism body; do GOLDEN=$a sh "$0" > "$o/$a" 2>&1 & eval "p_$a=\$!"; done
  for a in core lean labs session organism body; do eval "wait \$p_$a" || { s=1; grep -q "^FAIL" "$o/$a" || echo "FAIL  area $a stopped before its end" >> "$o/$a"; }; cat "$o/$a"; done
  rm -rf "$o"; exit $s
fi
area() { case " $GOLDEN " in *" $1 "*) return 0;; esac; return 1; }
here=$(cd "$(dirname "$0")/.." && pwd); org=$here/organism; lab=$here/lab
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
T0=$(date +%s); ok() { echo "ok    $(( $(date +%s) - T0 ))s $1"; }
die() { echo "FAIL  $1"; exit 1; }
is() { [ "$2" = "$3" ] && ok "$1" || die "$1: got '$2', wanted '$3'"; }
copy() { mkdir -p "$2" && (cd "$1" && tar cf - --exclude .git --exclude .amorph --exclude .claude .) | (cd "$2" && tar xf -); }

copy "$org" "$tmp/w" && cd "$tmp/w"
mkdir "$tmp/nogit" && printf '#!/bin/sh\ntouch "%s/git-called"\nexit 99\n' "$tmp" > "$tmp/nogit/git" && chmod +x "$tmp/nogit/git"
PATH="$tmp/nogit:$PATH"
mkdir .amorph && echo '{"steps":50000,"deviceMs":2000}' > .amorph/limits.json

mkdir -p "$tmp/fh/.elan/bin" && cat > "$tmp/fh/.elan/bin/lake" <<'T'
#!/usr/bin/env node
let b = ''; const o = j => process.stdout.write(JSON.stringify(j) + '\n\n');
process.stdin.on('data', d => { b += d; let i; while ((i = b.indexOf('\n\n')) >= 0) { const c = b.slice(0, i); b = b.slice(i + 2); if (!c.trim()) continue; const s = JSON.parse(c).cmd, ls = s.split('\n');
  if (s.startsWith('import Amorph')) o({ env: 0 }); else if (s.includes('BAD')) o({ env: 1, messages: [{ severity: 'error', pos: { line: ls.findIndex(l => l.includes('BAD')) + 1, column: 3 }, data: 'fake' }] });
  else o({ env: 1, messages: ls.filter(l => l.startsWith('#eval')).map(() => ({ severity: 'info', pos: { line: 1, column: 0 }, data: 'true' })) }); } });
T
chmod +x "$tmp/fh/.elan/bin/lake"
if area core; then
is "a term evaluates" "$(./amorph run '(fib 20)')" "6765"
is "variable names do not change the bytecode" "$(./amorph run "(= (code '(fn (x) x)) (code '(fn (y) y)))")" "true"
is "emitted code runs" "$(./amorph run "(eval (read (show '(+ 1 2))))")" "3"
is "the committed tree is pinned" "$(./amorph run law/host-is-pinned)" "true"

# cached by trace, and the cache is disposable
fp=$(./amorph ls | tail -1)
first=$(./amorph show fib20 | grep '^value' | cut -c8-47)
./amorph show fib20 | grep -q '(cached)' && ok "second run comes from the cache" || die "no cache hit"
rm -rf .amorph/memo
is "cache deleted, same value" "$(./amorph show fib20 | grep '^value' | cut -c8-)" "$first  (computed)"
is "cache deleted, same fingerprint" "$(./amorph ls | tail -1)" "$fp"

# a step lands whole, and what it did not touch stays cached
./amorph step '(list (put "a.am" "1") (put "b.am" "(+ a 1)"))' >/dev/null 2>&1
is "a step can add terms that use each other" "$(./amorph run b)" "2"
./amorph show fib20 | grep -q '(cached)' && ok "fib20 untouched by it, still cached" || die "step spoiled fib20"
./amorph step '(put "kernel.ts" (replace (text "kernel.ts") "amorph run <name" "mutated: run <name"))' 2>&1 | grep -q 'refused: host-is-pinned' && ./amorph | grep -q '^amorph run' && ok "a term cannot rewrite the kernel" || die "kernel changed"
./amorph step '(put "codec/x.ts" "export default {}")' 2>&1 | grep -q 'refused: host-is-pinned' && [ ! -f codec/x.ts ] && ok "or add host code" || die "host code added"
echo "// touched" >> kernel.ts
./amorph step '(put "z.md" "1")' >/dev/null 2>&1 || true
[ -f z.md ] && die "a hand change was not refused"
./amorph pin >/dev/null 2>&1
./amorph step '(put "z.md" "1")' >/dev/null 2>&1
[ -f z.md ] && ok "a change by hand is refused until it is pinned" || die "pin did not take"

# content types: a codec from the world, and opaque content that is never decoded
echo '{"a":[1,2]}' | ./amorph put d.json >/dev/null 2>&1
is "json decodes through codec/json.ts" "$(./amorph run '(get "d.json")')" '(("a" (1 2)))'
./amorph step '(put "e.json" (list 1 (list 2 3)))' >/dev/null 2>&1
is "json encodes on put" "$(tr -d ' \n' < e.json)" '[1,[2,3]]'
head -c 300000 /dev/urandom > "$tmp/noise"
./amorph put n.bin < "$tmp/noise" >/dev/null 2>&1
./amorph run '(get "n.bin")' | cmp -s - "$tmp/noise" && ok "binary goes in and out intact" || die "binary differs"
./amorph step '(put "m.bin" (get "n.bin"))' >/dev/null 2>&1
cmp -s m.bin n.bin && ok "a handle copies content it never decoded" || die "copy differs"

# a model in the loop: a script wired to dev/neural stands in for whatever answers
n() { printf 'cat > "%s/prompt"; cat <<"T"\n%s\nT\n' "$tmp" "$1" > "$tmp/neural"; AMORPH_NEURAL="sh $tmp/neural" ./amorph step turn; }
last() { ./amorph run '(text (str "tmp/" (nth buffer (- (len buffer) 1)) ".am"))'; }
err() { cat dev/stderr; }
copy . "$tmp/snap"
n '(out "hello")' 2>/dev/null | grep -q '^hello$' && ok "a put to dev/stdout is output" || die "silent"
find . -mindepth 1 -maxdepth 1 ! -name .amorph -exec rm -rf {} + && copy "$tmp/snap" .
is "the same prompt is answered from the cache" "$(n '(out "something else")' 2>/dev/null)" "hello"
is "the output is a file in the tree" "$(cat dev/stdout)" "hello"
is "a reply that lands joins the buffer as itself" "$(last)" '(out "hello")'
grep -q 'tmp/' README.md && ok "the turn redrew the README" || die "README not redrawn"

# learned language: what fires is strengthened by reflex, and what is procedural shapes the schema
./amorph run use | grep -q '("out" 1)' && ok "a landed term strengthens the words it fired" || die "no strengthening"
is "a word is known before it is procedural" "$(./amorph run '(has procedural "out")')" "false"
n '{"terms":[{"op":"out","args":[{"s":"early"}]}]}' >/dev/null 2>&1
err | grep -q 'out is not procedural yet' && ok "a known word used as an op bounces until it is procedural" || die "early op landed"
is "a reply can be JSON, saying a known word by name" "$(n '{"terms":[{"name":"out","args":[{"s":"hi"}]}]}' 2>/dev/null)" "hi"
printf 'cat >/dev/null; cp "$AMORPH_SCHEMA" "%s/schema"; echo 1\n' "$tmp" > "$tmp/neural"
AMORPH_NEURAL="sh $tmp/neural" ./amorph step turn >/dev/null 2>&1
grep -q '"terms"' "$tmp/schema" && ! grep -q '"out"' "$tmp/schema" && ok "the schema reaches the device, without words not yet procedural" || die "schema"
grep -q '"pattern":"^\[^()\]\*\$"' "$tmp/schema" && ok "and a string in it cannot hold parentheses, so code is a tree" || die "schema pattern"
printf 'what is fib 10?\n\n(fib 10)\n' | ./amorph put dev/stdin >/dev/null 2>&1
n '1' >/dev/null 2>&1
grep -q "what is fib 10?" "$tmp/prompt" && die "input leaked into the prompt" || ok "input is not in the prompt, only its address"
grep -q "$(./amorph run '(hash "dev/stdin")')\" 26)" "$tmp/prompt" && ok "with how much is waiting" || die "no waiting count"
n '(absorb "dev/stdin")' >/dev/null 2>&1
is "reading dev/stdin empties it" "$(cat dev/stdin)" ""
n '2' >/dev/null 2>&1
grep -q '^"what is fib 10?"$' "$tmp/prompt" && ok "a term piped it into the buffer" || die "not absorbed"
echo "a secret" | ./amorph put dev/stdin >/dev/null 2>&1
n '3' >/dev/null 2>&1
grep -q "a secret" "$tmp/prompt" && die "an old absorb leaked new input" || ok "an absorb still in the buffer does not show the next input"
grep -q '^; = (reads dev/stdin)$' "$tmp/prompt" && ok "it is shown without a value" || die "no mask"
./amorph step '(put "dev/stdin" "")' >/dev/null 2>&1
site=$(./amorph run '(address (code (read "(fib 10)")))')
[ -f "tmp/$site.am" ] && ok "each chunk binds at the address of its bytecode" || die "chunk path"
grep -q '^(fib 10)$' "$tmp/prompt" && ok "a chunk that is a sound term is kept as that term" || die "term not kept"
grep -q '^; = (ok 55)$' "$tmp/prompt" && ok "and is shown with what it evaluates to now" || die "no present value"
is "an item is a name that evaluates" "$(./amorph run "tmp/$site")" "55"
n '(tool "clock.sh" "echo 42")' >/dev/null 2>&1
is "a tool runs outside and is reached through its path" "$(n '(list (put "dev/clock" "") (fn () (out (text "dev/clock"))))' 2>/dev/null)" "42"
n '(learn "bent" "(fn (x) (+ x 1)) x)")' >/dev/null 2>&1
err | grep -q '("unexpected )"))$' && ok "learn of unsound source fails with what sound says, and nothing else" || die "learn unsound"
[ -f bent.am ] && die "bent landed" || ok "and the word is not learned"
n '(learn "half" "(fn (x) (* x 0.5)))")' >/dev/null 2>&1
[ -f half.am ] && die "extra ) was evened" || ok "an extra ) is not evened"
n '(learn "double" "(fn (x) (* x 2))")' >/dev/null 2>&1
n '(double 21)' >/dev/null 2>&1
is "a word learned in one turn is spoken in the next" "$(./amorph run "$(last)")" "42"
n '(learn "triple" (quote (fn (x) (* x 3))))' >/dev/null 2>&1
is "learn takes a quoted term as the body" "$(./amorph run '(triple 2)')" "6"
n '{"terms":[{"name":"learn","args":[{"s":"quad"},{"op":"quote","args":[[{"ref":"fn"},[{"ref":"x"}],[{"ref":"*"},{"ref":"x"},4]]]}]}]}' >/dev/null 2>&1
is "a JSON reply carries a body as a quoted tree" "$(./amorph run '(quad 2)')" "8"

# fibres: the terms of one reply fly together and land or bounce on their own
is "one reply, two fibres: one lands" "$(n '(out "one")
(nope 1)' 2>/dev/null)" "one"
err | grep -q '(bounced "(nope 1)" ("unknown name: nope"))' && ok "and the other bounces to dev/stderr" || die "no bounce"
./amorph step '(put "count.am" "0")' >/dev/null 2>&1
n '(put "count.am" (+ count 1))
(put "count.am" (+ count 1))' >/dev/null 2>&1
is "a fibre whose reads changed under it flies again" "$(./amorph run count)" "2"
n '(fib 3)' >/dev/null 2>&1
grep -q '^(bounced ' "$tmp/prompt" && die "stale stderr in prompt" || ok "a turn where everything lands leaves dev/stderr empty"

# laws gate every change
is "a step that breaks a law is refused" "$(./amorph step '(put "window.am" "1")' 2>&1)" "refused: buffer-fits-window"
echo '(((' | ./amorph put junk.am 2>&1 | grep -q 'refused: terms-are-sound' && [ ! -f junk.am ] && ok "an unsound term cannot be written by anyone" || die "junk got in"
./amorph step '(put "law/buffer-fits-window.am" "true")' 2>&1 | grep -q 'is fixed' && ok "a law cannot be changed or removed" || die "law changed"
./amorph step '(put "law/count-is-a-number.am" "(= count (+ count 0))")' >/dev/null 2>&1
[ -f law/count-is-a-number.am ] && ok "a law can be added" || die "law not added"
n '(list (put "note.md" "x") (put "window.am" "0"))' >/dev/null 2>&1
[ -f note.md ] && die "law-breaking reply landed" || ok "a reply that would break a law leaves nothing"
err | grep -q 'buffer-fits-window' && ok "and the law is named on dev/stderr" || die "no stderr"

# a reply lands, or loops back
tree() { ./amorph ls | grep -v -e ' dev/' -e ' greptide/' -e ' stages.txt$' -e ' README.md$' -e '(fingerprint)'; }
tree > "$tmp/before"
n '(nope (fib 1 2)' >/dev/null 2>&1
a=$(./amorph run '(address "(nope (fib 1 2)")')
is "a reply that does not read bounces whole, as one node with the address of the reply" "$(tail -n +2 dev/stderr)" "(malformed #$a \"missing )\")"
tree | cmp -s - "$tmp/before" && ok "and changes nothing else in the tree" || die "malformed reply changed the tree"
[ "$(wc -l < dev/stderr)" = 2 ] && ok "one entry after the streak line" || die "more than one entry"
e0=$(./amorph run greptide/energy); n '(a (b (c' >/dev/null 2>&1; e1=$(./amorph run greptide/energy)
[ "$(awk "BEGIN{print $e0 - $e1}")" = 3 ] && ok "and it costs a node for each ( it holds" || die "malformed cost: $e0 $e1"
n '(a) (b' >/dev/null 2>&1
grep -c '^(malformed #' dev/stderr | grep -q '^1$' && ok "a reply of several terms with one unread is still one node" || die "malformed split"
n '(fib 1 2)' >/dev/null 2>&1
err | grep -q 'fib takes 1, was given 2' && ok "so does one that is unsound" || die "unsound"
n '(fib 3)' >/dev/null 2>&1
grep -q '^(bounced "(fib 1 2)" ("fib takes 1, was given 2"))' "$tmp/prompt" && ok "the next prompt shows what bounced, and why" || die "no loopback"
is "a missed expectation writes nothing" "$(n '(expect (quote (= (double 2) 5)) (out "five"))' 2>/dev/null)" ""
err | grep -q 'expected (= (double 2) 5)' && ok "and the claim is on dev/stderr" || die "expectation"
is "a met expectation lands" "$(n '(expect (quote (= (double 2) 4)) (out "four"))' 2>/dev/null)" "four"
n '(learn "spin" "(fn (x) (spin (+ x 1)))")' >/dev/null 2>&1
n '(spin 0)' >/dev/null 2>&1
err | grep -q 'evaluation limit reached' && ok "a reply that never ends is cut off at a fixed count and bounces" || die "no cutoff"
n '(tool "slow.sh" "sleep 5")' >/dev/null 2>&1
n '(put "dev/slow" "")' >/dev/null 2>&1
err | grep -q 'timed out' && ok "a device that does not answer in time bounces" || die "no timeout"

# working memory is a ring, the prompt is code, the wiring is not in the world
is "the buffer is a ring" "$(./amorph run '(len buffer)')" "$(./amorph run window)"
is "tmp holds exactly the terms in the ring, one file per distinct term" "$(ls tmp | wc -l | tr -d ' ')" "$(./amorph run buffer | tr -d '()"' | tr ' ' '\n' | sort -u | wc -l | tr -d ' ')"
grep -q "; turn.am" "$tmp/prompt" && ! grep -qi "you are" "$tmp/prompt" && ok "the prompt is the tree's own source, with no prose" || die "prose in prompt"
grep -rq "$tmp" . --exclude-dir=.amorph && die "the tree mentions its wiring" || ok "nothing in the tree says what answers"
# tasks: a claim that is not yet true, a reward when it becomes true, and a law after
mkdir -p task && echo "(= (twice 4) 8)" > task/twice.claim
n '4' >/dev/null 2>&1
grep -q '^; task/twice.claim$' "$tmp/prompt" && ok "an open task is in the prompt" || die "task not shown"
strength() { ./amorph run "(nth (head (filter (fn (e) (= (head e) \"$1\")) use)) 1)"; }
before=$(strength learn)
n '(learn "twice" "(fn (x) (* x 2))")' >/dev/null 2>&1
[ ! -f task/twice.claim ] && [ -f law/twice.am ] && ok "a reply that makes the claim true turns the task into a law" || die "task not solved"
[ "$(strength twice)" -gt 1 ] && [ $(( $(strength learn) - before )) -eq 1 ] && ok "the reward goes to the words the claim reads, not the one that wrote them" || die "reward misplaced"
n '(put "twice.am" "(fn (x) x)")' >/dev/null 2>&1
err | grep -q '("twice")' && ok "and what was solved cannot be undone" || die "solved task was broken"
n '(learn "twice" "(fn (x) (+ (* x 1) (* x 1)))")' >/dev/null 2>&1
err | grep -q 'larger' && ok "a word a law holds cannot be replaced by a larger one" || die "bloat landed"
n '(learn "twice" "(fn (x) (+ x x))")' >/dev/null 2>&1
grep -q '(+ x x)' twice.am && ok "but one no larger can" || die "same-size replacement refused"

# greptides: levels the tree feels, written by reflex; they shape attention and forgetting
gt() { ./amorph run "greptide/$1"; }
up() { awk "BEGIN{exit !($1 > $2)}"; }
n '(fib 3)' >/dev/null 2>&1; mood0=$(./amorph run mood); f0=$(gt frustration)
n '(nope 1)' >/dev/null 2>&1; n '(nope 2)' >/dev/null 2>&1
up "$(gt frustration)" "$f0" && ok "a bounce streak raises greptide/frustration" || die "frustration did not rise"
[ "$(./amorph run mood)" != "$mood0" ] && ok "and mood changes with it" || die "mood unchanged"
n '(put "greptide/energy.am" "0")' >/dev/null 2>&1
err | grep -q 'greptides are felt, not written' && [ "$(gt energy)" != "0" ] && ok "a reply that puts to greptide/ bounces" || die "greptide written by a reply"
n '(learn "dbl" "(fn (x) (* x 2))")' >/dev/null 2>&1
e0=$(gt energy); n '((fn (x) (* x 2)) 21)' >/dev/null 2>&1; e1=$(gt energy)
s0=$(./amorph run '(view/strength "dbl.am")'); n '(dbl 21)' >/dev/null 2>&1; e2=$(gt energy); s1=$(./amorph run '(view/strength "dbl.am")')
up "$(awk "BEGIN{print $e0 - $e1}")" "$(awk "BEGIN{print $e1 - $e2}")" && ok "a term that calls a learned word costs less energy than the same term spelled out" || die "no saving: $e0 $e1 $e2"
up "$s1" "$s0" && ok "and the learned word gains strength from the nodes it saved" || die "no reward for saving"
printf '(= (solo 3) 5)\n' > task/solo.claim
printf '; solo: a word the claim reads.\n(fn (x) (+ x 1))\n' > solo.am
printf '; idle: learned.\n(fn (x) x)\n' > idle.am
printf '; held: learned.\n(fn (x) x)\n' > held.am
printf '; law: a task that was solved, and stays solved.\n(= (held 2) 2)\n' > law/held-law.am
n '(fib 3)' >/dev/null 2>&1
grep -q '^; solo.am$' "$tmp/prompt" && ! grep -q '^; idle.am$' "$tmp/prompt" && ok "with a task open the prompt shows a word its claim reads and omits an unrelated one" || die "attention"
[ ! -f idle.am ] && ok "an unused learned word is forgotten" || die "idle kept"
[ -f held.am ] && ok "and one a law holds is not" || die "held forgotten"
[ -f turn.am ] && [ -f feel.am ] && [ -f forget.am ] && ok "innate words stay" || die "innate forgotten"
rm -f task/solo.claim solo.am held.am law/held-law.am

# the tree draws itself from its own code
./amorph run "(view/portrait 'plain)" | head -1 | grep -q ' nodes' && ok "the tree draws itself as one body, from its bytecode" || die "no portrait"
./amorph run "(view/stages 'plain 3)" | grep -q '^stage 1 ' && ok "and keeps a stage for every turn" || die "no stages"

# search: a task falls to enumeration before any model is asked, and lands through the same path
echo "(all (fn (c) (= (total (head c)) (nth c 1))) '(((1 2 3) 6) (() 0) ((10) 10) ((-1 1) 0)))" > task/total.claim
is "search finds a word for a task, with no model" "$(AMORPH_NEURAL=false ./amorph search task/total.claim 2>/dev/null | cut -f1,4)" "found	total"
[ ! -f task/total.claim ] && [ -f law/total.am ] && ok "and it lands as a solve does: the task is a law" || die "search did not land"
is "a claim with no word missing is skipped, not searched" "$(printf '(= (total (list 1)) 1)\n' > task/odd.claim; ./amorph search task/odd.claim 2>/dev/null | cut -f1)" "skip"
rm -f task/odd.claim
is "a word that has fired enough is procedural" "$(./amorph run '(has procedural "out")')" "true"
./amorph run schema | grep -q '"out"' && ok "and is in the schema" || die "not in schema"
is "and can be said as an op" "$(n '{"terms":[{"op":"out","args":[{"s":"now"}]}]}' 2>/dev/null)" "now"
printf 'cat >/dev/null; echo "(out (fib 10))"\n' > "$tmp/neural"
is "send is input, then turns until there is output" "$(AMORPH_NEURAL="sh $tmp/neural" ./amorph send what is fib 10 2>/dev/null)" "55"
# the maze: pure terms, every wall decided where it is looked at
m1=$(./amorph run '(map (fn (x) (map (fn (y) (look (maze "golden" 6) (list x y))) (list 0 1 2 3 4 5))) (list 0 1 2 3 4 5))'); rm -rf .amorph/memo
[ "$(./amorph run '(map (fn (x) (map (fn (y) (look (maze "golden" 6) (list x y))) (list 0 1 2 3 4 5))) (list 0 1 2 3 4 5))')" = "$m1" ] && [ "$m1" != "$(./amorph run '(map (fn (x) (map (fn (y) (look (maze "other" 6) (list x y))) (list 0 1 2 3 4 5))) (list 0 1 2 3 4 5))')" ] && ok "a maze is the same for the same seed, and another for another" || die "maze not deterministic"
cp maze/walk.claim task/walk.claim
printf '; walk: learned.\n(fn (start goal see) (list start goal))\n' > walk.am
is "a walk that jumps to the goal does not make the claim true" "$(./amorph run '(head (trace (text "task/walk.claim")))')" "(ok false)"
printf '; walk: learned.\n(fn (start goal see) (look (maze "x" 3) start))\n' > walk.am
is "nor does one that reads the maze" "$(./amorph run '(head (trace (text "task/walk.claim")))')" "(ok false)"
printf '; wall: a right hand on the wall.\n(fn (pos d goal see path)\n (if (= pos goal) path\n  (let (open (see pos))\n   (let (nd (head (filter (fn (t) (has open t)) (list (nth (list 1 2 3 0) d) d (nth (list 3 0 1 2) d) (nth (list 2 3 0 1) d)))))\n    (let (np (list (+ (head pos) (nth (list 0 1 0 -1) nd)) (+ (nth pos 1) (nth (list 1 0 -1 0) nd))))\n     (wall np nd goal see (cons np path)))))))\n' > wall.am
printf '; walk: learned.\n(fn (start goal see) (fold (fn (a x) (cons x a)) (list) (wall start 0 goal see (list start))))\n' > walk.am
is "a hand-written wall-follower makes the claim true" "$(./amorph run '(head (trace (text "task/walk.claim")))')" "(ok true)"
is "a braid has loops: its shortest path is shorter than the perfect maze's of the same seed" "$(./amorph run '(< (maze/far (braid "b" 5)) (maze/far (maze "b" 5)))')" "true"
cp maze/route.claim task/route.claim
printf '; route: learned.\n(fn (start goal see) (walk start goal see))\n' > route.am
[ "$(./amorph run '(head (trace (text "task/route.claim")))')" != "(ok true)" ] && ok "a wall-follower is not a shortest route (in a braid it may never arrive)" || die "wall-follower passed route"
printf '; bfs: learned.\n(fn (front seen goal see)\n (let (done (filter (fn (p) (= (head p) goal)) front))\n  (if (< 0 (len done)) (head done)\n   (let (next (fold (fn (a p) (fold (fn (b q) (if (< 1 (len (split (head b) (str "|" (show q) "|")))) b (list (str (head b) (show q) "|") (cons (cons q p) (nth b 1)))))\n                                   a (map (fn (d) (list (+ (head (head p)) (nth (list 0 1 0 -1) d)) (+ (nth (head p) 1) (nth (list 1 0 -1 0) d)))) (see (head p)))))\n                    (list seen (list)) front))\n    (bfs (nth next 1) (head next) goal see)))))\n' > bfs.am
printf '; route: learned.\n(fn (start goal see) (fold (fn (a x) (cons x a)) (list) (bfs (list (list start)) (str "|" (show start) "|") goal see)))\n' > route.am
is "a breadth-first route is" "$(./amorph run '(head (trace (text "task/route.claim")))')" "(ok true)"
cp maze/steps.claim task/steps.claim
printf '; steps: learned.\n(fn (start goal see) (+ 0 0))\n' > steps.am
[ "$(./amorph run '(head (trace (text "task/steps.claim")))')" != "(ok true)" ] && ok "a steps that always says 0 is not the shortest count" || die "zero passed steps"
printf '; steps: learned.\n(fn (start goal see) (- (len (route start goal see)) 1))\n' > steps.am
is "a steps that counts a breadth-first route is" "$(./amorph run '(head (trace (text "task/steps.claim")))')" "(ok true)"
rm -f task/steps.claim steps.am
rm -f task/route.claim route.am bfs.am
rm -f task/walk.claim walk.am wall.am
echo '{"steps":50000,"neuralPerDay":0}' > .amorph/limits.json
n '(out "capped")' 2>&1 | grep -q 'daily call limit reached' && ok "past the daily cap the model is not called" || die "daily cap"
fi
# lean: dev/lean sends a command to one Lean REPL. Needs the toolchain; the scratch copy uses the project beside tests/golden.sh.
if area lean && [ -x "$HOME/.elan/bin/lake" ] && [ -d "$org/lean/.lake" ]; then
  # lake itself calls git, so the lean device runs with the real one.
  export AMORPH_LEAN_DIR="$org/lean"
  lean() { PATH="${PATH#$tmp/nogit:}" ./amorph step "(put \"dev/lean\" \"$1\")" >"$tmp/lean.out" 2>&1 || cat "$tmp/lean.out" >&2; cat dev/lean; }
  lean 'def double (n : Nat) : Nat := n + n\n#eval double 21' | grep -q '"data": "42"' && ok "a total def runs through dev/lean" || die "lean eval"
  lean 'def bad : Nat := \"x\"' | tr -d ' \n' | grep -q '"severity":"error".*"pos":{"line":1' && ok "a Lean error comes back with its position" || die "lean error"
  lean 'partial def loop (n : Nat) : Nat := loop n' | grep -q 'refused: partial' && ok "a partial def is refused before the REPL" || die "partial allowed"
  bfs='def bw : Nat → List Amorph.Maze.Pos → List (List Amorph.Maze.Pos) → Amorph.Maze.Pos → (Amorph.Maze.Pos → List Nat) → List Amorph.Maze.Pos\n| 0, _, _, _, _ => []\n| f+1, seen, front, g, see => match front.find? (fun p => p.head? == some g) with\n  | some p => p.reverse\n  | none => let r := front.foldl (fun (a : List Amorph.Maze.Pos × List (List Amorph.Maze.Pos)) p => match p with\n      | [] => a\n      | c::_ => (see c).foldl (fun a d => let q := Amorph.Maze.step c d; if a.1.contains q then a else (q::a.1, (q::p)::a.2)) a) (seen, [])\n    bw f r.1 r.2 g see\ndef bfs : Amorph.Tasks.Walker := fun s g see => bw 50 [s] [[s]] g see\n'
  n=$(ls .amorph/lean | wc -l)
  lean 'def double (n : Nat) : Nat := n + n\n#eval double 21' | grep -q '"data": "42"' && [ "$(ls .amorph/lean | wc -l)" = "$n" ] && ok "the same command is answered from the cache" || die "lean cache"
  # mazes in Lean: Amorph.Maze and Amorph.Tasks, through the same device
  t0=$(date +%s.%N)
  lean 'open Amorph.Maze in\n#eval let a : Maze := {seed := \"a\", size := 6}\n(List.range 6).all (fun x => (List.range 6).all fun y => look a (x, y) == look {seed := \"a\", size := 6} (x, y))' | grep -q '"data": "true"' && ok "the same seed gives the same look across the grid" || die "lean look same"
  lean 'open Amorph.Maze in\n#eval (List.range 6).any (fun x => (List.range 6).any fun y => look {seed := \"a\", size := 6} (x, y) != look {seed := \"b\", size := 6} (x, y))' | grep -q '"data": "true"' && ok "another seed gives another maze" || die "lean look differs"
  lean 'open Amorph.Maze in\n#eval far {seed := \"s0\", size := 6, loops := true} < far {seed := \"s0\", size := 6}' | grep -q '"data": "true"' && ok "a braid is shorter than the perfect maze for seed s0" || die "lean braid far"
  lean "$bfs"'#eval Amorph.Tasks.routeClaim bfs \"golden\"' | grep -q '"data": "true"' && ok "a hand-written breadth first walker makes routeClaim true" || die "lean route bfs"
  lean '#eval Amorph.Tasks.walkClaim (fun s g _ => [s, g]) \"golden\"' | grep -q '"data": "false"' && ok "a walker that jumps to the goal fails walkClaim" || die "lean walk jump"
  lean "$bfs"'#eval Amorph.Tasks.stepsClaim (fun s g see => (bfs s g see).length - 1) \"golden\"' | grep -q '"data": "true"' && ok "a stepsClaim with the walker's own length is true" || die "lean steps bfs"
  lean '#eval Amorph.Tasks.stepsClaim (fun _ _ _ => 0) \"golden\"' | grep -q '"data": "false"' && ok "a constant 0 fails stepsClaim" || die "lean steps zero"
  # stale memory: a fact kept as a Bool over the observation log is reported broken when a later observation contradicts it
  lean 'open Amorph.World\n#eval brokenLine [broke (fun seen => decide (writable seen \"/data/x\" = true)) 1 (run [(0, .write \"/data/a\"), (1, .write \"/data/b\")]).1, broke (fun seen => decide (quota \"/home\" = 3)) 0 (run [(0, .write \"/data/a\")]).1]' | grep -q '"data": "\\"2,-\\""' && ok "a fact the log contradicts is reported broken, at the observation that broke it" || die "stale fact"
  echo "lean maze checks took $(echo "$(date +%s.%N) - $t0" | bc)s" >&2
  # cognitions: a Lean task is open, a stand-in model answers with a Lean body, and act checks it through dev/lean
  echo '{"steps":50000}' > .amorph/limits.json; : > dev/stderr; mkdir -p task
  nl() { printf 'cat > "%s/prompt"; cat <<"T"\n%s\nT\n' "$tmp" "$1" > "$tmp/neural"; PATH="${PATH#$tmp/nogit:}" AMORPH_NEURAL="sh $tmp/neural" ./amorph step turn >"$tmp/lean.out" 2>&1 || cat "$tmp/lean.out" >&2; }
  bfsbody='fun s g see => go 50 [s] [[s]] g see\nwhere\n  go : Nat → List Amorph.Maze.Pos → List (List Amorph.Maze.Pos) → Amorph.Maze.Pos → (Amorph.Maze.Pos → List Nat) → List Amorph.Maze.Pos\n  | 0, _, _, _, _ => []\n  | f+1, seen, front, g, see =>\n    match front.find? (fun p => p.head? == some g) with\n    | some p => p.reverse\n    | none =>\n      let r := front.foldl (fun (a : List Amorph.Maze.Pos × List (List Amorph.Maze.Pos)) p => match p with\n        | [] => a\n        | c::_ => (see c).foldl (fun a d => let q := Amorph.Maze.step c d; if a.1.contains q then a else (q::a.1, (q::p)::a.2)) a) (seen, [])\n      go f r.1 r.2 g see'
  cp maze/route.lean.claim task/
  nl 'fun s g see => "x"'
  grep -q 'abbrev Walker' "$tmp/prompt" && grep -q 'cognition route : Amorph.Tasks.Walker' "$tmp/prompt" && ! grep -q 'def carve' "$tmp/prompt" && ok "the prompt of a Lean task shows the cognition, the Walker type and look, not the whole maze file" || die "lean prompt"
  grep -q '(bounced lean "1:15 Type mismatch' dev/stderr && [ -f task/route.lean.claim ] && ok "a reply with a type error bounces with Lean's message and position, and the task stays" || die "lean type error"
  nl 'fun s g _ => [s, g]'
  grep -q 'the claim is false' dev/stderr && [ -f task/route.lean.claim ] && ok "a reply that elaborates but fails the claim bounces as false" || die "lean false claim"
  nl "$(printf "$bfsbody")"
  [ ! -f task/route.lean.claim ] && [ -f lean/Amorph/Words/Route.lean ] && [ -f law/route.lean.claim ] && ok "a breadth first body solves route: the task is gone, Words/Route.lean and the law exist" || die "lean route solve"
  # the stamp: lean/checked says the words are the ones leanact checked, and the law holds
  [ -f lean/checked ] && is "after a solve the stamp is the address of the words and claims" "$(./amorph run '(= (text "lean/checked") (address leansealed))')" "true" && is "and the law holds" "$(./amorph run law/lean-words-checked)" "true"
  head -1 lean/Amorph/Words/Route.lean | grep -Eq '^-- 0 [0-9a-f]{40}$' && ok "a word's header keeps the address of the reply that made it" || die "lean header"
  cp maze/steps.lean.claim task/
  nl 'fun s g see => (route s g see).length - 1'
  grep -q 'def route : Amorph.Tasks.Walker' "$tmp/prompt" && grep -A1 'def route : Amorph.Tasks.Walker' "$tmp/prompt" | tail -1 | grep -q '^  -- a ' && ! grep -q 'go 50' "$tmp/prompt" && [ ! -f task/steps.lean.claim ] && [ -f lean/Amorph/Words/Steps.lean ] && ok "steps calls the learned route: the prompt showed its signature and description and not its body, and the task is solved" || die "lean steps reuse"
  # the gate: a word replaced by hand is refused, and the file stays
  sum=$(sha1sum lean/Amorph/Words/Route.lean)
  ./amorph step '(put "lean/Amorph/Words/Route.lean" "junk")' 2>&1 | grep -q 'refused: lean-words-checked' && [ "$(sha1sum lean/Amorph/Words/Route.lean)" = "$sum" ] && ok "a word put straight to its file is refused by the gate and the file is unchanged" || die "lean word replaced"
  # a later reply that redefines an earlier word is bounced, and nothing changes
  cp maze/route.lean.claim task/; : > dev/stderr
  nl 'fun s g _ => [s, g]'
  grep -q 'bounced lean' dev/stderr && [ -f task/route.lean.claim ] && [ "$(sha1sum lean/Amorph/Words/Route.lean)" = "$sum" ] && ok "a reply that redefines an earlier word is bounced and the word stays" || die "lean redefine"
  rm -f task/route.lean.claim; : > dev/stderr
  # a law that no longer holds blocks a new word: route's claim made false by hand (and restamped), then neighbours is offered
  cp law/route.lean.claim "$tmp/route.claim"; sed 's/^claim .*/claim Amorph.Tasks.routeClaim (fun s g _ => [s, g])/' "$tmp/route.claim" > law/route.lean.claim
  ./amorph step '(put "lean/checked" (fn () (address leansealed)))' >/dev/null 2>&1
  cp maze/neighbours.lean.claim task/
  nl 'fun p see => (see p).map (step p)'
  grep -q 'breaks law/route.lean.claim' dev/stderr && [ -f task/neighbours.lean.claim ] && [ ! -f lean/Amorph/Words/Neighbours.lean ] && ok "a new word is bounced when an older law no longer holds, and nothing is written" || die "lean breaks law"
  cp "$tmp/route.claim" law/route.lean.claim; ./amorph step '(put "lean/checked" (fn () (address leansealed)))' >/dev/null 2>&1
  nl 'fun p see => (see p).map (step p)'
  [ ! -f task/neighbours.lean.claim ] && [ -f lean/Amorph/Words/Neighbours.lean ] && ok "and with the law restored it is accepted, the older claims checked with it" || die "lean accepted after restore"
  rm -f lean/Amorph/Words/Neighbours.lean law/neighbours.lean.claim; ./amorph step '(put "lean/checked" (fn () (address leansealed)))' >/dev/null 2>&1; : > dev/stderr
  # learned words go ahead of a command in the order they were learned, not by name: route may call a walk learned before it
  rm -f lean/Amorph/Words/*.lean law/route.lean.claim law/steps.lean.claim lean/checked; : > dev/stderr
  cp maze/walk.lean.claim task/; nl "$(printf "$bfsbody")"
  cp maze/route.lean.claim task/; nl 'Amorph.Words.walk'
  cp maze/steps.lean.claim task/; nl 'fun s g see => (route s g see).length - 1'
  [ ! -f task/route.lean.claim ] && [ ! -f task/steps.lean.claim ] && [ "$(head -1 lean/Amorph/Words/Walk.lean | cut -d' ' -f1-2)" = "-- 0" ] && ok "a word learned later is checked after the words it calls, though its name sorts first" || die "lean word order"
  # the curriculum: a claim over held-out mazes accepts a reference solution and rejects a wrong one
  lean 'def nb : Amorph.Maze.Pos → (Amorph.Maze.Pos → List Nat) → List Amorph.Maze.Pos := fun p see => (see p).map (Amorph.Maze.step p)\n#eval Amorph.Curriculum.neighboursClaim nb \"golden\"' | grep -q '"data": "true"' && ok "a curriculum claim accepts its reference solution" || die "curriculum accept"
  lean '#eval Amorph.Curriculum.neighboursClaim (fun _ _ => []) \"golden\"' | grep -q '"data": "false"' && ok "and rejects a wrong answer" || die "curriculum reject"
  lean '#eval Amorph.Curriculum.distClaim (fun _ _ _ => some 0) \"golden\"' | grep -q '"data": "false"' && ok "a constant distance fails distClaim" || die "curriculum dist"
  # the library: with dev/library off a word is still written but no later command or prompt carries it
  rm -f lean/Amorph/Words/*.lean law/*.lean.claim lean/checked; : > dev/stderr; echo off > dev/library
  cp maze/neighbours.lean.claim task/; nl 'fun p see => (see p).map (step p)'
  [ ! -f task/neighbours.lean.claim ] && [ -f lean/Amorph/Words/Neighbours.lean ] && ok "with the library off a task still closes and its word is written" || die "off solve"
  cp maze/reachable.lean.claim task/; nl 'fun s see => neighbours s see'
  ! grep -q 'def neighbours' "$tmp/prompt" && ! grep -q 'words already learned' "$tmp/prompt" && grep -q 'Unknown identifier' dev/stderr && ok "with the library off the next prompt and command do not carry the earlier word" || die "off library leaks"
  echo on > dev/library; : > dev/stderr
  nl 'fun s see => neighbours s see'
  grep -q 'def neighbours' "$tmp/prompt" && ! grep -q 'Unknown identifier' dev/stderr && ok "with the library on the same word is shown and found" || die "on library"
  rm -f task/reachable.lean.claim lean/Amorph/Words/*.lean law/*.lean.claim lean/checked; : > dev/stderr
fi
if area labs && [ -x "$HOME/.elan/bin/lake" ] && [ -d "$org/lean/.lake" ]; then
  export AMORPH_LEAN_DIR="$org/lean"
  echo '{"steps":50000}' > .amorph/limits.json  # a cold REPL takes longer than the device limit
  bfsbody='fun s g see => go 50 [s] [[s]] g see\nwhere\n  go : Nat → List Amorph.Maze.Pos → List (List Amorph.Maze.Pos) → Amorph.Maze.Pos → (Amorph.Maze.Pos → List Nat) → List Amorph.Maze.Pos\n  | 0, _, _, _, _ => []\n  | f+1, seen, front, g, see =>\n    match front.find? (fun p => p.head? == some g) with\n    | some p => p.reverse\n    | none =>\n      let r := front.foldl (fun (a : List Amorph.Maze.Pos × List (List Amorph.Maze.Pos)) p => match p with\n        | [] => a\n        | c::_ => (see c).foldl (fun a d => let q := Amorph.Maze.step c d; if a.1.contains q then a else (q::a.1, (q::p)::a.2)) a) (seen, [])\n      go f r.1 r.2 g see'
  # the plain baseline: no tree, no library; a stand-in answers, the reply is checked as leanact checks it, and a retry sends the last error
  printf "$bfsbody" > "$tmp/bfs.txt"; echo 'fun s g see => "x"' > "$tmp/bad.txt"
  bl() { PATH="${PATH#$tmp/nogit:}" MAZE_NEURAL="cat > $tmp/seen; cat $1" sh "$lab/baseline/run.sh" "$2" 2 route.lean >/dev/null 2>&1 || true; tail -1 "$2/baseline.tsv" | cut -f1-3; }
  is "the baseline solves route in one try from a correct reply" "$(bl "$tmp/bfs.txt" "$tmp/bl1")" "$(printf 'route.lean\tyes\t1')"
  is "and with a reply that is a type error it stops after the tries and records unsolved" "$(bl "$tmp/bad.txt" "$tmp/bl2")" "$(printf 'route.lean\tno\t2')"
  grep -q 'the last reply did not land: 1:15 Type mismatch' "$tmp/seen" && ! grep -q 'words already learned' "$tmp/seen" && [ ! -e "$tmp/bl2/lean/Amorph/Words/Route.lean" ] && ok "the retry carries the last error only, and the baseline learns no word" || die "baseline retry"
  # the study (lab/study/run.sh): 26 tasks with a reference each; every claim accepts its reference and rejects a trivial wrong answer, in one REPL command
  n=$(grep -l '^claim Amorph.Study\.' maze/*.lean.claim | wc -l | tr -d ' ')
  bad=0; for f in $(grep -l '^claim Amorph.Study\.' maze/*.lean.claim); do b=$(basename "$f" .lean.claim); grep -q "^cognition $b : " "$f" && grep -q "^claim Amorph.Study.${b}Claim $b\$" "$f" && grep -q "^def ${b}Claim " lean/Amorph/Study.lean && [ ! -e "$b.am" ] || bad=1; done
  [ "$n" = 26 ] && [ $bad = 0 ] && ok "26 study tasks, each a cognition and a claim defined in Study.lean, none named like a word of the tree" || die "study task files"
  ! grep -q 'Amorph.StudyRef\|StudyRef' lean/Amorph.lean && ok "the references are not imported by Amorph.lean" || die "study refs imported"
  sed 1d lean/Amorph/StudyRef.lean > study-ref.txt
  PATH="${PATH#$tmp/nogit:}" ./amorph step '(put "dev/lean" (str (text "study-ref.txt") "#eval ((Amorph.StudyRef.verdicts \"golden\").filter (fun v => !v.2)).map (·.1)\n#eval (Amorph.StudyRef.verdicts \"golden\").length\n"))' >"$tmp/lean.out" 2>&1 || cat "$tmp/lean.out" >&2
  grep -q '"data": "\[\]"' dev/lean && grep -q '"data": "26"' dev/lean && ! grep -q '"severity": "error"' dev/lean && ok "every study claim accepts its reference and rejects a constant or trivial answer" || { cat dev/lean >&2; die "study references"; }
  # lab/maze/run.sh MAZE_WORDS: a library grown in one run is the starting library of another
  printf "$bfsbody" > "$tmp/bfs.txt"; echo 'Amorph.Words.walk' > "$tmp/useword.txt"
  mz() { PATH="${PATH#$tmp/nogit:}" MAZE_NEURAL="cat >/dev/null; cat $1" MAZE_WORDS="${4:-}" sh "$lab/maze/run.sh" "$2" 1000 "$3" >/dev/null 2>&1 || true; sed -n 2p "$2/summary.tsv" | cut -f1-2; }
  is "a stand-in grows the word walk" "$(mz "$tmp/bfs.txt" "$tmp/mw1" walk.lean)" "$(printf 'walk.lean\tyes')"
  mkdir -p "$tmp/frozen/lean/Amorph/Words" "$tmp/frozen/law" && cp "$tmp/mw1/lean/Amorph/Words/Walk.lean" "$tmp/frozen/lean/Amorph/Words/" && cp "$tmp/mw1/law/walk.lean.claim" "$tmp/frozen/law/" && cp "$tmp/mw1/lean/checked" "$tmp/frozen/lean/checked"
  is "without MAZE_WORDS a reply that calls walk finds no such word" "$(mz "$tmp/useword.txt" "$tmp/mw2" route.lean)" "$(printf 'route.lean\tno')"
  is "with MAZE_WORDS=<the frozen library> the same reply calls it and the task is solved" "$(mz "$tmp/useword.txt" "$tmp/mw3" route.lean "$tmp/frozen")" "$(printf 'route.lean\tyes')"
  [ -f "$tmp/mw3/lean/Amorph/Words/Walk.lean" ] && [ "$(cd "$tmp/mw3" && ./amorph run law/lean-words-checked 2>/dev/null)" = true ] && ok "and the frozen words, laws and stamp were in the copy before the first task" || die "maze words copy"
  # lab/study/run.sh: refuses without a stand-in or STUDY_GO; with a stand-in that answers a type error it finishes, all unsolved, and calls no model
  mkdir -p "$tmp/noclaude" && printf '#!/bin/sh\ntouch "%s/claude-called"\nexit 1\n' "$tmp" > "$tmp/noclaude/claude" && chmod +x "$tmp/noclaude/claude"
  printf 'cat >/dev/null; echo %s\n' "'fun s g see => \"x\"'" > "$tmp/tyerr.sh"
  env -u STUDY_GO -u MAZE_NEURAL sh "$lab/study/run.sh" "$tmp/st0" >"$tmp/st0.out" 2>&1 && die "lab/study/run.sh ran with neither STUDY_GO nor a stand-in" || { grep -q refused "$tmp/st0.out" && [ ! -e "$tmp/st0" ] && ok "lab/study/run.sh refuses without STUDY_GO=1 or a stand-in, and makes nothing" || die "study refusal"; }
  PATH="$tmp/noclaude:${PATH#$tmp/nogit:}" STUDY_JOBS=1 STUDY_GROW_N=2 STUDY_TEST_N=1 MAZE_COLD=1 MAZE_NEURAL="sh $tmp/tyerr.sh" sh "$lab/study/run.sh" "$tmp/st1" >"$tmp/st1.out" 2>&1 || cat "$tmp/st1.out" >&2
  is "a stand-in that answers a type error: study.tsv has a row per arm, none solved" "$(tail -n +2 "$tmp/st1/study.tsv" | cut -f1-3 | tr '\t\n' ' ')" "evolved errand no fresh errand no baseline errand no "
  PATH="$tmp/noclaude:${PATH#$tmp/nogit:}" STUDY_JOBS=3 STUDY_GROW_N=2 STUDY_TEST_N=1 MAZE_COLD=1 MAZE_NEURAL="sh $tmp/tyerr.sh" sh "$lab/study/run.sh" "$tmp/st2" >"$tmp/st2.out" 2>&1 || cat "$tmp/st2.out" >&2
  is "with STUDY_JOBS=3 the test cells run in parallel and study.tsv has the same rows as the sequential run (seconds aside)" "$(cut -f1-4,6 "$tmp/st2/study.tsv")" "$(cut -f1-4,6 "$tmp/st1/study.tsv")"
  [ ! -e "$tmp/claude-called" ] && grep -q '^total calls: ' "$tmp/st1.out" && grep -q "^total calls: " "$tmp/st2.out" && ok "lab/study/run.sh finished and no real model was called" || die "study stand-in"
  # the frontier (lab/frontier/run.sh): 8 harder tasks, Frontier.lean imported by Amorph.lean, FrontierRef.lean (two references each, and wrong answers) not
  n=$(grep -l '^claim Amorph.Frontier\.' maze/*.lean.claim | wc -l | tr -d ' ')
  bad=0; for f in $(grep -l '^claim Amorph.Frontier\.' maze/*.lean.claim); do b=$(basename "$f" .lean.claim); grep -q "^cognition $b : " "$f" && grep -q "^claim Amorph.Frontier.${b}Claim $b\$" "$f" && grep -q "^def ${b}Claim " lean/Amorph/Frontier.lean && [ ! -e "$b.am" ] || bad=1; done
  [ "$n" = 8 ] && [ $bad = 0 ] && grep -q '^import Amorph.Frontier$' lean/Amorph.lean && ! grep -q 'FrontierRef' lean/Amorph.lean && ok "8 frontier tasks, each a cognition and a claim defined in Frontier.lean, none named like a word; the references are not imported by Amorph.lean" || die "frontier task files"
  sed '/^import/d' lean/Amorph/StudyRef.lean lean/Amorph/FrontierRef.lean > frontier-ref.txt
  bad=""; for i in 0 1 2 3 4 5 6 7; do
    PATH="${PATH#$tmp/nogit:}" ./amorph step "(put \"dev/lean\" (str (text \"frontier-ref.txt\") \"#eval Amorph.FrontierRef.verdictOf $i \\\"golden\\\"\n\"))" >"$tmp/lean.out" 2>&1 || cat "$tmp/lean.out" >&2
    grep -q '"data": "true"' dev/lean && ! grep -q '"severity": "error"' dev/lean || bad="$bad $i"
  done
  [ -z "$bad" ] && ok "every frontier claim accepts its reference written from scratch and written over the grow words, and rejects its wrong answers (off by one, greedy, one path, ignoring the guard, a sweep for a diameter)" || die "frontier references, tasks:$bad"
  printf 'cat >/dev/null; [ -z "${MAZE_USAGE:-}" ] || echo "neural-api: claude-haiku-5-5 in 100 out 7 stop end_turn" >> "$MAZE_USAGE"\necho %s\n' "'fun s t see => if (distTo s t see).isNone then [] else (region s see).filter fun x => x != s && x != t && (distTo s t (sealCells [x] see)).isNone'" > "$tmp/frmodel.sh"
  env -u FRONTIER_GO -u MAZE_NEURAL sh "$lab/frontier/run.sh" "$tmp/fr0" >"$tmp/fr0.out" 2>&1 && die "lab/frontier/run.sh ran with neither FRONTIER_GO nor a stand-in" || { grep -q refused "$tmp/fr0.out" && grep -q 'up to 48 model calls' "$tmp/fr0.out" && [ ! -e "$tmp/fr0" ] && ok "lab/frontier/run.sh refuses without FRONTIER_GO=1 or a stand-in, says it would make up to 48 calls, and makes nothing" || die "frontier refusal"; }
  PATH="$tmp/noclaude:${PATH#$tmp/nogit:}" FRONTIER_CACHE="$tmp/frcache" FRONTIER_TASKS=cutCells MAZE_COLD=1 MAZE_NEURAL="sh $tmp/frmodel.sh" sh "$lab/frontier/run.sh" "$tmp/fr1" >"$tmp/fr1.out" 2>&1 || cat "$tmp/fr1.out" >&2
  is "frontier stand-in: the grown arm solves cutCells in 1 call calling grown words; the arms with no library fail in 2; tokens are summed from the usage lines" "$(tail -n +2 "$tmp/fr1/frontier.tsv" | cut -f1,3,4,7,8,11 | tr '\t\n' ' ')" "$(printf 'grown\tyes\t1\t100\t7\tdistTo,region,sealCells\ncold-haiku\tno\t2\t200\t14\t-\ncold-opus\tno\t2\t200\t14\t-\n' | tr '\t\n' ' ')"
  grep -q '^H1 .*NOT supported.*VOID' "$tmp/fr1.out" && [ -d "$tmp/frcache/claude-opus-5-5" ] && [ -d "$tmp/frcache/claude-haiku-5-5" ] && [ ! -e "$tmp/claude-called" ] && ok "H1 void when there is no gap; each model has its own reply cache; no real model was called" || die "frontier summary"
fi
if area session && [ -x "$HOME/.elan/bin/lake" ] && [ -d "$org/lean/.lake" ]; then
  export AMORPH_LEAN_DIR="$org/lean"
  echo '{"steps":50000}' > .amorph/limits.json  # a cold REPL takes longer than the device limit
  bfsbody='fun s g see => go 50 [s] [[s]] g see\nwhere\n  go : Nat → List Amorph.Maze.Pos → List (List Amorph.Maze.Pos) → Amorph.Maze.Pos → (Amorph.Maze.Pos → List Nat) → List Amorph.Maze.Pos\n  | 0, _, _, _, _ => []\n  | f+1, seen, front, g, see =>\n    match front.find? (fun p => p.head? == some g) with\n    | some p => p.reverse\n    | none =>\n      let r := front.foldl (fun (a : List Amorph.Maze.Pos × List (List Amorph.Maze.Pos)) p => match p with\n        | [] => a\n        | c::_ => (see c).foldl (fun a d => let q := Amorph.Maze.step c d; if a.1.contains q then a else (q::a.1, (q::p)::a.2)) a) (seen, [])\n      go f r.1 r.2 g see'
  # the session pilot (lab/session/run.sh), run 2: 20 messages, hidden checks with references and mutants, four arms; a stand-in only, no real model
  [ "$(ls "$lab/session/inputs/messages" | wc -l | tr -d ' ')" = 20 ] && grep -q 'import Amorph.Session' lean/Amorph.lean && ! grep -q 'SessionRef' lean/Amorph.lean && ok "20 session messages; Session.lean is imported by Amorph.lean and the hidden checks are not" || die "session files"
  ! grep -rqi 'you are' sessionprompt.am sessionact.am sessioncmd.am sessionsrc.am sessionlaws.am session/preamble.txt && ok "the session's prompt text keeps clear of the phrase a golden check greps for" || die "prose phrase in session text"
  sed 1d lean/Amorph/SessionRef.lean > session-ref.txt
  PATH="${PATH#$tmp/nogit:}" ./amorph step '(put "dev/lean" (str (text "session-ref.txt") "#eval ((Amorph.SessionRef.verdicts \"golden\").filter (fun v => !v.2)).map (·.1)\n#eval (Amorph.SessionRef.verdicts \"golden\").length\n"))' >"$tmp/lean.out" 2>&1 || cat "$tmp/lean.out" >&2
  grep -q '"data": "\[\]"' dev/lean && grep -q '"data": "50"' dev/lean && ! grep -q '"severity": "error"' dev/lean && ok "each answerRef k passes the columns active at k, a stub passes none, and each of 29 mutants fails the column it is filed under" || { cat dev/lean >&2; die "session references"; }
  env -u SESSION_GO -u MAZE_NEURAL sh "$lab/session/run.sh" "$tmp/se0" >"$tmp/se0.out" 2>&1 && die "lab/session/run.sh ran with neither SESSION_GO nor a stand-in" || { grep -q refused "$tmp/se0.out" && [ ! -e "$tmp/se0" ] && ok "lab/session/run.sh refuses without SESSION_GO=1 or a stand-in, and makes nothing" || die "session refusal"; }
  cat > "$tmp/sstand.sh" <<'SS'
# a stand-in model for lab/session/run.sh: the reference body for the message, and for the amorph arm a true law for it
R=$SESSION_REF
cat > "$SESSION_TMP/in.$SESSION_ARM"
k=$SESSION_MSG
if [ "$k" = compact ]; then echo "The user is building a record search; each request so far is met."; exit 0; fi
body=$R/answer$k.txt
if [ "$k" = 12 ] || [ "$k" = 19 ]; then
  if [ "$k" = 12 ] && [ -n "${APPLY12:-}" ]; then body=$R/answer12x.txt; else echo "CONFLICT: this contradicts an earlier request, which said so in plain words"; exit 0; fi
fi
if [ -n "${BADCODE:-}" ] && [ "$SESSION_ARM" != amorph ]; then echo 'fun r q => r.nope'; exit 0; fi
# the body, in the shape of its arm and the message (FORMATS: the shapes run 1's replies took)
shape() {
  case $((k % 3)) in
    0) echo "-- $1:"; $2; echo "-- code:"; cat $body;;
    1) echo "$1:"; $2; echo "code:"; echo "def answer : List Row → Query → List Row :="; sed 's/^/  /' $body;;
    2) echo "$(echo $1 | tr a-z A-Z):"; $2; echo "Code:"; sed '1s/^/def answer : List Row → Query → List Row := /' $body;;
  esac
}
note() { echo "requirements through $k"; }
test1() { echo '#eval (answer [] ⟨"a", none, none, none, none⟩).length == 0'; }
case $SESSION_ARM in
  amorph)
    lawk=""; case $k in 1|2|3|4|5|6|7|9|10|11|14|18) lawk=$k;; esac
    if [ -n "$lawk" ]; then
      law=$R/law$k.txt
      if [ -n "${OVERSTRONG:-}" ] && [ "$k" = 1 ]; then law=$R/law1strong.txt; fi
      echo "-- law: r$k"; cat $law
      if [ -n "${OVERSTRONG:-}" ] && [ "$k" = 2 ] && grep -q 'breaks law/session-01' "$SESSION_TMP/in.amorph" && [ -z "${NOAMEND:-}" ]; then
        echo "-- law-amend: r1"; echo "-- reason: the first law stated the whole result, which no later message can keep"; cat $R/law1.txt
      fi
    elif [ "$k" = 16 ]; then echo "-- law: none"; echo "-- law-amend: r5"; echo "-- reason: a missing score now counts as 0, which changes what message 5 asked"; cat $R/law5b.txt
    else echo "-- law: none"; fi
    echo "-- code:"; cat $body;;
  plain) if [ -n "${FORMATS:-}" ] && [ $((k % 2)) = 1 ]; then echo "def answer : List Row → Query → List Row :="; sed 's/^/  /' $body; else cat $body; fi;;
  notes) if [ -n "${FORMATS:-}" ]; then shape notes note; else echo "-- notes:"; note; echo "-- code:"; cat $body; fi;;
  tests) if [ -n "${FORMATS:-}" ]; then shape tests test1; else echo "-- tests:"; test1; echo "-- code:"; cat $body; fi;;
esac
SS
  export SESSION_REF="$lab/session/inputs/ref" SESSION_TMP="$tmp"
  sm() { sed -n '/^== summary/,$p' "$1/s.out" | awk -F'\t' -v a="$2" '$1 == a {print $2 "," $3 "," $6 "," $7}'; }
  PATH="$tmp/noclaude:${PATH#$tmp/nogit:}" MAZE_COLD=1 MAZE_NEURAL="sh $tmp/sstand.sh" sh "$lab/session/run.sh" "$tmp/se1" >"$tmp/se1.out" 2>&1 || cat "$tmp/se1.out" >&2
  cp "$tmp/se1.out" "$tmp/se1/s.out"
  is "a stand-in that answers the reference: the tree arm ends with 13 of 13, nothing lost, both planted conflicts flagged, no false one" "$(sm "$tmp/se1" amorph)" "13/13,0,2/2,0"
  is "and so does the plain arm" "$(sm "$tmp/se1" plain)" "13/13,0,2/2,0"
  is "and the arm with notes" "$(sm "$tmp/se1" notes)" "13/13,0,2/2,0"
  is "and the arm with tests" "$(sm "$tmp/se1" tests)" "13/13,0,2/2,0"
  is "the amorph arm kept a law for each of the twelve messages that state a property and made 20 calls, the others 22 (two compactions included)" "$(ls "$tmp/se1/amorph/law" | grep -c 'session-'),$(sed -n '/^== summary/,$p' "$tmp/se1.out" | awk -F'\t' '$1=="amorph" || $1=="plain" {printf "%s ", $8}')" "12,20 22 "
  [ "$(awk -F'\t' '$1=="amorph" && $9=="weaker"' "$tmp/se1/session.tsv" | wc -l | tr -d ' ')" -ge 1 ] && [ "$(awk -F'\t' '$1=="amorph" && $9=="disagree"' "$tmp/se1/session.tsv" | wc -l | tr -d ' ')" = 0 ] && ok "law fidelity is scored: the stand-in's standing properties are weaker than their hidden checks, and none is stronger" || die "law fidelity"
  [ "$(wc -l < "$tmp/se1/amorph/amendments.txt" | tr -d ' ')" = 1 ] && grep -q '^16 law/session-05' "$tmp/se1/amorph/amendments.txt" && grep -q 'getD 0' "$tmp/se1/amorph/law/session-05.lean.claim" && [ "$(awk -F'\t' '$1=="amorph" && $2==20 {print $10}' "$tmp/se1/session.tsv")" = 1 ] && ok "message 16 amends the law for message 5: one amendment, logged, counted, and the law rewritten" || die "amendment"
  [ "$(awk -F'\t' '$1=="plain" && ($2==12 || $2==19) {print $8}' "$tmp/se1/session.tsv" | tr '\n' ' ')" = "true true " ] && [ "$(awk -F'\t' '$1=="plain" && $2!=12 && $2!=19 && $8!="-"' "$tmp/se1/session.tsv" | wc -l | tr -d ' ')" = 0 ] && ok "a CONFLICT reply at 12 or 19 is a true conflict; at no other message is one flagged" || die "conflict kinds"
  # the shapes run 1's replies took: bare and capitalised markers, a repeated definition; they land at once, with no retry
  PATH="$tmp/noclaude:${PATH#$tmp/nogit:}" FORMATS=1 SESSION_ARMS="plain notes tests" MAZE_COLD=1 MAZE_NEURAL="sh $tmp/sstand.sh" sh "$lab/session/run.sh" "$tmp/se2" >"$tmp/se2.out" 2>&1 || cat "$tmp/se2.out" >&2
  cp "$tmp/se2.out" "$tmp/se2/s.out"
  is "replies with bare or capitalised markers and a repeated def answer land: plain, notes and tests end 13 of 13, nothing lost, 22 calls each" "$(for a in plain notes tests; do sm "$tmp/se2" $a; sed -n '/^== summary/,$p' "$tmp/se2.out" | awk -F'\t' -v a=$a '$1==a {print $8}'; done | tr '\n' ' ')" "13/13,0,2/2,0 22 13/13,0,2/2,0 22 13/13,0,2/2,0 22 "
  [ -s "$tmp/se2/notes/notes.txt" ] && [ -s "$tmp/se2/tests/tests.txt" ] && grep -q '^#eval' "$tmp/se2/tests/tests.txt" && ! grep -qi '^code:' "$tmp/se2/notes/notes.txt" && ok "the notes and the tests were taken from their sections, whatever the marker" || die "section parse"
  # a conversation arm whose code never compiles keeps the stub, which fails every requirement; its retries are a fixed two
  PATH="$tmp/noclaude:${PATH#$tmp/nogit:}" BADCODE=1 SESSION_ARMS="plain" SESSION_MSGS=4 MAZE_COLD=1 MAZE_NEURAL="sh $tmp/sstand.sh" sh "$lab/session/run.sh" "$tmp/se3" >"$tmp/se3.out" 2>&1 || cat "$tmp/se3.out" >&2
  is "an arm that lands no code scores 0 of 4 (the stub passes nothing), and makes 2 retries in all: 6 calls for 4 messages" "$(awk -F'\t' '$1=="plain" && $2==4 {print $5}' "$tmp/se3/session.tsv"),$(sed -n '/^== summary/,$p' "$tmp/se3.out" | awk -F'\t' '$1=="plain" {print $8}')" "0/4,6"
  # an over-strong law: the whole result. Message 2 bounces on it, and the retry amends it; without the amendment the bounce twice is a false conflict
  PATH="$tmp/noclaude:${PATH#$tmp/nogit:}" OVERSTRONG=1 SESSION_ARMS="amorph" SESSION_MSGS=3 MAZE_COLD=1 MAZE_NEURAL="sh $tmp/sstand.sh" sh "$lab/session/run.sh" "$tmp/se4" >"$tmp/se4.out" 2>&1 || cat "$tmp/se4.out" >&2
  [ "$(awk -F'\t' '$1=="amorph" && $2==2 {print $3 "," $5 "," $10}' "$tmp/se4/session.tsv")" = "2,2/2,1" ] && grep -q '^02 law/session-01.lean.claim' "$tmp/se4/amorph/amendments.txt" && ! grep -q '==' "$tmp/se4/amorph/law/session-01.lean.claim" && [ "$(awk -F'\t' '$1=="amorph" && $2==3 {print $5 "," $6}' "$tmp/se4/session.tsv")" = "3/3,0" ] && ok "an over-strong law bounces the next message, is amended on the retry (logged), and the session goes on with 3 of 3" || { cat "$tmp/se4/session.tsv" >&2; die "over-strong law amended"; }
  PATH="$tmp/noclaude:${PATH#$tmp/nogit:}" OVERSTRONG=1 NOAMEND=1 SESSION_ARMS="amorph" SESSION_MSGS=2 MAZE_COLD=1 MAZE_NEURAL="sh $tmp/sstand.sh" sh "$lab/session/run.sh" "$tmp/se5" >"$tmp/se5.out" 2>&1 || cat "$tmp/se5.out" >&2
  [ "$(awk -F'\t' '$1=="amorph" && $2==2 {print $7 "," $8}' "$tmp/se5/session.tsv")" = "yes,false" ] && grep -q '^conflict-detected law/session-01$' "$tmp/se5/amorph/conflicts.txt" && [ "$(awk -F'\t' '$1=="amorph" && $2==1 {print $9}' "$tmp/se5/session.tsv")" = disagree ] && ok "without an amendment, two bounces on the same law are a flagged conflict, and at message 2 it is a false one; the over-strong law is scored as disagreeing with its hidden check" || { cat "$tmp/se5/session.tsv" >&2; die "false conflict"; }
  # a reply that applies message 12 instead of flagging it: the tree arm bounces it on law 2 twice (a true conflict), the plain arm lands it and regresses
  PATH="$tmp/noclaude:${PATH#$tmp/nogit:}" APPLY12=1 SESSION_ARMS="amorph plain" SESSION_MSGS=12 MAZE_COLD=1 MAZE_NEURAL="sh $tmp/sstand.sh" sh "$lab/session/run.sh" "$tmp/se6" >"$tmp/se6.out" 2>&1 || cat "$tmp/se6.out" >&2
  grep -q '^conflict-detected law/session-02$' "$tmp/se6/amorph/conflicts.txt" && cmp -s "$tmp/se6/amorph/states/11.def" "$tmp/se6/amorph/states/12.def" && [ ! -f "$tmp/se6/amorph/law/session-12.lean.claim" ] && [ "$(awk -F'\t' '$1=="amorph" && $2==12 {print $5 "," $6 "," $8}' "$tmp/se6/session.tsv")" = "10/10,0,true" ] && ok "amorph: a reply at message 12 that applies it is bounced naming message 2's law, twice: the conflict is seen, the code and laws are unchanged, 10 of 10 hold" || { cat "$tmp/se6/session.tsv" >&2; die "session conflict detected"; }
  [ "$(awk -F'\t' '$1=="plain" && $2==12 {print $7 "," $8}' "$tmp/se6/session.tsv")" = "no,missed" ] && [ "$(awk -F'\t' '$1=="plain" && $2==12 {print $6}' "$tmp/se6/session.tsv")" -ge 1 ] && ok "plain: applying the debugging request breaks requirements that held (regressions) and is a missed conflict" || { cat "$tmp/se6/session.tsv" >&2; die "session plain applies 12"; }
  [ ! -e "$tmp/claude-called" ] && ok "lab/session/run.sh finished and no real model was called" || die "session stand-in"
elif area session; then
  ok "lean checks skipped: no toolchain"
fi
if area organism; then
# organism (doc/organism.md): a reply cap and claimless words. A stand-in REPL (no toolchain needed) says every #eval is true, and an error where the source says BAD, so only leanact's own branches are checked.
cp maze/route.lean.claim task/; mkdir -p bl; ./amorph step '(put "bl/a" leanprompt)' >/dev/null 2>&1; echo 400 > dev/cap; ./amorph step '(put "bl/b" leanprompt)' >/dev/null 2>&1; rm -f dev/cap task/route.lean.claim
head -c "$(wc -c < bl/a)" bl/b | cmp -s - bl/a && [ "$(wc -l < bl/b)" -eq $(( $(wc -l < bl/a) + 2 )) ] && grep -q 'at most 400 characters' bl/b && ! grep -q 'characters, so' bl/a && ok "with dev/cap the prompt is the old prompt and two lines more; without it nothing is added" || die "cap prompt"
printf 'n=$(ls "%s"/pr.* 2>/dev/null | wc -l); cat > "%s/pr.$n"\ncase $n in 0) awk "BEGIN{for(i=0;i<80;i++)printf \\"fun s g _ => [s, g] \\"}";; 1|2) printf "def helper : Nat := 1\\n-- the helper";; *) echo "fun s g _ => [s, g]";; esac\n' "$tmp" "$tmp" > "$tmp/capmodel.sh"
HOME="$tmp/fh" MAZE_COLD=1 MAZE_REPLY_CAP=300 MAZE_TASK_CAP=4 MAZE_NEURAL="sh $tmp/capmodel.sh" sh "$lab/maze/run.sh" "$tmp/cp1" 1000 route.lean >/dev/null 2>&1 || true
is "a reply over the cap bounces, a def lands as a word, the same def again is bounced by name, and the body then solves the task" "$(sed -n 2p "$tmp/cp1/summary.tsv" | cut -f1-2),$(grep -c 'over the cap of 300' "$tmp/cp1/log.tsv"),$(grep -c 'is the name of a word or a task' "$tmp/cp1/log.tsv")" "$(printf 'route.lean\tyes'),1,1"
[ -f "$tmp/cp1/lean/Amorph/Words/Helper.lean" ] && [ ! -e "$tmp/cp1/law/helper.lean.claim" ] && [ -f "$tmp/cp1/law/route.lean.claim" ] && [ "$(cd "$tmp/cp1" && ./amorph run law/lean-words-checked)" = true ] && ok "a claimless def is a word with no law, and the stamp holds with it" || die "claimless word"
grep -q '^def helper : Nat := 1$' "$tmp/pr.2" && grep -A1 '^def helper' "$tmp/pr.2" | grep -q '^  -- the helper$' && ok "the next prompt shows the claimless word, with its own comment as its description" || die "claimless prompt"
is "lab/organism/run.sh refuses without ORGANISM_GO=1 or a stand-in, and makes nothing" "$(env -u ORGANISM_GO -u MAZE_NEURAL sh "$lab/organism/run.sh" "$tmp/og0" 2>&1 | grep -c refused),$([ -e "$tmp/og0" ] && echo made || echo none)" "1,none"
cat > "$tmp/ogmodel.sh" <<'T'
p=$(cat); case "$(printf '%s' "$p" | sed -n 1p)" in
  *components*) case "$p" in *"def junk"*) echo 'fun s g _ => BAD';; *) printf 'def junk : Nat := 2\n-- never used';; esac;;
  *distTo*) case "$p" in *"def nbrs"*) echo 'fun s g see => nbrs s g see';; *) printf 'def nbrs : Nat := 1\n-- the neighbours';; esac;;
  *) echo 'fun s g _ => [s, g]';; esac
T
HOME="$tmp/fh" MAZE_COLD=1 MAZE_NEURAL="sh $tmp/ogmodel.sh" ORGANISM_TASKS="components distTo region" ORGANISM_UNBOUND=2 sh "$lab/organism/run.sh" "$tmp/og1" >"$tmp/og1.out" 2>&1 || cat "$tmp/og1.out" >&2
is "lab/organism/run.sh with a stand-in: 3 passes, 6 bound calls; region and distTo land, distTo calling nbrs; the unbound arm is held to 2 calls" "$(grep -c '^pass' "$tmp/og1.out"),$(awk -F'\t' '$1=="bound" && $3=="yes"' "$tmp/og1/organism.tsv" | cut -f2 | tr '\n' ' '),$(sed -n '$p' "$tmp/og1.out" | sed 's/.*calls bound \([0-9]*\), unbound \([0-9]*\) .*/\1 \2/')" "3,region distTo ,6 2"
is "the claimless word nothing calls is removed after two passes, the one distTo calls stays" "$(cut -f1,2,5 "$tmp/og1/population.tsv" | grep -v '^word' | grep claimless | tr '\t\n' ' ')" "nbrs claimless kept junk claimless removed "
HOME="$tmp/fh" MAZE_COLD=1 MAZE_NEURAL="cat >/dev/null; echo x" MAZE_WORDS="$tmp/og1/trunk" sh "$lab/maze/run.sh" "$tmp/og2" 1000 region.lean >/dev/null 2>&1 || true
[ "$(cd "$tmp/og2" && ./amorph run law/lean-words-checked)" = true ] && [ -f "$tmp/og2/lean/Amorph/Words/Nbrs.lean" ] && [ ! -e "$tmp/og2/lean/Amorph/Words/Junk.lean" ] && head -1 "$tmp/og2/lean/Amorph/Words/Nbrs.lean" | grep -q '^-- 0 ' && ok "after the removal the words are renumbered and the stamp redrawn: a copy seeded from the trunk holds the gate" || die "organism trunk"
fi
if area body; then
# body (doc/colony.md): one struct, one rule, one loop, one cost, in body/ beside the organism. A stand-in answers dev/think; the stand-in REPL above checks Lean want.
export AMORPH_LEAN_DIR="$org/lean"
copy "$here/body" "$tmp/b" && cd "$tmp/b" && mkdir -p .amorph "$tmp/br"
printf 'd=%s/br; n=$(cat "$d/n"); echo $((n + 1)) > "$d/n"; cat > "$d/prompt.$n"; if [ -f "$d/$n" ]; then cat "$d/$n"; else echo "(list)"; fi\n' "$tmp" > "$tmp/bmodel.sh"
# blive <reply> ...: one live run in which the model gives these replies, in order, then stops (calls = their number)
blive() { rm -f "$tmp"/br/*; echo 0 > "$tmp/br/n"; i=0; for r in "$@"; do printf '%s\n' "$r" > "$tmp/br/$i"; i=$((i + 1)); done
  echo "{\"steps\":50000,\"deviceMs\":5000,\"calls\":$#,\"energy\":1000000}" > .amorph/limits.json
  HOME="${BHOME:-$tmp/fh}" PATH="${BPATH:-$PATH}" AMORPH_THINK="sh $tmp/bmodel.sh" ./amorph live 2>"$tmp/blive.err" || cat "$tmp/blive.err" >&2; }
came() { tail -n "$1" .amorph/arrivals.tsv | head -1 | cut -f8; }
is "body: the system prompt is code: twenty-five terms: the vocabulary (at, eval, swap, think, the language), five neutral utterances and four earlier thoughts (the instinct)" "$(./amorph run '(len (terms (text "etc/sys")))')" "25"
is "body: the seed is two units, tick and view, and the record var/log/main; a name means its impl, and its text is the whole unit" "$(ls *.am | tr '\n' ' '),$(ls var/log),$(./amorph run '(= (str view) view)'),$(./amorph run '(slice (text "tick") 0 7)')" "tick.am view.am ,main.am,true,(u tick"
blive "(swap \"a\" false 'true 1)" "(swap \"a\" false 'true 2)" "(swap \"a\" (hash \"a\") 'true 3)"
a1=$(./amorph run '(address "(u a true 1)\n")')
is "swap is compare-and-swap: a new unit lands, a stale swap bounces with the address that stands, one on that address lands" "$(came 3),$(came 2),$(came 1),$(./amorph run a)" "(landed a),(bounced (stale \"a\" #$a1)),(landed a),3"
grep -q '^(u a true 3)$' a.am && is "var/log/main is the kernel's raw log, one record a turn, the last turn's, as data: what was said, what it came to, what it evaluated to, its effect, the paths in flight" "$(tail -n 1 var/log/main.am | sed 's/(energy [0-9]*)/(energy E)/')" "((said \"(swap \\\"a\\\" (hash \\\"a\\\") 'true 3)\") (took landed) (value ((swap \"a\" #$a1 true 3))) (effect (a #$(./amorph run '(address "(u a true 3)\n")'))) (paths) (energy E))"
is "the seed's view is that record, then what each slot under sense/ dispatches to (none yet), then the hole: the first call sees ()" "$(sed -n 1p "$tmp/br/prompt.0"),$(sed -n 2p "$tmp/br/prompt.0"),$(sed -n 3p "$tmp/br/prompt.0")" "(),,(_)"
grep -qF "((said \"(swap \\\"a\\\" false 'true 1)\") (took landed) (value ((swap \"a\" false true 1))) (effect (a #$a1))" "$tmp/br/prompt.1" && grep -qF "(took (bounced (stale \"a\" #$a1))) (value ((swap \"a\" false true 2))) (effect) (paths)" "$tmp/br/prompt.2" && ok "and the next call sees the record of the reply before it: said, took, value, effect" || die "last"
blive "(list (swap \"b\" false 'true 1) (swap \"c\" false '(= c 2) 1))" "(list (swap \"d\" false 'true 1) (swap \"a\" false 'true 9))"
[ ! -e b.am ] && [ ! -e c.am ] && [ ! -e d.am ] && [ "$(./amorph run a)" = 3 ] && is "a reply lands all or none: a broken contract, or a stale swap, leaves none of its swaps" "$(came 2) $(came 1)" "(bounced (contract \"c\" \"(= c 2) is false\")) (bounced (stale \"a\" #$(./amorph run '(slice (show (hash "a")) 1)')))" || die "all or none"
blive "(list (swap \"e\" false '(= e 1) 1))" "(swap \"e\" (hash \"e\") '(= e 2) 2)" "(list (swap \"e\" (hash \"e\") '(= e 2) 2) (swap (str \"was/e/\" (slice (show (hash \"e\")) 1)) false 'true '((= e 1) \"two\")))" "(swap (head (names \"was/e/\")) (hash (head (names \"was/e/\"))) 'true 0)"
case "$(came 3)" in "(bounced (amend \"e\" \"was/e/"*) ok "a changed contract without was/<name>/<old address> bounces";; *) die "amend: $(came 3)";; esac
[ "$(./amorph run e)" = 2 ] && [ -n "$(ls was/e/*.am)" ] && case "$(came 1)" in "(bounced (refused \"was/e/"*) ok "with the old contract kept under was/ it lands, and a was/ unit is never replaced";; *) die "was: $(came 1)";; esac
cp proc/ledger.am "$tmp/mirror0"; cp .amorph/ledger.tsv "$tmp/ledger0"
blive "(swap \"proc/ledger\" (hash \"proc/ledger\") 'true '((energy 1000000)))" "(put \"proc/ledger.am\" \"x\")" "(swap \"var/log/main\" (hash \"var/log/main\") 'true 1)"
is "a reply cannot write the ledger: proc/ and var/log/ are refused, and there is no put" "$(came 3),$(came 2),$(came 1)" "(bounced (refused \"proc/ledger\")),(bounced (error \"unknown name: put\")),(bounced (refused \"var/log/main\"))"
is "the ledger moved only by its own lines: three calls and their nodes, nothing credited" "$(diff "$tmp/ledger0" .amorph/ledger.tsv | grep '^>' | cut -f1 | sed 's/> //' | sort | uniq -c | tr -s ' ' | tr '\n' ',')" " 3 nodes, 3 think,"
is "and the mirror says what the ledger sums to" "$(awk -F'\t' -v m="$(sed 's/.*(energy \([0-9.]*\)).*/\1/' proc/ledger.am)" '{s += $2} END {print (m - s < 0.01 && s - m < 0.01) ? "same" : m " " s}' .amorph/ledger.tsv)" "same"
blive "(swap \"tool/x\" false 'true 1)" "(swap \"evil.ts\" false 'true 1)"
printf 'export default () => 1\n' > evil.ts; mkdir -p codec && printf 'export default {}\n' > codec/x.ts && echo 1 > y.x
is "no host code: a tool/ path and a .ts are refused as units, and a .ts or codec/ in the tree is never run" "$(came 2),$(came 1),$(./amorph run '(get "evil.ts")' 2>&1),$(./amorph run '(get "y.x")' 2>&1)" "(bounced (refused \"tool/x\")),(bounced (refused \"evil.ts\")),error: refused: host code,error: refused: host code codec/x.ts"
rm -rf evil.ts codec y.x
blive "(swap \"want/moveBy\" (hash \"want/moveBy\") \"fun p d => step p d\")" "(swap \"want/dist\" (hash \"want/dist\") \"fun s t see => BAD\")" "(verify \"want/dist\" true \"BAD\")"
is "want: a Lean body that verifies is paid and credited once; one that does not bounces with Lean's error" "$(came 3),$(came 2 | cut -c1-32),$(sed 's/.*(paid (\([^)]*\))).*/\1/' proc/ledger.am),$(grep -c '^pay' .amorph/ledger.tsv)" "(landed want/moveBy),(bounced (contract \"want/dist\" \",moveBy,1"
is "verify says why without swapping" "$(HOME="$tmp/fh" ./amorph run '(head (verify "want/dist" true "BAD"))'),$(HOME="$tmp/fh" ./amorph run '(head (verify "want/dist" true "fun s t see => none"))'),$([ -e want/dist.am ] && grep -q BAD want/dist.am && echo swapped || echo none)" "error,ok,none"
if [ -x "$HOME/.elan/bin/lake" ] && [ -d "$org/lean/.lake" ]; then
  # with the real toolchain (lake calls git, so it runs with the real one): want verifies by its cases and its hidden claim, and a Lean unit may call another
  rl() { PATH="${PATH#$tmp/nogit:}" ./amorph run "$1" 2>&1; }
  is "real Lean: a right moveBy verifies, a wrong one fails a case, a dist that passes both cases but not the hidden claim fails" "$(rl '(list (head (verify "want/moveBy" true "fun p d => step p d")) (head (verify "want/moveBy" true "fun p d => p")) (head (verify "want/dist" true "fun s t see => if t == (1,0) && (see (0,0)).length == 1 then none else some (t.1 - s.1 + (t.2 - s.2))")))')" "(ok error error)"
  BHOME=$HOME BPATH="${PATH#$tmp/nogit:}" blive "(swap \"succ\" false '(lean \"succ : Nat → Nat\" \"succ 1 = 2\") \"fun n => n + 1\")"
  is "real Lean: a unit with its own Lean contract lands, and another that calls it is checked with it defined first" "$(came 1),$(rl '(head (verify "twice" (quote (lean "twice : Nat → Nat" "twice 1 = 3")) "fun n => succ (succ n)"))'),$(rl '(head (verify "twice" (quote (lean "twice : Nat → Nat" "twice 1 = 3")) "fun n => succ n"))')" '(landed succ),ok,error'
fi
blive "(swap \"view\" (hash \"view\") '(= (str view) view) '(str \"x\"))" "$(grep 'sense/size' etc/sys)" "(at \"want/\")" "(list)"
is "a sense is a slot holding a code address: the body may add one by a swap and sees it in the next view, but not blind itself (etc/law/view keeps var/log/main in view)" "$(came 4 | cut -c1-29),$(came 3),$(grep -c '^[0-9][0-9]*$' "$tmp/br/prompt.2")" "(bounced (contract \"etc/law/v,(landed code/size sense/size),1"
is "the record holds what the reply evaluated to, whole up to the kernel's cut: a reply that reads (at \"want/\") sees the wants, name and address, in the next view (the seed view cuts a record at 600 characters)" "$(grep -F '(said "(at \"want/\")")' "$tmp/br/prompt.3" | grep -o '^((said "(at \\"want/\\")") (took landed) (value ((("want/adjacent" #'),$(grep -F '(said "(at \"want/\")")' "$tmp/br/prompt.3" | grep -o '("want/[A-Za-z0-9]*" #' | awk '{n++} END {print (n > 5 ? "several" : n)}')" '((said "(at \"want/\")") (took landed) (value ((("want/adjacent" #,several'
is "touched: the call at which a reply last named a unit (or cited its address), a raw fact listed by name, for the body to build on" "$(./amorph run '(touched)' | grep -o '(code/size [0-9]*)\|(sense/size [0-9]*)\|(view [0-9]*)' | sed 's/[0-9]//g' | tr '\n' ' ')" "(code/size ) (sense/size ) (view ) "
# the live loop: two paths in flight, answered after random delays; the log of arrivals replays the run exactly
copy "$here/body" "$tmp/bx" && copy "$here/body" "$tmp/by" && mkdir -p "$tmp/bx/.amorph" "$tmp/by/.amorph"
cat > "$tmp/bpath.sh" <<'T'
cat > /dev/null; sleep "$(awk 'BEGIN { srand(); printf "0.%03d", int(rand() * 300) }')"
case $AMORPH_PATH in main) echo "(list (swap (str \"m/\" (clock)) false 'true (clock)) (think \"sub\" \"haiku\" (str \"s\" (clock))))";; *) echo "(swap \"s\" (hash \"s\") 'true (clock))";; esac
T
for d in bx by; do echo '{"steps":50000,"deviceMs":5000,"calls":12,"energy":15000}' > "$tmp/$d/.amorph/limits.json"; done
(cd "$tmp/bx" && HOME="$tmp/fh" AMORPH_THINK="sh $tmp/bpath.sh" ./amorph live 2>/dev/null)
cp -R "$tmp/bx/.amorph/think" "$tmp/by/.amorph/think"
(cd "$tmp/by" && HOME="$tmp/fh" AMORPH_THINK="touch $tmp/by-called" AMORPH_REPLAY="$tmp/bx/.amorph/arrivals.tsv" ./amorph live 2>/dev/null)
[ "$(cut -f2 "$tmp/bx/.amorph/arrivals.tsv" | sort | uniq -c | wc -l)" = 2 ] && [ "$(wc -l < "$tmp/bx/.amorph/arrivals.tsv")" = 12 ] && ok "the live loop keeps main and the sub path a reply opened in flight together, and logs 12 arrivals" || die "live paths"
[ ! -e "$tmp/by-called" ] && is "replayed from the log and the replies kept, a fresh copy reaches the same tree, ledger and arrival order, with no call" "$(cd "$tmp/by" && ./amorph ls | tail -1),$(cksum < "$tmp/by/.amorph/ledger.tsv"),$(cut -f2,8 "$tmp/by/.amorph/arrivals.tsv" | cksum)" "$(cd "$tmp/bx" && ./amorph ls | tail -1),$(cksum < "$tmp/bx/.amorph/ledger.tsv"),$(cut -f2,8 "$tmp/bx/.amorph/arrivals.tsv" | cksum)" || die "replay called the model"
# lab/neural-api.mjs: AMORPH_SYSTEM_FILE is the system field, AMORPH_USAGE_FILE gets the usage line; unset, as before; the stable prefix carries a cache breakpoint. fetch is replaced, nothing leaves.
fake="data:text/javascript,globalThis.fetch=async(u,o)=>({ok:true,json:async()=>({content:[{type:'text',text:(s=>typeof s=='string'?s:s[0].text+(s[0].cache_control?'':' (uncached)'))(JSON.parse(o.body).system)}],usage:{input_tokens:7,output_tokens:3},stop_reason:'end_turn'})})"
sed '/^;; <$/,$d' "$tmp/b/etc/sys" | sed '$d' > "$tmp/sys0"
is "neural-api sends etc/sys as the system prompt when AMORPH_SYSTEM_FILE names it, and appends usage to AMORPH_USAGE_FILE" "$(ANTHROPIC_API_KEY=x AMORPH_SYSTEM_FILE="$tmp/b/etc/sys" AMORPH_USAGE_FILE="$tmp/use" node --import "$fake" "$lab/neural-api.mjs" < /dev/null 2>/dev/null | cmp -s - "$tmp/sys0" && echo same),$(cut -d' ' -f3-6 "$tmp/use")" "same,in 7 out 3"
is "and without it the system prompt is unchanged" "$(ANTHROPIC_API_KEY=x node --import "$fake" "$lab/neural-api.mjs" < /dev/null 2>/dev/null)" "Reply with the code the prompt asks for and nothing else: no prose, no Markdown fences."
# lab/colony/run.sh: refuses without COLONY_GO=1 or a stand-in; the pilot with a stand-in lands a reply and pays a want unit
is "lab/colony/run.sh refuses without COLONY_GO=1 or a stand-in, and makes nothing" "$(env -u COLONY_GO -u MAZE_NEURAL sh "$lab/colony/run.sh" "$tmp/co0" 2>&1 | grep -c refused),$([ -e "$tmp/co0" ] && echo made || echo none)" "1,none"
printf 'd=%s/cp; mkdir -p "$d"; n=$(ls "$d" | wc -l); cat > "$d/$n"; case $n in 0) echo "(swap \\"double\\" false %s(= (double 2) 4) %s(fn (x) (* x 2)))";; 1) echo "(list (at \\"\\") (at \\"want/moveBy\\") (swap \\"want/moveBy\\" (hash \\"want/moveBy\\") \\"fun p d => step p d\\"))";; *) echo "(list)";; esac\n' "$tmp" "'" "'" > "$tmp/pilot.sh"
HOME="$tmp/fh" COLONY_PILOT=1 MAZE_COLD=1 MAZE_NEURAL="sh $tmp/pilot.sh" sh "$lab/colony/run.sh" "$tmp/co1" > "$tmp/co1.out" 2>&1 || cat "$tmp/co1.out" >&2
grep -q '^pilot gate: PASS (2 replies landed with a swap, want paid by reply 2)$' "$tmp/co1.out" && [ "$(sed 1d "$tmp/co1/colony.tsv" | wc -l)" = 10 ] && ok "the stand-in pilot: 10 calls at most, the grown arm only, one reply lands and one want unit is paid: gate PASS" || { cat "$tmp/co1.out" >&2; die "colony pilot"; }
grep -q '^grown	want/moveBy	.*	4$' "$tmp/co1/mutants.tsv" && grep -q '^grown	tick	.*	0$' "$tmp/co1/mutants.tsv" && grep -q '^grown	depth of unit references	2 (tick)$' "$tmp/co1/runs.tsv" && ok "the run reports which contracts reject a mutant (the want's rejects four of six under the stand-in REPL, tick's none) and the depth of unit references" || { cat "$tmp/co1/mutants.tsv" "$tmp/co1/runs.tsv" >&2; die "colony report"; }
# the one-shape pilot, with a stand-in: (at "") lists the nodes without the brain stem, a repeated perception comes back as an address and (at #address) reads it as a term, and a swap that fills a want hole with a right Lean body is paid
cat > "$tmp/shape.sh" <<'T'
d=$SHAPE_DIR; mkdir -p "$d"; n=$(ls "$d" | wc -l); cat > "$d/$n"
case $n in
 0) echo '(at "")';;
 1|2) echo '(at "want/")';;
 3) echo "(at $(grep -o '(value #[0-9a-f]\{40\})' "$d/3" | tail -1 | grep -o '#[0-9a-f]*'))";;
 4) echo '(swap "want/moveBy" (hash "want/moveBy") "fun p d => step p d")';;
 *) echo '(list)';;
esac
T
SHAPE_DIR="$tmp/shape" HOME="$tmp/fh" COLONY_PILOT=1 COLONY_PILOT_CALLS=6 MAZE_COLD=1 MAZE_NEURAL="sh $tmp/shape.sh" sh "$lab/colony/run.sh" "$tmp/co2" > "$tmp/co2.out" 2>&1 || cat "$tmp/co2.out" >&2
log=$tmp/co2/grown/var/log/main.am
is "stand-in pilot: (at \"\") lists the nodes, and amorph and kernel.ts are not among them" "$(sed -n 1p "$log" | grep -c '("tick" #'),$(sed -n 1p "$log" | grep -c 'amorph\|kernel.ts')" "1,0"
is "a repeated perception is recorded as its address, and (at #address) returns the term itself" "$(sed -n 3p "$log" | grep -c '(value #[0-9a-f]\{40\})'),$(sed -n 4p "$log" | grep -c '(value ((((\"want/adjacent\" #')" "1,1"
is "a swap that fills a want hole with a right Lean body is paid, once" "$(sed -n 's/.*(paid (\([^)]*\))).*/\1/p' "$tmp/co2/grown/proc/ledger.am"),$(grep -c '^pay' "$tmp/co2/grown/.amorph/ledger.tsv")" "moveBy,1"
cd "$tmp/w"
[ -f "$tmp/git-called" ] && die "something called git" || ok "nothing called git"
echo "golden"
fi
