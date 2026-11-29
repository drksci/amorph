#!/bin/sh
# golden: every property worth keeping, checked in a scratch copy. Needs node and nothing else.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
ok() { echo "ok    $1"; }
die() { echo "FAIL  $1"; exit 1; }
is() { [ "$2" = "$3" ] && ok "$1" || die "$1: got '$2', wanted '$3'"; }
copy() { mkdir -p "$2" && (cd "$1" && tar cf - --exclude .git --exclude .amorph --exclude .claude .) | (cd "$2" && tar xf -); }

copy "$here" "$tmp/w" && cd "$tmp/w"
mkdir "$tmp/nogit" && printf '#!/bin/sh\ntouch "%s/git-called"\nexit 99\n' "$tmp" > "$tmp/nogit/git" && chmod +x "$tmp/nogit/git"
PATH="$tmp/nogit:$PATH"
mkdir .amorph && echo '{"steps":50000,"deviceMs":2000}' > .amorph/limits.json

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
n '(learn "half" "(fn (x) (* x 0.5)))")' >/dev/null 2>&1
is "learn evens a ) too many at the end" "$(./amorph run '(half 8)')" "4"
n '(learn "bent" "(fn (x) (+ x 1)) x)")' >/dev/null 2>&1
err | grep -q 'bent is not sound: .*a ) at character' && ok "and says where the parentheses go wrong when it cannot" || die "no paren diagnosis"
n '(learn "double" "(fn (x) (* x 2))")' >/dev/null 2>&1
n '(double 21)' >/dev/null 2>&1
is "a word learned in one turn is spoken in the next" "$(./amorph run "$(last)")" "42"
n '(learn "triple" (quote (fn (x) (* x 3))))' >/dev/null 2>&1
is "learn takes a quoted term as the body" "$(./amorph run '(triple 2)')" "6"
n '{"terms":[{"name":"learn","args":[{"s":"quad"},{"op":"quote","args":[[{"ref":"fn"},[{"ref":"x"}],[{"ref":"*"},{"ref":"x"},4]]]}]}]}' >/dev/null 2>&1
is "a JSON reply carries a body as a quoted tree" "$(./amorph run '(quad 2)')" "8"

# fibres: the terms of one reply fly together and land or bounce on their own
is "prose around fenced code is not taken for terms" "$(n 'Here:
```lisp
(out "fenced")
```
done' 2>/dev/null)" "fenced"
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
n '(nope (fib 1 2)' >/dev/null 2>&1
err | grep -q 'missing )' && ok "a reply that does not parse bounces whole" || die "unparsed"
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
# mend: broken source taken from real replies, and a word that repairs it
cp maze/mend.claim task/mend.claim
cat > mend.am <<'T'
; mend: learned.
(fn (src)
 (let (ps (split src ")"))
  (let (d (- (len (split src "(")) (len ps)))
   (let (good (fn (c) (let (v (sound c)) (if (= v true) true (= (slice v 0 14) "unknown name: ")))))
    (let (ends (tail (fold (fn (a p) (cons (+ (head a) (len p) 1) a)) (list -1) ps)))
     (let (find (fn (self l)
                 (if (= (len l) 0) src
                  (let (p (head l))
                   (let (c (if (< d 0) (str (slice src 0 p) (slice src (+ p 1)) ) (str (slice src 0 p) ")" (slice src p))))
                    (if (< p 0) (self self (tail l)) (if (good c) c (self self (tail l)))))))))
      (find find ends)))))))
T
is "a hand-made mend repairs the broken words of maze/broken: they read and find shortest ways" "$(./amorph run '(head (trace (text "task/mend.claim")))')" "(ok true)"
printf '; mend: learned.\n(fn (src) src)\n' > mend.am
[ "$(./amorph run '(head (trace (text "task/mend.claim")))')" != "(ok true)" ] && ok "a mend that gives the source back is not a repair" || die "identity mend passed"
printf '; mend: learned.\n(fn (src) (str "(fn (start goal see) (fold (fn (a x) (cons x a)) (list) (bfs (list (list start)) (str \\"|\\" (show start) \\"|\\") goal see)))"))\n' > mend.am
[ "$(./amorph run '(head (trace (text "task/mend.claim")))')" != "(ok true)" ] && ok "nor is a mend that gives one right route for every case (it may only move parentheses)" || die "fixed mend passed"
printf '; mend: learned.\n(fn (src) (str src ") "))\n' > mend.am
./amorph step '(learn "fixa" "(fn (x) (* x 2)")' >/dev/null 2>&1
is "learn takes the source mend gives when it is sound" "$(tr -d '\n' < fixa.am)" '; fixa: learned.(fn (x) (* x 2)) '
./amorph step '(learn "fixb" "(fn (x) (list x (* x 2)")' >/dev/null 2>&1
is "and when it is not, balance still evens the end" "$(tr -d '\n' < fixb.am)" '; fixb: learned.(fn (x) (list x (* x 2)))'
printf '; mend: learned.\n(fn (src) (fail "no"))\n' > mend.am
./amorph step '(learn "fixc" "(fn (x) (* x 2)")' >/dev/null 2>&1
is "a mend that fails does not stop learn" "$(./amorph run '(fixc 4)')" "8"
rm -f mend.am fixa.am fixb.am fixc.am task/mend.claim
echo '{"steps":50000,"neuralPerDay":0}' > .amorph/limits.json
n '(out "capped")' 2>&1 | grep -q 'daily call limit reached' && ok "past the daily cap the model is not called" || die "daily cap"
[ -f "$tmp/git-called" ] && die "something called git" || ok "nothing called git"
echo "golden"
