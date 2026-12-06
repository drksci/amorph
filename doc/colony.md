# colony: one struct, one rule, one loop, one cost

A design, not a result. Nothing is built or run; the seed is untested. Earlier versions of this file shipped today's machinery as the seed, then a ten-term seed with five structs, a prose manual and a separate law channel. The user distilled it: everything is code, so everything is verifiable. This version keeps only what follows from that.

## The core

1. **One struct.** A unit is `(u name contract impl)`, all code. A law is a unit whose contract is the point. A thought, a memory, the prompt builder, an abbreviation and food are units. `(u name impl)` is the condensed form: a new implementation under the contract already standing.
2. **One rule.** A step lands if and only if the contract of every unit it emits, and every standing contract, verifies in the tree it makes. Nothing else is trusted.
3. **One loop.** Code in, model, code out. Any unit may open such a path with `ask`. Paths run async over one shared tree, and each reply lands on arrival as one whole-or-nothing step.
4. **One cost.** Every call and step debits its real price from one ledger. Only verified food credits it. At zero, no path opens.
5. **The kernel** is the devices (files, model paths, clock, ledger, verify) and rule 2. Everything above is grown from a two-line seed.

No comments anywhere: the reader drops them, so no contract can see them. A string is code, so English inside one cannot be refused by syntax; it costs tokens.

## Contracts

A contract is a term that must be true, or `(lean "claim")`, checked by Lean against pristine sources outside the tree. It may name its own unit: `(u double (= (double 2) 4) (fn (x) (* x 2)))`.

- **Swapping.** `(u name impl)` lands if everything still verifies.
- **Amending.** Changing a standing contract needs, in the same step, a unit `was/<name>/<old address>` holding the old contract and a reason. Those are never removed. Session run 1 showed what immutable laws cost; run 2 showed amendment used once, correctly.
- **Vacuity.** `true` is a legal contract: a thought needs no more. It buys nothing, since nothing then protects the unit from the next edit. No seed contract demands more, because a rule that every contract reject a mutant would forbid plain data. The run reports, as session run 2's H4 did, which landed contracts reject at least one mutant of their unit. The organism may emit its own standing unit that demands it.
- **Shorthand.** A word is an abbreviation and evaluation is its expansion. Its contract says the short call equals the long form on a witness. Output tokens cost five times input, so the ledger selects a terser dialect, and also shows when the model stops understanding it.

Environment-owned, under `env/`, fixed in every step: the system prompt, the food units and their prices, the ledger's mirror. One kernel refusal besides: no path under `tool/` and no `.ts` beyond the pinned host, since either runs outside the tree today (`kernel.ts:136`) and could write the ledger.

## The seed

```
(u turn (= (head (head (trace "turn"))) 'ok) (ask "main" "haiku" view))
(u view (= (str view) view) (str (text "view.am") (text "env/food") (text "back/main") "(_)"))
```

`turn` says which paths are in flight; its contract is that it still evaluates. `view` is what a path is shown: its own source, the food, what the last reply came to, and a hole. Memory, attention, forgetting, more paths and a dialect are not given.

## The system prompt

Fixed, environment-owned, code only. It is the device interface and three worked replies, and it replaces both a manual and the sentence `lab/neural-api.mjs` sends today.

```
'(u name contract impl)
'(u name impl)
'((text path) -> source)
'((names) -> (path ...))
'((hash path) -> #address)
'((put path source) -> step)
'((patch path old new) -> step)
'((ask path model code) -> step)
'((verify name contract impl) -> (ok value) or (error why))
'((food) -> ((name price contract) ...))
'((energy) -> number)
'((price model) -> (in out))
'((clock) -> number)
(u double (= (double 2) 4) (fn (x) (* x 2)))
(if (= (head (verify "double" '(= (double 2) 4) '(fn (x) (+ x x)))) 'ok) (u double (fn (x) (+ x x))) (u note true '(double failed)))
(list (u note true '(dist needs a search)) (ask "sub" "opus" (str (text "dist.am") "(_)")))
(u succ "fun n => n + 1")
```

A reply is any term over these. It may read, verify before it emits, write a unit for a later path, or open a path to a cheaper or dearer model, all in one reply. It sees what it read only on a later call, through a view that shows it.

## Call 1, abridged

After the system prompt, the whole of what `view` renders:

```
(u view (= (str view) view) (str (text "view.am") (text "env/food") (text "back/main") "(_)"))
((dist 1500 (lean "dist : Pos → Pos → See → Option Nat" "dist (0,0) (2,0) open3 = some 2"))
 (keyDoors 60000 (lean "keyDoors : Pos → Pos → List Pos → List Pos → See → Option Nat" ...))
 ...46 more)
()
(_)
```

Food is a type and a few cases over public mazes. The hidden claim runs on mazes drawn from the reply's address. A bounce comes back as `(b why)` in `back/<path>`.

## Cost

Energy is millionths of a dollar at list price: Haiku 5.5 at $0.10 in, $0.50 out per million tokens; Opus 5.5 at $4 and $20. A cached reply is debited what it cost when real. Food is 40 standard and 8 frontier contracts, each paid once, at one price level (3 seed calls; 1.5 Opus calls). Energy is conserved, so an arm cannot spend more than its endowment plus what it ate. We chose the food and its price; nothing scores how it is eaten.

## Build

| file | lines | what |
|---|---|---|
| `kernel.ts`: `u` and rule 2 | 40 | the form; every unit's contract checked each step, Lean ones through the existing REPL and cache; the `was/` record; `env/` fixed; no host code |
| `kernel.ts`: `live` | 45 | start `ask`s unawaited, land each reply, write `back/<path>`; log arrival order and follow it on replay |
| `kernel.ts`: devices | 50 | `ask`, `patch`, `verify`, `food`, `energy`, `price`, `clock` (steps landed, so replay is exact); usage per call, model in the cache key, the ledger, payout when a food unit first verifies |
| `lab/neural-api.mjs` | 10 | system prompt read from `env/sys`; usage to a file |
| `lab/colony/` | 180 | the seed, `env/sys`, food drawn with its cases, the frozen view, `run.sh` with the pre-registration |
| `tests/golden.sh` | 40 | stand-in checks |

## The run

| arm | starts with |
|---|---|
| grown | the seed |
| library | the seed, with today's `*.am` words present as units nothing reaches |
| frozen | a hand-written narrow view whose contract pins it |

Each arm has 30 seed calls of energy and stops at zero, an empty field, 100 Haiku-equivalent calls, or 15 calls with nothing eaten. Under $2 in all, with at most 4 Opus calls outside to audit the seed, read what landed, and write it up.

**Pilot gate.** Ten calls on the grown arm must show a reply that parses and lands, and one food unit verified. If not, the system prompt gets more worked replies, still code, once, and that is reported. If it fails again the grown arm is not run.

Reported per arm: food eaten, frontier separately; energy per food over time; edits to `view` that stayed; paths opened; contracts that reject a mutant.

## Top risk

The model does not infer what to do. Thirteen signatures, four examples and a hole, with no sentence saying what any of it is for, may draw prose, or Lean alone, and both bounce. If it does eat, standard food pays without growth, so it may never change itself. Either outcome is reported as it ran.
