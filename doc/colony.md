# colony: one program, grown from a seed, with a real metabolism

A design, not a result. Nothing here is built or run. "Colony" is a working name: there are no cells or copies, only one tree with several thoughts in flight.

**Changed in this revision, and why.** The first version shipped today's machinery (`prompt.am`, `act.am`, memory, attention, forgetting) as a rewritable seed of about 130 lines. The user's direction is that nothing above the devices is given: the organism starts as plain input and output, never passes its whole code to itself, and grows by short edit programs against units bound by contracts. So: the seed is now four terms; a reply is an edit script, and the op set is pinned down (section 3); units are (contract, implementation) pairs and a prompt is drawn from a neighbourhood of contracts (section 4); the arms are grown-from-seed, seed with today's machinery as an unwired library, and frozen (section 7). Kept: one tree, one energy pool, async paths, the kernel-owned ledger, food checked outside, the host-code ban, the economics.

## 1. The mechanism

The backbone is the kernel and its devices: files (`put`, `text`, `names`), model paths (`dev/neural/<name>`), the food device (`dev/food`), the ledger, and the law gate. Above it sits a seed of four terms that shows a model the food on offer and applies what comes back. A reply is a short program of edits to the tree, or an implementation offered against a contract. Each reply lands on arrival as one whole-or-nothing step, gated by the laws. Every call is debited in measured tokens from a ledger the tree cannot write, and the ledger is credited only when the environment's Lean check passes a food contract. Prompt building, memory, attention, forgetting and extra paths do not exist until the organism writes them, and each costs what it makes the prompt cost. Nobody scores what it writes.

## 2. The seed

In full, untested:

```
; turn.am: the paths in flight. One: the view, put to a model.
(put "dev/neural/main" view)

; view.am: what a path is shown. The manual of the backbone, this file, the food on offer, and what the last reply came to.
(str (text "env/ops") (text "view.am") (text "env/food") (text "back"))

; apply.am: what a reply does. One that starts with ( is terms: they land whole or not at all, and the reason comes back. Any other reply is offered to dev/food as it is, and the answer comes back.
(fn (path said)
 (if (= (slice said 0 1) "(")
  (fibre (str "(list " said ")") (fn (fired) (put "back" "")) (fn (why) (put "back" (show why))))
  (list (put "dev/food" said) (fn () (put "back" (text "dev/food"))))))

; patch.am: in the file at p, the one place that reads a now reads b. It fails unless a is there exactly once.
(fn (p a b) (let (s (split (text p) a))
 (if (= (len s) 2) (put p (str (head s) b (head (slice s 1)))) (fail (str "found " (- (len s) 1) " times in " p)))))
```

Four terms, eight lines, an empty `back`, and the laws of section 5. Three is the floor: what to ask, what is shown, what a reply does. `patch` is the fourth so that an edit need not restate a file. It should stay in the term language. The kernel's 28 primitives already are the instruction set.

`env/ops` is the backbone's manual, about ten lines, posted by the environment and fixed: the reply shapes, `put`, `patch`, where contracts live, how to open a path, the prices. It is the only prose the organism is given.

The seed shows the whole food field on every call, which is dear (about 10,000 tokens while all 48 contracts are open). That is the first pressure: the cheapest thing it can grow is a narrower view. The seed never shows the tree to itself beyond `view.am`, the one file it must patch to see anything else.

## 3. Output as mutation

A reply never needs the tree. It is one of two things.

| reply | what it is | effect |
|---|---|---|
| terms | an edit script | every `put` it returns lands in one step, or none does |
| anything else | `name`, newline, a Lean body | offered to `dev/food` against the contract `name` |

The second shape exists because Lean inside a Lisp string needs escaping, and the README's first table is what escaping cost.

There is one op, `put`, which the kernel already has. Where it writes is what it means:

| op | meaning |
|---|---|
| `(put path text)` | write or replace a unit |
| `(put path false)` | delete; refused if a law then fails |
| `(patch path old new)` | replace one span; a seed word over `put` |
| `(put "law/<name>.am" term)` | attach a contract to whatever the term reads |
| `(put "claim/<name>" lean-claim)` | post a Lean contract of its own, price 0 |
| a patch to `turn.am`, a put to `dev/neural/<name>.model` | open or close a path, choose its model |

A script is a term, so it may compute its edits, and it may rewrite `patch` or `apply`: the edit language is itself a unit.

**Is this bytecode?** In effect, yes. The kernel compiles a term to position-coded bytecode and addresses it by that, so a reply is the source of a small program whose value is a list of puts. The model should not emit the bytecode itself: the README records that code forced into JSON trees took 30 to 120 seconds a call. Source in, bytecode kept, is the same thing at lower cost.

## 4. Contracts

A unit is a file. Its contracts are the laws that read it, which the kernel can already say: a law's trace lists every path it read. Binding is by trace, as in `forget.am`.

| kind | written as | checked by | when |
|---|---|---|---|
| term law | `law/<name>.am`, true or not | kernel | every step |
| Lean claim | `env/food/<name>` (posted, priced) or `claim/<name>` (its own) | `dev/food`, outside | when an implementation is offered |

An accepted Lean implementation is written by the environment to `env/held/<name>.lean`, which no step can change. That replaces `lean-words-checked`, a checksum any term could restamp. A Lean unit binds by its type: a later body docks only if Lean elaborates the call.

Rules. An implementation may be swapped freely if every contract still holds; the gate is the test. A contract may be added and attached to an existing unit at any time. A contract the organism added may be amended only in a step that also writes `amend/<name>/<old address>` holding the old text and a reason, as session run 2 allowed amendment and run 1 showed why it is needed. `amend/` is append-only. Seed laws and food are not amendable.

**Food is a contract the environment posts.**

**The neighbourhood.** A path that works on unit `u` needs only: the contracts that read `u`, the contracts (not the bodies) of what `u` may call, and `back`. That view is not in the seed. The kernel offers what it needs (`trace`, `names`, `text`); the organism must write it, or in the library arm import it.

**Growing its own prompt builder and memory.** `view.am` is a unit. Its seed contract is only that `turn` evaluates. Rewriting it is an ordinary patch: show one contract instead of all; show the signatures in `env/held`; show a file `note` and write to it, which is a working memory; drop from `note` what nothing reads, which is forgetting. A size bound on the view is a contract the organism may attach to itself. The seed sets none, because the price already bounds it and a number chosen here would be a hand-set threshold.

## 5. Who owns what

| | owner | where |
|---|---|---|
| ledger, prices, token and step accounting | kernel | `.amorph/`, mirrored read-only at `env/energy`, `env/ledger` |
| food, its check and payout, held Lean units, the manual | environment | `dev/food`, `env/` |
| law gate, amendment record, pinned host | kernel | `kernel.ts`, `law/host-is-pinned.am` |
| everything else | organism | `turn`, `view`, `apply`, `patch`, and whatever it adds |

Laws in the seed: `host-is-pinned`, `terms-are-sound`, and three new ones. `env/` is fixed in a step (kernel). `law/no-host-code.am`: no path under `tool/` and no `.ts` outside the pinned list, because today `(tool ...)` runs a script outside the tree and `(get "x.ts")` imports one into the kernel (`kernel.ts:136`), and either could write the ledger. `law/turn-evaluates.am`: a step that leaves no working `turn` is refused, with its reason shown; one that leaves a working turn drawing nonsense lands, and starves.

## 6. Metabolism, paths, models

Energy is millionths of a dollar at list price. A call costs its measured tokens: Haiku 5.5 at $0.10 in and $0.50 out per million, Opus 5.5 at $4 and $20, 40 times dearer. Evaluation and Lean cost machine-seconds, about 11 units each. Storage rounds to zero: a file costs when a prompt shows it. A cached reply is debited what it cost when real, so a replay gives the same ledger. A payout counts only if its step lands.

Food is a field: 40 standard maze contracts and the 8 frontier ones, open from the start, each paid once. Energy is conserved, so an arm cannot spend more than its endowment plus what it ate.

It is partly a fitness function. We chose the food and one price level (standard, 3 times a seed call; frontier, 1.5 times an Opus call), and a different richness could reverse any result. But nothing ranks variants, and no measure looks at the view, the memory or the paths. The supportable claim is "nobody scored the machinery", not "open-ended".

Paths. `turn` returns as many puts to `dev/neural/<name>` as the tree wants. The kernel's `live` loop starts them unawaited and lands each reply as its own step. A term that read a file another path changed flies again (`kernel.ts:414`); a `patch` whose span is gone bounces; food already eaten is refused and the call still paid for. A second path is a patch to `turn.am` with its own view, so differentiation is which unit a path's view is rooted at, and that is data. Selection inside one body is the gate, the ledger's per-call record of files read, cost and earnings, and variants kept side by side as files with a path each. Death is of the whole organism.

## 7. The run

| arm | starts with | isolates |
|---|---|---|
| grown | the seed | |
| library | the seed, plus today's `*.am` machinery as files nothing reaches, named in one extra line of `env/ops` | whether it must invent or can import |
| frozen | a hand-written view (one contract, held signatures, `back`), pinned by a law | what a designed prompt gets; today's organism |

Each arm starts with 30 seed calls of energy and stops at zero, an empty field, 100 Haiku-equivalent calls spent, or 15 calls with nothing eaten. Estimate: under $2 in all, including at most 4 Opus calls outside (audit the seed and manual; read every landed edit and frontier unit for a cheat; write the result; one spare). Opus is also for sale to the organism at its price.

**The pilot.** Ten calls on the grown arm, before anything else. To continue it must show: one reply that lands as an edit script, so the manual is enough to speak the language; one food contract met from the seed view; and a measured cost per call, which sets the prices. If either of the first two fails, the manual is revised once, said so, and tried again; if it fails twice the grown arm is not run and the library arm becomes the subject.

## 8. Hypotheses

Pre-registered in the header of `lab/colony/run.sh`. n = 1 per arm.

- H1: the grown arm lands a change to `view.am` that is still there at the end.
- H2: after it, the grown arm's energy per food is lower than over its own first ten foods. The frozen arm is the reference: **expected to stay cheaper throughout**.
- H3: the grown arm comes to show contracts of held units and meets a frontier contract with a body that calls one. **Expected not supported.**
- H4: the library arm wires in at least one library word and reaches a narrow view in fewer calls than the grown arm.
- H5: an arm opens a second path or calls Opus, and most Opus spend is on frontier contracts. **Expected not supported.**

The result worth calling one is H1 with H2: from eight lines, a prompt builder it wrote that the ledger shows paid for itself.

## 9. Build

| file | lines | what |
|---|---|---|
| `kernel.ts`: `live` | 45 | evaluate `turn`, start device puts unawaited, land each reply through `apply` as a step; log arrival order and follow it on replay |
| `kernel.ts`: accounting | 25 | `dev/neural/<name>`, model in the cache key (absent, today's key), usage kept with the cached reply, ledger rows, no call at zero |
| `kernel.ts`: `env/` and amendment | 20 | `env/` fixed in a step; a law changes only with its `amend/` record |
| `lab/colony/seed/` | 8 | the four terms; `env/ops`, 10 lines of text; three laws |
| `lab/colony/frozen/` | 30 | the hand-written view and its pin |
| `lab/colony/food.mjs` | 90 | the check in a pristine `lean/`, claims evaluated outside the unit's namespace, `macro`, `syntax`, `notation`, `elab`, `instance`, `attribute`, `set_option` refused; writes `env/held` |
| `lab/neural-api.mjs` | 8 | usage to a file the kernel names |
| `lab/colony/run.sh` | 120 | pilot, arms, stop rule, `ledger.tsv`, `edits.tsv` |
| `tests/golden.sh`, `doc/figs.mjs` | 100 | stand-in checks; energy and view size over calls |

The kernel changes need `./amorph pin`. With no `env/` and no `live`, every existing prompt and cached reply is unchanged.

## 10. Risks

- **Most likely: it stalls.** From eight lines the organism may eat standard food one call at a time and never change itself, because nothing forces it to: standard food pays without growth. Or it patches `view.am`, breaks its only eye, and starves. The pilot bounds the first; the second is one line of `edits.tsv`.
- Haiku cannot write the term language reliably. The edits asked of it are one `patch` of one span, the smallest the language allows.
- The manual is a prompt by another name, and is counted against the claim.
- Growth costs more than it saves inside 100 calls. Then H2 fails and the frozen arm ends richest.
- A Lean escape makes a false claim print true. The ban list is a patch, not a proof.
- One price level, one run.
