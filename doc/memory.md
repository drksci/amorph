# Memory: every unit, on one gradient of trust

A spec. The units are in `lab/bench/arm-r-golden/` (the distilled form of `lab/bench/arm-r/`), run and
checked against it; the one kernel change below is a sketch, not applied. Read against `doc/binding.md`,
`doc/tools.md` and `body/kernel.ts` (`standing`, `land`, `verify`).

## The idea
There is no memory store. A memory is a unit, `(u name contract impl)`, and the contract says how far to
trust it. Notes, skills, reflexes and proofs differ only in that slot, so one search, one link relation and
one rule (rule 2: every standing contract verifies on every landing) cover all of them.

| Contract | What it is | Who judges |
|---|---|---|
| `true` | free text or code, believed as far as its author is: `(u mem/name true "text")` | nobody |
| a term | must evaluate to `true`; may be composed (below) | kernel, by evaluation |
| `(sh check text)` | a script that passes its check in the work tree | kernel, by `dev/sh` |
| `(lean "name : type" case ...)` | a definition whose cases Lean decides | kernel, by Lean |

Trust only rises by swapping a stronger contract in, and never falls silently: weakening one needs the
`was/` unit `land` already asks for. A proven memory that stops holding bounces the reply that broke it.

## Search
`texts` is the memory as data: `((name source) ...)` for every unit but `var/` (the log would echo each
search). `(find "words")` filters it to the sources that hold every word and returns `(name snippet)`.
The source is the raw text, so a proof is found the way a note is; nothing is indexed or written.

## Links: computed, never stored
A link is a name cited in a source as a whole word (`op/cites`). `(links "name")` is two filters over
`texts`: `((mentions ...) (mentioned-by ...))`. A reflex that replays `want/x`, a note that names it and a
contract that tests it are all linked to it by having said so.

Computed, not maintained by the kernel on landing, because a stored link is a second copy of a fact the
source already states. It would need a write on every landing, could go stale or bounce, and would have
to be replayed; a computed link is right by construction, including for units written by hand or by the
harness, and costs the kernel nothing. The cost is a scan per question (about 5 000 applications over the
97 units of the seed body, against a flight's 50 000), memoized under the tree's fingerprint.
A name is the live link. `#address` is the deep link: `(at #address)` reads that exact version for good.

## Contracts are composed in the body
A contract is any term that must be `true`, so logic needs no kernel support. The operators are units
under `op/`, each proven by its own contract, and `(at "op/")` lists them: the memory exposes its own
proof vocabulary, and a new operator is one more landed unit.

- logic: `op/not`, `op/all`, `op/any` (and, or over a set); `if` is the lazy binary form
- sets: `(names "dir/")`, `(find "words")`, `(links "name")`, `texts`; `op/filter` with `op/among` and
  `op/not` gives intersection and difference; `op/map`, `op/first`, `op/last`, `op/key`, `op/nth`
- the leaf: `(op/holds "name")`, whether a unit stands under its own contract now (the `verify` prim on
  the unit's own contract and impl), which lifts a Lean or sh proof into a term

      (swap "mem/hello" false '(op/all op/holds (names "want/")) "every want stands")
      (swap "mem/same"  false '(op/all (fn (n) (op/among n (op/map head (find "hello")))) '("want/A" "want/B")) "...")

**Kernel:** the three judges, rule 2, and compare-and-swap. **Body:** every operator, every set, search,
links, the reflex (`bind/again`) and `tick`. Composition never enters the kernel; a composed contract that
is expensive is paid for in nodes by the reply that lands under it, so proofs stay on leaves.

Two limits, stated: a name that is also a plain word (`find`, `memory`) is cited by prose that uses the
word, which is why the operators sit under `op/`; and `op/holds` on an sh unit trusts the landing that
applied it, as `standing` does.

## One kernel change worth making (not applied)
`op/cites` and `op/pairs` spell a word-boundary match with `split`, because the body has no pattern prim.
The kernel already has that exact test, inline, where a reply touches the units it names. Naming it gives
one definition of "names" for touch and for links, and deletes two body units:

    +const cites = (text: string, n: string) =>
    +  new RegExp(`(?<![\\w/-])${n.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}(?![\\w/-])`).test(text);
     const prims = {
    +  cites: P(cites),
       ...
    -  ... (new RegExp(`(?<![\\w/-])${n}(?![\\w/-])`).test(r.reply) || ...
    +  ... (cites(r.reply, n) || ...

`links` then calls `(cites ...)`; `lab/bench/arm-r-golden/op/cites.am` and `op/pairs.am` go. Nothing else
is needed: listing is `names`, source is `text`, substring is `split`.
