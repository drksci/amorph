# colony: one struct, one rule, one loop, one cost

A design, not a result. Nothing is built or run; the seed is untested. Everything is code, so everything is verifiable.

The code is the body. The kernel is the brain stem: devices, the verify rule, the ledger. The model is a device like any other, `dev/think`, that the body calls. The model is told nothing about verification, landing or the ledger. It is given the body's language and its current state, and it thinks in that language. A thought that verifies takes effect; one that does not, does not. The consequence reaches the model only as the next state it is shown.

## The core

1. **One struct.** A unit is `(u name contract impl)`, all code. Laws, thoughts, memory, the prompt builder, abbreviations and food are units.
2. **One rule.** A reply lands if and only if every contract standing in the tree it makes verifies. All of it or none.
3. **One loop.** Code in, `dev/think`, code out. The output is code the kernel runs, not a list of ops: an anonymous function, a fold over the tree, a verify and then a swap. Any unit may open a path with `think`; paths run async over one tree.
4. **One primitive touches code.** `(swap name was contract impl)` replaces the unit `name` only if it is still the version at address `was` (`false` for a new one). Three arguments keep the contract; two remove the unit. A stale swap fails, so concurrent paths cannot clobber each other. There is no `put`, no patch and no apply step.
5. **One cost.** Every call and every node evaluated debits its real price from one ledger. Only verified food credits it. At zero, no path opens.

Everything above the kernel is grown from three lines. There are no comments: the reader drops them, so no contract can see them. English inside a string cannot be refused; it costs tokens.

## Contracts

A contract is a term that must be true, or `(lean "claim")`, checked by Lean against sources outside the tree. It may name its own unit.

- **Amending** a standing contract needs, in the same reply, a unit `was/<name>/<old address>` holding the old contract and a reason. Those are never removed.
- **Vacuity.** `true` is legal: a thought needs no more. It buys nothing: nothing protects that unit from the next swap. No seed contract demands more, since that would forbid plain data. The run reports which landed contracts reject a mutant, as session run 2's H4 did.
- **Shorthand.** A word is an abbreviation and evaluation is its expansion; its contract says the short call equals the long form on a witness. Output tokens cost five times input, so the ledger selects a terser dialect, and shows when it gets too terse to be understood.

Unswappable, under `env/`: the system prompt, the food and its prices, the ledger's mirror. The kernel also refuses any `tool/` path and any `.ts` beyond the pinned host: either runs outside the tree today (`kernel.ts:136`) and could write the ledger.

## The seed

```
(u turn (= (head (head (trace "turn"))) 'ok) (think "main" "haiku" view))
(u view (= (str view) view) (str (hash "view") (text "view") (food) (text "back/main") "(_)"))
(u each (= (each (fn (x) (+ x 1)) (list 1 2)) (list 2 3)) (fn (g l) (if (= (len l) 0) (list) (cons (g (head l)) (each g (slice l 1))))))
```

`turn` is the paths in flight. `view` is what a path is shown: its own address and source, the food, what the last reply came to, a hole. Memory, attention, forgetting, more paths and a dialect are not given.

## The system prompt

Fixed and code only. It is the body's language, not instructions: the vocabulary and four utterances.

```
'(u name contract impl)
'((swap name was contract impl) (swap name was impl) (swap name was) -> step)
'((text name) -> source)
'((names) -> (name ...))
'((hash name) -> #address)
'((think path model code) -> step)
'((verify name contract impl) -> (ok value) or (error why))
'((food) -> ((name price contract) ...))
'((energy) -> number)
'((price model) -> (in out))
'((clock) -> number)
(swap "double" false '(= (double 2) 4) '(fn (x) (* x 2)))
((fn (new) (if (= (head (verify "double" '(= (double 2) 4) new)) 'ok) (swap "double" #5f1c9e new) (swap "note/1" false 'true '(double failed)))) '(fn (x) (+ x x)))
(each (fn (n) (if (= (slice n 0 5) "note/") (swap n (hash n)) (list))) (names))
(list (swap "succ" false "fun n => n + 1") (think "sub" "opus" (str (text "dist") "(_)")))
```

The second verifies before it swaps, the third forgets every note, the fourth offers a Lean body to food and opens a dearer path.

## Call 1, abridged

After the system prompt, what `view` renders:

```
#9c41e0
(u view (= (str view) view) (str (hash "view") (text "view") (food) (text "back/main") "(_)"))
((dist 1500 (lean "dist : Pos → Pos → See → Option Nat" "dist (0,0) (2,0) open3 = some 2"))
 ...47 more)
()
(_)
```

Food is a type and a few cases; the hidden claim runs on mazes drawn from the reply's address. A reply that did not land leaves `(b why)` in `back/<path>`.

## Cost

List price: Haiku 5.5 at $0.10 in, $0.50 out per million tokens; Opus 5.5 at $4 and $20. A cached reply is debited what it cost when real. Food is 40 standard and 8 frontier contracts, each paid once, so an arm cannot spend more than its endowment plus what it ate. We chose the food; nothing scores how it is eaten.

## Build

| file | lines | what |
|---|---|---|
| `kernel.ts`: `swap`, rule 2 | 45 | every contract checked per reply, Lean ones through the existing REPL; `was/`; `env/` fixed; no host code |
| `kernel.ts`: `live` | 45 | run each reply as it arrives; log arrival order for replay |
| `kernel.ts`: devices | 45 | `think`, `verify`, `food`, `energy`, `price`, `clock` (replies landed); the ledger; model in the cache key |
| `lab/neural-api.mjs` | 10 | system prompt from `env/sys`; usage reported |
| `lab/colony/`, `tests/golden.sh` | 220 | seed, `env/sys`, food, frozen view, `run.sh`, stand-in checks |

## The run

| arm | starts with |
|---|---|
| grown | the seed |
| library | the seed, with today's `*.am` words present as units nothing reaches |
| frozen | a hand-written narrow view whose contract pins it |

Each arm has 30 seed calls of energy and stops at zero, an empty field, 100 Haiku-equivalent calls, or 15 calls with nothing eaten. Under $2 in all, with at most 4 Opus calls outside. Reported: food eaten; energy per food over time; swaps of `view` that stayed; paths opened.

**Pilot gate.** Ten calls on the grown arm must show one reply that lands and one food unit verified. If not, the system prompt gets more utterances, still code, once. If it fails again the grown arm is not run.

## Top risk

The model does not infer what to do. A vocabulary, four utterances and a hole may draw prose, or Lean alone, and neither lands. If it does eat, standard food pays without growth, so it may never change itself. Either outcome is reported as it ran.
