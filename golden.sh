#!/bin/sh
# golden: the properties that need a second copy of the world. Runs in a scratch clone.
set -eu
here=$(git rev-parse --show-toplevel)
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
ok() { echo "ok    $1"; }
die() { echo "FAIL  $1"; exit 1; }
is() { [ "$2" = "$3" ] && ok "$1" || die "$1: got '$2', wanted '$3'"; }

git clone -q "$here" "$tmp/w" && cd "$tmp/w"
git config user.name amorph && git config user.email amorph@localhost

./amorph run check | grep -q false && die "check has a false" || ok "every inside check holds"

# cached, and the cache is disposable
fp=$(./amorph ls | tail -1)
first=$(./amorph show fib20 | grep '^value' | cut -c8-47)
./amorph show fib20 | grep -q '(cached)' && ok "second run comes from the cache" || die "no cache hit"
git for-each-ref --format='%(refname)' refs/amorph | while read -r r; do git update-ref -d "$r"; done
is "cache deleted, same value" "$(./amorph show fib20 | grep '^value' | cut -c8-)" "$first  (computed)"
is "cache deleted, same fingerprint" "$(./amorph ls | tail -1)" "$fp"

# one self-mutation is one commit, and what it did not touch stays cached
before=$(./amorph run gen); ./amorph step tick >/dev/null 2>&1
is "tick bumps gen" "$(./amorph run gen)" "$((before + 1))"
is "tick is one commit touching two paths" "$(git show --format= --name-only HEAD | sort | tr '\n' ' ')" "README.md var/gen.am "
git show HEAD:README.md | grep -q "generation $((before + 1))" && ok "README drawn in the world tick made" || die "stale README"
./amorph show fib20 | grep -q '(cached)' && ok "fib20 untouched by tick, still cached" || die "tick spoiled fib20"

# a term extends the system, and the past still runs as it was
./amorph step '(teach "sq" "(x: number) => x * x")' >/dev/null 2>&1
is "a taught primitive works" "$(./amorph run '(sq 7)')" "49"
AMORPH_AT=HEAD~1 ./amorph run '(sq 7)' 2>/dev/null && die "the past learned sq" || ok "the commit before does not know sq"

# a term rewrites the kernel that evaluated it
./amorph step '(put "boot/kernel.ts" (replace (text "boot/kernel.ts") "amorph run <name" "mutated: run <name"))' >/dev/null 2>&1
./amorph | grep -q '^mutated' && ok "the next run is the rewritten kernel" || die "kernel unchanged"

# content types: a codec from the world, and opaque bytes that are never decoded
echo '{"a":[1,2]}' | ./amorph put d.json >/dev/null 2>&1
is "json decodes through codec/json.ts" "$(./amorph run '(get "d.json")')" '(("a" (1 2)))'
./amorph step '(put "e.json" (list 1 (list 2 3)))' >/dev/null 2>&1
is "json encodes on put" "$(git show HEAD:e.json | tr -d ' \n')" '[1,[2,3]]'
head -c 300000 /dev/urandom > "$tmp/noise"
./amorph put n.bin < "$tmp/noise" >/dev/null 2>&1
./amorph run '(get "n.bin")' | cmp -s - "$tmp/noise" && ok "binary streams in and out intact" || die "binary differs"
./amorph step '(put "m.bin" (get "n.bin"))' >/dev/null 2>&1
is "copying a blob is a new name for one hash" "$(git rev-parse HEAD:m.bin)" "$(git rev-parse HEAD:n.bin)"

# a model in the loop: a script wired to dev/neural stands in for whatever answers
n() { printf 'cat > "%s/prompt"; cat <<"T"\n%s\nT\n' "$tmp" "$1" > "$tmp/neural"; AMORPH_NEURAL="sh $tmp/neural" ./amorph step turn; }
last() { ./amorph run '(text (str "tmp/" (nth buffer (- (len buffer) 1)) ".am"))'; }
err() { git show HEAD:dev/stderr; }
age=$(./amorph run gen)
n '(out "hello")' 2>/dev/null | grep -q '^hello$' && ok "a put to dev/stdout is output" || die "silent"
git reset -q --hard HEAD~1
is "the same prompt is answered from the cache" "$(n '(out "something else")' 2>/dev/null)" "hello"
first=$(git rev-parse HEAD)
is "the output is a blob in the tree" "$(git show HEAD:dev/stdout)" "hello"
is "a reply that lands joins the buffer as itself" "$(last)" '(out "hello")' || die "turn not recorded"
is "a turn ages the world" "$(./amorph run gen)" "$((age + 1))"
printf 'what is fib 10?\n\n(fib 10)\n' | ./amorph put dev/stdin >/dev/null 2>&1
n '1' >/dev/null 2>&1
grep -q "what is fib 10?" "$tmp/prompt" && die "input leaked into the prompt" || ok "input is not in the prompt, only its address"
grep -q "$(git rev-parse HEAD:dev/stdin)\" new" "$tmp/prompt" && ok "the address is marked new" || die "not marked new"
n '(absorb "dev/stdin")' >/dev/null 2>&1
n '2' >/dev/null 2>&1
grep -q '^"what is fib 10?"$' "$tmp/prompt" && ok "a term piped it into the buffer" || die "not absorbed"
site=$(./amorph run '(address (code (read "(fib 10)")))')
git cat-file -e "HEAD:tmp/$site.am" && ok "each chunk binds at the address of its bytecode" || die "chunk path"
grep -q '^(fib 10)$' "$tmp/prompt" && ok "a chunk that is a sound term is kept as that term" || die "term not kept"
grep -q '^; = (ok 55)$' "$tmp/prompt" && ok "and is shown with what it evaluates to now" || die "no present value"
is "an item is a name that evaluates" "$(./amorph run "tmp/$site")" "55" || die "chunk did not run"
n '(tool "clock.sh" "echo 42")' >/dev/null 2>&1
is "a tool runs outside and is reached through its path" "$(n '(list (put "dev/clock" "") (fn () (out (text "dev/clock"))))' 2>/dev/null)" "42"
echo "more" | ./amorph put dev/stdin >/dev/null 2>&1
n '(learn "double" "(fn (x) (* x 2))")' >/dev/null 2>&1
n '(double 21)' >/dev/null 2>&1
is "a word learned in one turn is spoken in the next" "$(./amorph run "$(last)")" "42"
kept=$(git rev-parse HEAD)
is "a step that breaks a law is refused" "$(./amorph step '(put "etc/window.am" "1")' 2>&1)" "refused: buffer-fits-window"
echo '(((' | ./amorph put junk.am 2>&1 | grep -q 'refused: terms-are-sound' && ok "an unsound term cannot be committed by anyone" || die "junk got in"
./amorph step '(put "etc/law/budget-not-negative.am" "true")' 2>&1 | grep -q 'is fixed' && ok "a law cannot be changed or removed" || die "law changed"
./amorph step '(put "etc/law/gen-is-a-number.am" "(= gen (+ gen 0))")' >/dev/null 2>&1
kept2=$(git rev-parse HEAD~1)
is "a law can be added" "$kept2" "$kept"
n '(list (put "note.md" "x") (put "var/budget.am" "-5"))' >/dev/null 2>&1
git cat-file -e HEAD:note.md 2>/dev/null && die "law-breaking reply landed" || ok "a reply that would break a law is rolled back whole"
err | grep -q 'budget-not-negative' && ok "and the law is named on dev/stderr" || die "no stderr"
n '(nope (fib 1 2)' >/dev/null 2>&1
err | grep -q 'missing )' && ok "a reply that does not parse lands nothing, and dev/stderr says why" || die "unparsed"
is "it stays in dev/neural" "$(git show HEAD:dev/neural)" "(nope (fib 1 2)"
n '(fib 1 2)' >/dev/null 2>&1
err | grep -q 'fib takes 1, was given 2' && ok "so does one that is unsound" || die "unsound"
n '(fib 3)' >/dev/null 2>&1
grep -q '^(fib 1 2)$' "$tmp/prompt" && grep -q 'fib takes 1, was given 2' "$tmp/prompt" && ok "the next prompt shows the reply looping back, and why" || die "no loopback"
is "a reply that lands empties dev/stderr" "$(err)" ""
echo "again" | ./amorph put dev/stdin >/dev/null 2>&1
is "a missed expectation writes nothing" "$(n '(expect (quote (= (double 2) 5)) (out "five"))' 2>/dev/null)" ""
err | grep -q 'expected (= (double 2) 5)' && ok "and the claim is on dev/stderr" || die "expectation"
is "a met expectation lands" "$(n '(expect (quote (= (double 2) 4)) (out "four"))' 2>/dev/null)" "four"
is "the buffer is a ring" "$(./amorph run '(len buffer)')" "$(./amorph run window)"
is "items outside the ring have left the tree" "$(git ls-tree -r --name-only HEAD tmp/ | wc -l | tr -d ' ')" "$(./amorph run window)"
AMORPH_AT=$first ./amorph run '(text (str "tmp/" (nth buffer 0) ".am"))' | grep -q hello && ok "and are still in history" || die "history"
grep -q "; bin/turn.am" "$tmp/prompt" && ! grep -qi "you are" "$tmp/prompt" && ok "the prompt is the tree's own source, with no prose" || die "prose in prompt"
grep -rq "$tmp" . --exclude-dir=.git && die "the tree mentions its wiring" || ok "nothing in the tree says what answers"
while [ "$(./amorph run budget)" -gt 0 ]; do n 0 >/dev/null 2>&1; done
is "out of budget, turns stop" "$(n 0 2>&1)" "nothing changed"
printf 'cat >/dev/null; echo 1\n' > "$tmp/neural"
AMORPH_NEURAL="sh $tmp/neural" ./amorph send wake up 2>&1 | grep -q README && ok "new input restarts them" || die "did not restart"

# lazy: a bare clone with no blobs fetches only what a run touches
git clone -q --bare "$here" "$tmp/origin.git" && git -C "$tmp/origin.git" config uploadpack.allowFilter true
git clone -q --bare --filter=blob:none "file://$tmp/origin.git" "$tmp/lazy.git" 2>/dev/null && cd "$tmp/lazy.git"
missing() { git rev-list --objects --missing=print HEAD | grep -c '^?' || true; }
all=$(missing)
is "boots from a blobless clone" "$(git show HEAD:amorph | node - run fib20 2>/dev/null)" "6765"
left=$(missing)
[ "$left" -gt 0 ] && [ "$left" -lt "$all" ] && ok "fetched $((all - left)) of $all blobs" || die "fetched $((all - left)) of $all"
git rev-list --objects --missing=print HEAD | grep -q "^?$(git rev-parse HEAD:README.md)" && ok "README was never fetched" || die "README fetched"
echo "golden"
