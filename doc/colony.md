# colony: one program, grown from a seed, speaking only code

A design, not a result. Nothing here is built or run, and the seed is untested. "Colony" is a working name: there are no cells or copies, only one tree with several thoughts in flight.

**Changed, and why.** Version 1 shipped today's machinery as a rewritable seed. Version 2 cut the seed to four terms and made a reply an edit script, but kept a prose manual (`env/ops`), a prose system prompt in the wiring, comment headers, and a raw-text reply shape. The user's rule since: no input or output is anything other than valid code, which may be condensed shorthand; paths talk to each other and to the model in typed structs. So this version has no prose anywhere in the loop. The manual is replaced by signatures and a recorded exchange, both code. Everything that flows is one of five structs with one-letter tags. Kept: one tree, one energy pool, async paths, the kernel-owned ledger, food checked outside, the host-code ban, the economics.

## 1. The mechanism

The backbone is the kernel and its devices: files, model paths (`dev/neural/<name>`), the food device, the ledger, the law gate. Above it is a seed of ten one-line terms. A path's prompt is a code file rendered from structs, ending in a term with a hole. The reply must read as terms that fill the hole, or it bounces as a struct. Each reply lands on arrival as one whole-or-nothing step, gated by the laws. Every call is debited in measured tokens from a ledger the tree cannot write, credited only when the environment's Lean check passes a food contract. Prompt building, memory, forgetting, more paths and a terser dialect do not exist until the organism writes them. Nobody scores what it writes.

## 2. The structs

These are the only data that flows, between paths and between tree and model. Each is a term whose head is a word in the tree, so a struct is a call: evaluating it gives the puts that enact it.

| struct | is | evaluates to |
|---|---|---|
| `(t from to about body)` | a thought | a put at `t/<its address>`; `body` is a term |
| `(o name lean)` | an implementation offered to a contract | a put to `dev/food`; the answer goes to `back` |
| `(c name claim)` | a contract the organism attaches | a put at `law/<name>.am` |
| `(e path old new)` | an edit: one span replaced | a put, or a failure if `old` is not there exactly once |
| `(b path why)` | a bounce | written to `back` by `apply`, never by a reply |
| `(f name price type cases)` | food: a contract with a price | posted by the environment only |

`put` itself remains available: `(put path text)` writes a unit, `(put path false)` removes one. A path is opened by an `e` on `turn.am`.

Working memory is the set of files under `t/`. Forgetting is whatever removes them. An error is a `b`. The environment answers an offer in the same language: `(ate dist 1500)` or `(b "dist" "<Lean's message>")`.

**Is it bytecode?** In effect. The kernel compiles a term to position-coded bytecode and addresses it by that, so a reply is the source of a program whose value is a list of puts. The model writes source; the README records what emitting trees cost.

**What counts as code.** A comment parses, but the reader drops it, so no check can see it: it is not code here. The seed and `env/` hold none, and `law/canonical.am` requires every `.am` file to equal the printed form of its own parse, which leaves comments nowhere to be and fixes one spacing. A string is a term, so English inside a string cannot be forbidden by syntax. It costs tokens; the ledger is the only thing against it. Messages from Lean and the kernel are carried as strings inside `b`.

## 3. The seed

```
kinds.am  '((t from to about body) (o name lean) (c name claim) (e path old new) (b path why) (f name price type cases))
t.am      (fn (f to a x) (put (str "t/" (address (show (list f to a x)))) (show (list 't f to a x))))
o.am      (fn (n l) (list (put "dev/food" (show (list 'o n l))) (fn () (put "back" (text "dev/food")))))
c.am      (fn (n claim) (put (str "law/" n ".am") (show claim)))
e.am      (fn (p a b) (let (s (split (text p) a)) (if (= (len s) 2) (put p (str (head s) b (head (slice s 1)))) (fail (str (- (len s) 1))))))
each.am   (fn (g l) (if (= (len l) 0) (list) (cons (g (head l)) (each g (slice l 1)))))
pick.am   (fn (pre l) (if (= (len l) 0) (list) (if (= (slice (head l) 0 (len pre)) pre) (cons (head l) (pick pre (slice l 1))) (pick pre (slice l 1)))))
view.am   (str (show kinds) "\n" (text "view.am") (text "env/eg") (text "env/food") (show (each (fn (p) (read (text p))) (pick "t/" (names)))) "\n" (text "back") "\n(apply \"main\" '(_))\n")
turn.am   (list (put "dev/neural/main" view))
apply.am  (fn (path said) (list (put "back" "()") (fibre (str "(list " said ")") (fn (fired) (list)) (fn (why) (put "back" (show (list 'b path why)))))))
```

Ten terms, one line each, plus `back` holding `()`. It should stay in the term language: the kernel's 28 primitives already are the instruction set, and anything smaller is a second language.

**Shorthand.** The seed's dialect is already condensed: one-letter tags, positional fields, names instead of repeated text. A content address (`#` and 40 hex) is available where text would repeat, but it is about 20 tokens, so it pays only for longer text. The dialect is not fixed. A word is an abbreviation and evaluation is its expansion, so the organism shortens its language by defining words: `g` for an offer with a common prefix, say. The contract for an abbreviation is a law that the short call evaluates to exactly what the long form does on a witness, so expansion is deterministic and lossless where checked. Output tokens cost five times input, so a terser dialect is energy saved, and the ledger is what selects it. A dialect the model stops understanding bounces more and earns less, and the same ledger shows that.

## 4. The prompt for call 1

No system prompt is sent. The whole prompt, abridged:

```
((t from to about body) (o name lean) (c name claim) (e path old new) (b path why) (f name price type cases))
(str (show kinds) "\n" (text "view.am") (text "env/eg") ... "\n(apply \"main\" '(_))\n")
(f succ 0 "Nat → Nat" ("succ 1 = 2"))
(apply "main" '((o "succ" "fun n => n + 1")))
(ate succ 0)
(apply "main" '((t "main" "main" "succ" '(held succ))))
()
(lean "abbrev Pos := Nat × Nat" "abbrev See := Pos → List Nat" "def open3 : See := ...")
(f dist 1500 "Pos → Pos → See → Option Nat" ("dist (0,0) (2,0) open3 = some 2" "dist (0,0) (2,2) walled3 = none"))
(f keyDoors 60000 "Pos → Pos → List Pos → List Pos → See → Option Nat" (...))
...46 more
()
()
(apply "main" '(_))
```

Line 1 is the signatures. Line 2 is the view's own source, the one unit it must edit to see anything else. `env/eg` is a recorded exchange on a toy contract: what was sent, what came back. The food is each contract's type and a few cases over public mazes; the hidden check still runs on mazes drawn from the reply's address. The two `()` are the live thoughts and `back`. The last line is the hole.

## 5. Two paths, worked

The organism has grown a view that takes a path name and shows that path's food and thoughts, and has opened a second path. Both calls are in flight at once.

```
turn.am        (list (put "dev/neural/a" (view "a" "dist")) (put "dev/neural/b" (view "b" "hops")))

a's reply      (o "dist" "fun s t see => ...") (t "a" "b" "dist" '(held dist))
lands          dev/food -> (ate dist 1500);  t/3fa9... = (t "a" "b" "dist" (held dist))

b's reply      (o "hops" "fun s t see => bfs ...") (e "view.am" "(text \"env/eg\")" "\"\"")
lands          dev/food -> (b "hops" "unknown identifier 'bfs'");  view.am no longer shows env/eg

a's reply      (e "view.am" "(text \"env/eg\")" "(text \"note\")")
bounces        back = (b "a" ("0"))            the span is gone; b's edit landed first

b's next view  ... ((t "a" "b" "dist" (held dist))) (b "hops" "unknown identifier 'bfs'") (apply "b" '(_))
b's reply      (o "hops" "fun s t see => dist s t see") (put "t/3fa9..." false)
lands          dev/food -> (ate hops 1500);  the thought is forgotten
```

One mutation landed (`b` cut the examples from every later prompt, a saving on each call), one rival mutation bounced on the same span, one thought crossed between paths and was removed by its reader.

## 6. Contracts and growth

A unit is a file. Its contracts are the laws whose trace reads it, which the kernel can already say; nothing is declared twice.

| kind | written as | checked by | when |
|---|---|---|---|
| term law | `(c name claim)` | kernel | every step |
| Lean claim | `(f ...)` in `env/food`, or the organism's own in `claim/` at price 0 | `dev/food`, outside | when an `o` arrives |

An accepted Lean body is written by the environment to `env/held/`, which no step can change. A Lean unit binds by its type. An implementation may be swapped freely if every contract still holds. A contract may be attached to an existing unit at any time. One the organism added may be amended only in a step that also writes `amend/<name>/<old address>` with the old claim and a reason, as session run 2 allowed. Seed laws and food are not amendable.

**The schema grows by mutation.** A new kind is a new word and an entry in `kinds.am`. The view prints `kinds` into every prompt, as `schema.am` draws the reply schema from procedural memory today, so a kind that lands is offered on the next call. Seed contract `law/kinds-are-units.am`: every tag in `kinds` is a word in the tree. A new field is a new kind: the old one stays while a live thought uses it.

**The prompt builder and memory are units.** `view.am` has one seed contract, that `turn` still evaluates. Narrowing it to a neighbourhood (the contract a path must meet, the types of what it may call, its own thoughts, `back`) is a series of `e`s. A size bound on it is a `c` the organism may attach to itself. The seed sets none: the price already bounds it.

## 7. Who owns what

| | owner |
|---|---|
| ledger, prices, token and step accounting (`.amorph/`, mirrored at `env/energy`, `env/ledger`) | kernel |
| food, its check and payout, `env/held`, `env/eg` | environment |
| law gate, amendment record, pinned host | kernel |
| the ten terms and everything added | organism |

Seed laws: `host-is-pinned`, `terms-are-sound`, `canonical`, `kinds-are-units`, `turn-evaluates` (a step that leaves no working `turn` is refused; one that leaves a turn drawing nonsense lands, and starves), and `no-host-code`: no path under `tool/` and no `.ts` outside the pinned list, because today `(tool ...)` runs a script outside the tree and `(get "x.ts")` imports one into the kernel (`kernel.ts:136`), and either could write the ledger. In the kernel: `env/` is fixed in a step.

## 8. Metabolism, paths, models

Energy is millionths of a dollar at list price: Haiku 5.5 at $0.10 in and $0.50 out per million tokens, Opus 5.5 at $4 and $20. Evaluation and Lean cost machine-seconds, about 11 units each. Storage rounds to zero: a file costs when a prompt shows it. A cached reply is debited what it cost when real. A payout counts only if its step lands.

Food is a field of 40 standard contracts and 8 frontier ones, each paid once, at one price level (standard, 3 times a seed call; frontier, 1.5 times an Opus call). Energy is conserved, so an arm cannot spend more than its endowment plus what it ate. This is partly a fitness function: we chose the food and the prices. But nothing ranks variants and no measure looks at the view, the thoughts or the dialect.

`turn` returns as many puts to `dev/neural/<name>` as the tree wants; `dev/neural/<name>.model` picks the model. The kernel's `live` loop starts them unawaited and lands each reply as its own step. A term that read a changed file flies again (`kernel.ts:414`); an `e` whose span is gone bounces; food already eaten is refused and the call still paid for. Selection inside one body is the gate, the ledger's record of what each call read, cost and earned, and variants kept side by side with a path each. Death is of the whole organism.

## 9. The run

| arm | starts with | isolates |
|---|---|---|
| grown | the seed | |
| library | the seed, plus today's `*.am` as files nothing reaches, their names in one more line of the view | invent or import |
| frozen | a hand-written narrow view, pinned by a law | what a designed prompt gets |

Each arm starts with 30 seed calls of energy and stops at zero, an empty field, 100 Haiku-equivalent calls, or 15 calls with nothing eaten. Under $2 in all, including at most 4 Opus calls outside (audit the seed; read every landed edit and frontier unit; write the result; one spare).

**The pilot** tests the code-only prompt itself. Ten calls on the grown arm must show a reply that reads as terms and lands, and one `(ate ...)`. If not, `env/eg` gets more recorded exchanges, still code, once, and that is reported. If it fails again the grown arm is not run and the library arm is the subject.

Hypotheses, pre-registered in `lab/colony/run.sh`, n = 1 per arm:

- H1: the grown arm lands an edit to `view.am` that is still there at the end.
- H2: after it, its energy per food is lower than over its own first ten. The frozen arm is **expected to stay cheaper throughout**.
- H3: it meets a frontier contract with a body that calls a held unit. **Expected not supported.**
- H4: the library arm wires in a library word and reaches a narrow view in fewer calls.
- H5: an arm opens a second path, sends a thought another path acts on, or defines an abbreviation it then uses. **Expected not supported.**

## 10. Build

| file | lines | what |
|---|---|---|
| `kernel.ts`: `live` | 45 | start device puts unawaited, land each reply through `apply`; log arrival order, follow it on replay |
| `kernel.ts`: accounting | 25 | `dev/neural/<name>`, model in the cache key, usage kept with the cached reply, no call at zero |
| `kernel.ts`: `env/`, amendment, `pin` without its comment | 22 | |
| `lab/colony/seed/` | 10 | the terms; six laws; `env/eg`, 5 lines |
| `lab/colony/frozen/` | 30 | the hand-written view and its pin |
| `lab/colony/food.mjs` | 100 | reads `(o ...)`, checks in a pristine `lean/`, refuses `macro`, `syntax`, `notation`, `elab`, `instance`, `attribute`, `set_option`; answers in structs; draws each `f` with its cases |
| `lab/neural-api.mjs` | 8 | no system prompt; usage to a file |
| `lab/colony/run.sh`, `tests/golden.sh`, `doc/figs.mjs` | 220 | pilot, arms, stop rule, stand-in checks, figures |

## 11. Risks

- **Most likely: the model does not infer what to do.** Given signatures, one recorded exchange and a hole, with no sentence saying what any of it is for, Haiku may answer in prose, or in Lean alone. Both bounce. The pilot tests exactly this, and the fallback is more examples, never prose.
- It eats and never changes itself. Standard food pays without growth.
- It edits `view.am`, loses its only eye, and starves. That is one line of `edits.tsv`.
- Lean inside a string needs escaping, and the README's first table is what one misplaced character cost.
- Type and cases underdetermine a contract. More food will fail the hidden check than with descriptions.
- `env/eg` is a prompt by another name, and is counted against the claim.
- A Lean escape makes a false claim print true. The ban list is a patch, not a proof.
- One price level, one run.
