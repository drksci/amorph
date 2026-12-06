# primitives: one node, one read, one run, one change

A proposal after ten pilots (`lab/JOURNAL.md` E9 and after). Nothing here has been run.

The body speaks code, reads its world and eats when hungry. It never swapped a unit, and it loops at its five-record horizon. Two causes: the tree has five node formats (units, quoted lists, raw Lean, a log, a system file with `;; <` markers) and eleven devices to read them; and the same question returns the same answer in full, every time.

## The primitives

1. **node** `(u name contract impl)`: every path holds one. A directory is the node whose impl is `((child #address) ...)`.
2. **read** `(at x)`: a name or an `#address` gives the node, as a term.
3. **run** `(eval term)`: a node evaluates to the value of its impl.
4. **change** `(swap name was impl)`: compare-and-swap; it lands only if every contract standing in the tree still holds, all or none.
5. **think** `(think path model term)`: the one device that leaves the tree; the reply is a term, run, and recorded as a node.
6. **cost**: every token and every node evaluated debits `env/ledger`; only a food hole filled credits it.
7. **habituation**: a value the record already holds is recorded as its address, not its content.

## The one node

`(u name contract impl)` is data (a term `at` returns), code (`eval` runs its impl) and its own description (the contract is what it claims of itself, checked on every change). Leaves are numbers, strings, symbols, `#address`es and the hole `(_)`. Every file becomes this:

| today | as a node |
|---|---|
| `env/prices.am`, `env/ledger.am`, `env/claims.am` (quoted lists) | `(u env/prices true '(...))`, read with `at` |
| `env/laws.am` | `(u law/view <the law> true)`: a law is a contract with nothing under it; rule 2 already checks it |
| `env/food.am`, the `(food)` device | `(u food/neighbours (lean "neighbours : Pos → See → List Pos" case case) (_))`: food is a unit whose impl is a hole. Its price sits in `env/prices` |
| `env/lean` (one 3,326-character Lean file) | 13 units `(u lean/step (lean "step : Pos → Nat → Pos") (lean "def step ..."))` |
| `back/main.am` (a log of lines) | one node per turn, `back/main/<tick>`, impl the quoted record; `back/main/` is a directory |
| `env/sys` with `;; <` turns | a unit `sys`; earlier turns are terms `(turn seen said)` in its value |

**Lean** is the only foreign text, always a string leaf inside `(lean "...")`, a form whose value is the checker's verdict. A Lean definition is a unit: contract its type, impl its definition; the Lean units it names are defined before it, as the kernel already does for food. Pilot 3 died not seeing `Pos` and `See`; as nodes, `(at "lean/See")` is one read.

**Eating is changing itself.** Hunger is holes in the body. `(swap "food/neighbours" #was "def neighbours ...")` is the same act as rewriting `view`.

## What falls out

- **Perception** is `eval`: what a path is shown is the value of `view`, what it learns is the value of its reply. Action is that same evaluation containing a swap that lands.
- **Self-knowledge.** `(at "")` is the body: names with addresses. `(at "view")` is its eye, `(at "sys")` its language, `(at "env/ledger")` its energy, `(at "back/main/")` its past, `(at "law/")` what it cannot do. `text`, `names`, `hash`, `food`, `energy`, `price`, `clock`, `touched` and `verify` go: eight are `at` on a node, and a trial is a swap that bounces. The system prompt drops from thirteen signatures to four. One thing stays unperceived: `kernel.ts`.
- **Perception of change.** A directory's address changes when anything under it does, so with habituation re-reading the world shows only what moved.
- **Memory** is the tree. What is in view is rented on every call (input tokens); what is in the tree is free until read.
- **Attention** is `sense/`: slots holding addresses that `view` dispatches through, as built.
- **Vocabulary** is naming an address. Output costs five times input, so a short name pays for itself on its second use.
- **Stable memory** is `sys`, the value of body code. An unchanging prefix is billed at the cached price, so what the body settles on is cheaper to keep than what it holds in view. Law: `sys` still contains the node shape.

## The force

Three candidates were judged.

- **Repetition costs more.** A tax with a rate we pick; the body feels less energy and no reason.
- **Novelty pays.** It breaks "only verified food credits" and pays for junk.
- **Habituation.** No rate, no ledger line: a content-addressed log stores the same value once. The first time a reply's value occurs on a path its record holds the content; after that, `(value #3fa2...)`. The repeat is cheaper and says nothing.

Habituation is the least contrived, and it points at the body. Asking again, even `(at #3fa2...)`, returns the same address. The only way to have that content in view again is structural: bind it to a slot (`(swap "sense/laws" false #3fa2...)`, which `view` dereferences and the ledger charges every call), rewrite `view`, or name it as a unit. Evaluation inside `view` is not a reply, so it is not habituated. A second look at anything requires changing itself, and holding it has rent. The period-6 loop cannot repeat as it was: the second pass shows five replies that returned addresses.

Risk: the model may not infer that an address must be bound, and flail. Pilot A tests that.

## Kernel changes, smallest first

About 40 lines of `body/kernel.ts`, 2 of `lab/neural-api.mjs`.

1. **Habituation** (about 6): keep the set of value addresses per path; the record writes a value already in it as its address. Pilot A needs only this.
2. **`at` reads** (about 10): a name gives the unit's term, a prefix ending `/` gives `((name #address) ...)`, an address gives the term kept there. Running is `eval`. The nine devices are at first only deleted from `sys`.
3. **Food and Lean as nodes** (about 12): `foods()` lists `food/`; a food is eaten when its impl is no longer a hole; contracts under `food/`, `lean/`, `law/` cannot be amended; `env/*` rewritten as units.
4. **The record as nodes** (about 6): write `back/<path>/<tick>`; the seed `view` reads the last five.
5. **`sys` as a unit** (about 6, and 2): `think` sends the value of `sys`; `(turn seen said)` terms replace the `;; <` split; cached tokens are debited at the cached price.

## Next three pilots

Sonnet 5.5, 40 calls each, at most $0.30.

- **A. Habituation alone** (change 1; pilot 5's endowment). Signal: a landed swap of `sense/*`, `view` or any unit by call 20, and fewer repeated replies than pilot 5. Failure: it keeps asking and receiving addresses.
- **B. One shape** (changes 2 to 4; pilot 3's endowment). Signal: after `(at "")` shows `food/` holes, a swap into one before energy falls to 40%; no bounce naming `Pos` or `See`; one food eaten.
- **C. `sys` as body** (change 5, on B, three times the endowment). Signal: a swap of `sys` or a unit the body named that a later reply uses, still standing at the end, and input tokens per call lower after it than before.

## As built (changes 2 to 4, in `body/`)

Layout, a body's filesystem; all of it units `(u name contract impl)` read with `at`:

| path | what | swappable |
|---|---|---|
| `dev/think` | documents the model device | no |
| `proc/ledger`, `proc/price/<model>`, `proc/price/food` | kernel-written state: energy and clock, prices, the food prices | no |
| `etc/law/<name>` | a law is a contract (impl `true`), checked on every landing and verify | no |
| `etc/claims`, `etc/sys` | the hidden Lean claims; the system prompt (the one plain-text file) | no |
| `var/log/<path>` | the append-only record, as before | no |
| `lib/lean/<def>` | 13 maze Lean definitions, contract the type, impl `(lean "source")`; `verify` assembles the prelude (See, open3, cut3) from them | no |
| `food/<name>` | contract `(lean type case case)`, impl the hole `(_)`; eaten by a swap that fills it and keeps the contract, credited once | fill only |
| anywhere else, `sense/` | the body's own | yes |

`at` reads (a name: the unit; `"dir/"` or `""`: `((child #address) ...)`; `#address`: the term kept there), `eval` runs (a unit evaluates to its impl). `amorph` and `kernel.ts` are not in the world. Thirteen devices left `etc/sys`; the kernel still has them (`names`, `text`, `hash`, `energy`, `clock`, `price`, `touched`, `verify`), except `food`, which is gone. Change 5 (`sys` as a unit) and the record as nodes (change 4) are not built.
