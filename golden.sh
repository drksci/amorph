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
before=$(./amorph run gen); ./amorph step tick >/dev/null
is "tick bumps gen" "$(./amorph run gen)" "$((before + 1))"
is "tick is one commit touching two paths" "$(git show --format= --name-only HEAD | sort | tr '\n' ' ')" "README.md gen.am "
git show HEAD:README.md | grep -q "generation $((before + 1))" && ok "README drawn in the world tick made" || die "stale README"
./amorph show fib20 | grep -q '(cached)' && ok "fib20 untouched by tick, still cached" || die "tick spoiled fib20"

# a term extends the system, and the past still runs as it was
./amorph step '(teach "sq" "(x: number) => x * x")' >/dev/null
is "a taught primitive works" "$(./amorph run '(sq 7)')" "49"
AMORPH_AT=HEAD~1 ./amorph run '(sq 7)' 2>/dev/null && die "the past learned sq" || ok "the commit before does not know sq"

# a term rewrites the kernel that evaluated it
./amorph step '(put "kernel.ts" (replace (text "kernel.ts") "amorph run <name" "mutated: run <name"))' >/dev/null
./amorph | grep -q '^mutated' && ok "the next run is the rewritten kernel" || die "kernel unchanged"

# content types: a codec from the world, and opaque bytes that are never decoded
echo '{"a":[1,2]}' | ./amorph put d.json >/dev/null
is "json decodes through codec/json.ts" "$(./amorph run '(get "d.json")')" '(("a" (1 2)))'
./amorph step '(put "e.json" (list 1 (list 2 3)))' >/dev/null
is "json encodes on put" "$(git show HEAD:e.json | tr -d ' \n')" '[1,[2,3]]'
head -c 300000 /dev/urandom > "$tmp/noise"
./amorph put n.bin < "$tmp/noise" >/dev/null
./amorph run '(get "n.bin")' | cmp -s - "$tmp/noise" && ok "binary streams in and out intact" || die "binary differs"
./amorph step '(put "m.bin" (get "n.bin"))' >/dev/null
is "copying a blob is a new name for one hash" "$(git rev-parse HEAD:m.bin)" "$(git rev-parse HEAD:n.bin)"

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
