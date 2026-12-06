# colony: one struct, one rule, one loop, one cost

A design, built in `body/` (beside `organism/`, whose kernel is unchanged) and checked with stand-ins; no real model call has been made, so this is not a result. Everything is code, so everything is verifiable. Where the build had to choose, the choice is marked **decision**; what differs from the text above it is listed under "As built".

The code is the body. The kernel is the brain stem: devices, the verify rule, the ledger. The model is a device like any other, `dev/think`, that the body calls. The model is told nothing about verification, landing or the ledger. It is given the body's language and its current state, and it thinks in that language. A thought that verifies takes effect; one that does not, does not. The consequence reaches the model only as the next state it is shown.

## The core

1. **One struct.** A unit is `(u name contract impl)`, all code. Laws, thoughts, memory, the prompt builder, abbreviations and food are units.
2. **One rule.** A reply lands if and only if every contract standing in the tree it makes verifies. All of it or none.
3. **One loop.** Code in, `dev/think`, code out. The output is code the kernel runs, not a list of ops: an anonymous function, a fold over the tree, a verify and then a swap. Any unit may open a path with `think`; paths run async over one tree.
4. **One primitive touches code.** `(swap name was contract impl)` replaces the unit `name` only if it is still the version at address `was` (`false` for a new one). Three arguments keep the contract; two remove the unit. A stale swap fails, so concurrent paths cannot clobber each other. There is no `put`, no patch and no apply step.
5. **One cost.** Every call and every node evaluated debits its real price from one ledger. Only verified food credits it. At zero, no path opens.

Everything above the kernel is grown from two units. There are no comments: the reader drops them, so no contract can see them. English inside a string cannot be refused; it costs tokens.

## Contracts

A contract is a term that must be true, or `(lean "claim")`, checked by Lean against sources outside the tree. It may name its own unit.

- **Amending** a standing contract needs, in the same reply, a unit `was/<name>/<old address>` holding the old contract and a reason. Those are never removed.
- **Vacuity** (decision 3: vacuous contracts allowed; the run reports which contracts reject a mutant). `true` is legal: a thought needs no more. It buys nothing: nothing protects that unit from the next swap. No seed contract demands more, since that would forbid plain data. The run reports which landed contracts reject a mutant, as session run 2's H4 did.
- **Shorthand.** A word is an abbreviation and evaluation is its expansion; its contract says the short call equals the long form on a witness. Output tokens cost five times input, so the ledger selects a terser dialect, and shows when it gets too terse to be understood.

Unswappable, under `env/`: the system prompt, the food and its prices, the ledger's mirror. The kernel also refuses any `tool/` path and any `.ts` beyond the pinned host: either runs outside the tree today (`kernel.ts:136`) and could write the ledger.

## The seed

```
(u turn (= (head (head (trace "turn"))) 'ok) (think "main" "haiku" view))
(u view (= (str view) view) (str (text "back/main") (let (go (fn (self ns) (if (= (len ns) 0) "" (str "\n" (at (eval (read (head ns)))) (self self (slice ns 1)))))) (go go (names "sense/"))) "\n(_)"))
```

and `back/main.am`, the kernel's record of the last reply, `()` at first. `turn` is the paths in flight. `view` is what a path is shown: that record, then what each slot under `sense/` dispatches to (there are none), then a hole. Everything else the body may need is left for it to grow, because growing it is what the run is meant to elicit.

**Decision (primitives only).** The seed holds the primitives and nothing a body could build from them. The kernel, the brain stem, keeps the devices (`names`, `text`, `hash`, `swap`, `think`, `verify`, `food`, `energy`, `price`, `clock`, `touched`) and one generic mechanism, the vtable: `(at #address)` runs the code at an address, so any directory of slots whose impls are `#address`es is dispatched through by whoever evaluates it, and switching a slot is a compare-and-swap. Every blob a step writes is kept under `.amorph/blob`, so an old address stays runnable after its path moves on. The one primitive sense is the raw outcome of the last reply, which the kernel writes after each reply to `back/<path>` as data, `((said reply) (took landed | (bounced why)) (value v) (effect (name #address | removed) ...) (paths (p model) ...))`. `value` is what the reply evaluated to, one value per term, cut at 2,000 characters with its whole length. Without it nothing could be learned: a reply that asks `(food)` or `(names)` sees the answer only there. `(touched)` is the other raw fact: for each unit, the call at which a reply last named it or cited its address, landed or not, listed by name. The kernel orders nothing by it. `env/laws.am`, which no reply can swap or amend, holds one law: the value of `view` still contains the text of `back/main`, so the body may rewrite how it sees but cannot blind itself to the outcome of what it did. The model is never told what any of it is.

**What the body may grow** (not seeded; the run measures whether it does):
- **Senses.** A slot `sense/<name>` holding the `#address` of code: a tree of names with their addresses, a status line, the food in slices, the last record condensed. The seed's `view` already shows whatever `sense/` dispatches to. Nothing in `at` is particular to `sense/`, so an `act/` or a `ws/` can be dispatched the same way. This is how interfaces and contracts that can be attached, mutated and added are realised.
- **A workspace.** Thoughts as units under a directory such as `ws/`, a sense that shows the most recently touched ones (an LRU built on `(touched)`, bounded only by what the body will pay to be shown every call), consolidation by a thought that folds others under a contract that what it cites exists, and fading by letting a thought drop out of that sense while it stays in the tree, addressable.
- **Kinds of thought.** A kind is itself a unit, a contract on its thoughts (a chunk: a body that is a list of `#address`es that all exist), and may cite a parent kind whose contract it implies; a thought declares its kind by address.
- **References.** `refs` (what a unit names; organism's `refs.am` did it with `trace`) and `callers` (the units that name it) are words over `text`, `names` and `trace`, and lookup by address is `at`.
- **Habits and reflexes.** A concept, habit or reflex is remembered as code other code can find and link to: a reflex is a unit that `turn` (or another unit) calls unconditionally, a habit one reached often.

## The system prompt

Fixed and code only, sent as the API's `system` field (`body/env/sys`; `lab/neural-api.mjs` sends the file `AMORPH_SYSTEM_FILE` names). It is the body's language, not instructions: thirteen signatures and five utterances.

```
'(u name contract impl)
'((swap name was contract impl) (swap name was impl) (swap name was) -> step)
'((text name) -> source)
'((names) (names prefix) -> (name ...))
'((hash name) -> #address)
'((think path model code) -> step)
'((verify name contract impl) -> (ok value) or (error why))
'((food) -> ((name price contract) ...))
'((energy) -> number)
'((price model) -> (in out))
'((clock) -> number)
'((touched) -> ((name tick) ...))
'((at #address) -> value)
(swap "double" false '(= (double 2) 4) '(fn (x) (* x 2)))
((fn (new) (if (= (head (verify "double" '(= (double 2) 4) new)) 'ok) (swap "double" #829366d318a663ec4fd608e2d4e2ab34fc0711b7 new) (list))) '(fn (x) (+ x x)))
((fn (go) (go go (names))) (fn (self ns) (if (= (len ns) 0) (list) (cons (if (= (slice (head ns) 0 3) "sq/") (swap (head ns) (hash (head ns)) '(fn (x) (* x x))) (list)) (self self (slice ns 1))))))
(think "sub" "haiku" (str (text "double") "(swap \"double\" " (hash "double") " (_))"))
(list (swap "code/clock" false 'true '(list 'clock (clock))) (swap "sense/clock" false 'true (read (str "#" (address "(u code/clock true (list (quote clock) (clock)))\n")))))
```

**Decision 5 (neutral utterances).** The five are: a new unit; a lambda that verifies, then swaps; a function mapped over `(names)` that swaps several units (by self-application, since the seed has no `each`); a sub-path opened with a model argument, asked to answer with a swap; and a sense built by two swaps, code and a slot holding its address. The last illustrates building one without seeding one. None forgets notes and none names Opus: the signatures already expose models and prices. **Decision 1 (literal addresses).** Compare-and-swap takes a literal 40-hex address (the second utterance holds the real address of the first's unit). The seed's view no longer lists every unit's address: `(hash name)` gives it, and a sense may show it.

## Call 1

After the system prompt, what `view` renders on the first call of the grown arm, in full:

```
()

(_)
```

On the next call the first line is the record of that reply, for instance `((said "(food)") (took landed) (value (cut "(((neighbours 1500 (lean ..." 7175)) (effect) (paths))`, or `((said "(swap \"a\" false 'true 2)") (took (bounced (stale "a" #8cd7a01a...))) (value ((swap "a" false true 2))) (effect) (paths))` when a swap was stale. A sense the body adds shows on the lines after it.

**Decision 2 (food).** Food is a type and two cases, with no description, and reaches the model only as the value of `(food)`: `((name price contract) ...)`, a contract being `(lean "name : type" case case)`. `open3` is the open 3 by 3 grid and `cut3` the same with cell (1,0) walled off; both are defined in every Lean check. The cases were computed by the reference implementations (`lab/colony/food.sh`), shown through a projection (`.length`, `.contains`, `.head?`) where more than one answer is right, and are checked with every food contract. The hidden claim (`body/env/claims.am`) runs on mazes drawn from the unit's address. A Lean unit is a string; the Lean units it names are defined before it in the same check, so food may be built from food.

## Cost

List price: Haiku 5.5 at $0.10 in, $0.50 out per million tokens; Opus 5.5 at $4 and $20. A cached reply is debited what it cost when real. Food is 40 standard and 8 frontier contracts, each paid once, so an arm cannot spend more than its endowment plus what it ate. We chose the food; nothing scores how it is eaten.

## Build

**Decision 4.** Kernel growth of about 135 lines was accepted; it came to more (below).

| file | lines | what |
|---|---|---|
| `body/kernel.ts` | 882 (organism's 665: +236, -19) | a copy of `organism/kernel.ts`, every change marked `body:`: units (`.am` decode means the impl), `swap` with compare-and-swap and `was/`, rule 2 over unit, food and `env/laws` contracts (Lean through the existing REPL, one cached command per contract), `verify`, `at` (run the code at an address; every written blob kept), `names` under a directory, the ledger (`.amorph/ledger.tsv`, mirrored read-only at `env/ledger.am`), `think` (cache keyed by model and prompt, tokens kept), `food`, `energy`, `price`, `clock`, `touched`, the raw record in `back/<path>`, the `live` loop with its arrival log and `AMORPH_REPLAY`; no `put`, no `.ts` or `codec/` decoded, no `tool/`, `env/` or `back/` swapped |
| `body/amorph` | 6 | the launcher; Lean food is checked in `organism/lean` unless `AMORPH_LEAN_DIR` says otherwise (nothing of it copied) |
| `body/` seed and `env/` | 2 units (`turn`, `view`); `env/sys` 18 terms; `env/food.am` 49; `env/claims.am`, `env/prices.am`, `env/laws.am` (one law), `env/ledger.am`; `back/main.am` | |
| `lab/neural-api.mjs` | +7 | `AMORPH_SYSTEM_FILE` as the system field; `AMORPH_USAGE_FILE` gets the usage line; unset, unchanged |
| `lab/colony/` | `run.sh` 89, `report.mjs` 60, `food.sh` 90 | the harness (the frozen arm's laws written in it), its measures, the food generator |
| `tests/golden.sh` | +68 | stand-in checks (below) |

## The run

| arm | starts with |
|---|---|
| grown | the seed |
| library | the seed, with today's `*.am` words present as units nothing reaches |
| frozen | the seed, with two more laws it cannot amend: `view` stays at its seed address and `sense/` stays empty, so it may grow words but not senses |

Each arm has 30 seed calls of energy and stops at zero, an empty field, 100 Haiku-equivalent calls, or 15 calls with nothing eaten. Under $2 in all, with at most 4 Opus calls outside. Reported: food eaten; energy per food over time; swaps of `view` or `sense/` that stayed; paths opened; units over time, contracts and depth of unit references, so what of the list above the body grew can be read off its tree.

**Pilot gate.** Ten calls on the grown arm must show one reply that lands (and swaps a unit) and one food unit verified. If not, the system prompt gets more utterances, still code, once. If it fails again the grown arm is not run.

## Top risk

The model does not infer what to do. A vocabulary, five utterances, an empty record and a hole may draw prose, or Lean alone, and neither lands. If it does eat, standard food pays without growth, so it may never change itself. Either outcome is reported as it ran.

## As built

Checked with stand-ins only (`tests/golden.sh`): swap is compare-and-swap and a stale swap bounces with the address that stands; a reply lands all or none; a contract changes only with its `was/` record, which is never replaced; no reply can write the ledger, `env/` or `back/`; a `tool/` path, a `.ts` unit and a `.ts` or `codec/` in the tree are refused; food is credited once, only when it verifies; with the real toolchain, food fails on a wrong case and on its hidden claim, and a Lean unit may call another; two paths run in flight together and a fresh copy replays the run exactly from the arrival log and the kept replies, with no call; the seed's view is the record, the senses and a hole; a reply sees what the reply before it evaluated to; a sense can be added by a swap of a slot and shows in the next view, and the body cannot remove the record from its view; `(touched)` names the call at which each unit was last named; the stand-in pilot passes its gate. Where the build departs from the text above:

- **Food count.** `organism/maze` holds 41 standard claims (12 Curriculum, 26 Study, 3 Tasks), not 40; all 41 are food, at 1500 each, and the 8 frontier at 6000. Energy is in micro-dollars, the ledger's unit.
- **The seed is two units.** After several rounds the seed was cut back to primitives (decision, above): no seeded senses, `each`, tree, status, food listing or workspace. Added for it: the vtable primitive `at`, `names` with a directory, `(touched)`, the reply's value in the record, and every written blob kept in `.amorph/blob`. The seed's `view` shows no addresses (decision 1) and no food (decision 2); both are a device call away.
- **`back/<path>`** holds the raw record `((said ...) (took ...) (value ...) (effect ...) (paths ...))`, not `(b why)`; `took` is `landed` or `(bounced why)`, and why is a struct: `(stale name #now)`, `(contract name why)`, `(amend name was/...)`, `(refused name)`, `(error message)`, `(read message)`.
- **The amend record** is a unit `was/<name>/<old address>` whose impl is `(old-contract reason)`. Removing a unit whose contract is not `true` needs one too.
- **The hidden claim's maze seed** is the unit's address, not the reply's, so a contract re-checked later checks the same mazes.
- **Lean checks are free.** Only model calls (at list price) and nodes (0.001 micro-dollars each, `env/prices.am`) are debited; Lean runs locally.
- **Caps per run.** The call cap and the count of calls with nothing eaten are per run of the live loop; energy and spend carry over. 100 Haiku-equivalent calls is a spend cap of 100 seed calls; Opus is capped at 4 in all by the harness. A seed call is priced from the seed's first prompt at 4 characters a token and 300 tokens out.
- **verify** tries the unit in the tree and takes it back; trials run one at a time, but other parts of the same reply evaluated at that moment can see the trial.
- **Kernel size** is +236 lines, not about 135.
- **The frozen arm** is the seed under two more laws, not a hand-written narrow view: with the seed already minimal, what is frozen is its perception.

