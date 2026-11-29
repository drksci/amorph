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
is "tick is one commit touching two paths" "$(git show --format= --name-only HEAD | sort | tr '\n' ' ')" "README.md gen.am "
git show HEAD:README.md | grep -q "generation $((before + 1))" && ok "README drawn in the world tick made" || die "stale README"
./amorph show fib20 | grep -q '(cached)' && ok "fib20 untouched by tick, still cached" || die "tick spoiled fib20"

# a term extends the system, and the past still runs as it was
./amorph step '(teach "sq" "(x: number) => x * x")' >/dev/null 2>&1
is "a taught primitive works" "$(./amorph run '(sq 7)')" "49"
AMORPH_AT=HEAD~1 ./amorph run '(sq 7)' 2>/dev/null && die "the past learned sq" || ok "the commit before does not know sq"

# a term rewrites the kernel that evaluated it
./amorph step '(put "kernel.ts" (replace (text "kernel.ts") "amorph run <name" "mutated: run <name"))' >/dev/null 2>&1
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

# an organism: a script wired to dev/neural stands in for whatever thinks
cortex() { printf 'cat > "%s/prompt"; cat <<"T"\n%s\nT\n' "$tmp" "$1" > "$tmp/cortex"; AMORPH_NEURAL="sh $tmp/cortex" ./amorph step beat; }
age=$(./amorph run gen)
cortex '(put "dev/stdout" "hello\n")' 2>/dev/null | grep -q '^hello$' && ok "a put to dev/stdout is spoken" || die "silent"
is "what was said is a blob in the world" "$(git show HEAD:dev/stdout)" "hello"
is "the beat is remembered" "$(./amorph run '(nth (nth memory 0) 1)')" '(put "dev/stdout" "hello\n")'
is "a beat ages the world" "$(./amorph run gen)" "$((age + 1))"
echo "what is fib 10?" | ./amorph put dev/stdin >/dev/null 2>&1
cortex '(fib 10)' >/dev/null 2>&1
grep -q "what is fib 10?" "$tmp/prompt" && ok "what was said to the ear is in the prompt" || die "not heard"
is "what was heard is a blob in history" "$(git show HEAD~1:dev/stdin)" "what is fib 10?"
is "hearing is consumed" "$(git show HEAD:dev/stdin)" ""
is "the result is remembered" "$(./amorph run '(nth (nth memory 1) 2)')" "(ok 55)"
cortex '(put "organ/clock.ts" "export default () => 42;")' >/dev/null 2>&1
cortex '(use "clock")' >/dev/null 2>&1
is "it grows an organ and uses it" "$(./amorph run '(nth (nth memory 3) 2)')" "(ok 42)"
cortex '(nope (fib 1 2)' >/dev/null 2>&1
is "an unsound reply fires the nerve and nothing else" "$(git show --format= --name-only HEAD)" "dev/neural"
is "and leaves no memory" "$(./amorph run '(len memory)')" "4"
printf 'cat >> "%s/asked"; if [ -f "%s/once" ]; then echo "(+ 1 2)"; else touch "%s/once"; echo "(fib 1 2)"; fi\n' "$tmp" "$tmp" "$tmp" > "$tmp/cortex"
AMORPH_NEURAL="sh $tmp/cortex" ./amorph step beat >/dev/null 2>&1
grep -q "fib takes 1, was given 2" "$tmp/asked" && ok "an unsound reply is sent back with the reason" || die "no complaint"
is "the sound second answer is the thought" "$(./amorph run '(nth (nth memory 4) 2)')" "(ok 3)"
echo "stay up" | ./amorph put dev/stdin >/dev/null 2>&1
first=$(git rev-parse HEAD~6)
for i in 1 2 3 4 5 6; do cortex "$i" >/dev/null 2>&1; done
is "working memory is a ring" "$(./amorph run '(len memory)')" "$(./amorph run span)"
is "what fell off the ring is still in history" "$(AMORPH_AT=$first ./amorph run '(nth (nth memory 0) 1)')" '(put "dev/stdout" "hello\n")'
while [ "$(./amorph run energy)" -gt 0 ]; do cortex 0 >/dev/null 2>&1; done
grep -rq "$tmp" . --exclude-dir=.git && die "the body mentions its wiring" || ok "nothing in the body says what answers"
is "out of energy, it sleeps" "$(cortex 0 2>&1)" "nothing changed"
printf 'cat >/dev/null; echo 1\n' > "$tmp/cortex"
AMORPH_NEURAL="sh $tmp/cortex" ./amorph say wake up 2>&1 | grep -q README && ok "being spoken to wakes it" || die "did not wake"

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
