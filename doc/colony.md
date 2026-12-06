# colony: one program, many paths, a real metabolism

A design, not a result. Nothing here is built or run. It replaces the position of `doc/organism.md` section 2, which kept the machinery frozen and rejected replies rewriting `prompt.am`. "Colony" is a working name: there are no cells, lineages or copies. There is one tree, with several thoughts in flight.

## 1. The mechanism

The organism stays one program: one tree, one law set, one fingerprint, one pool of energy. What changes is that a model call becomes an ordinary path the tree opens. `turn.am` returns as many puts to `dev/neural/<name>` as the tree wants in flight; the kernel starts them without waiting, and each reply lands when it arrives, as its own whole-or-nothing step, flown against the tree as it then is and gated by the laws. Which paths exist, what part of the tree each prompt is drawn from, which model each asks and how memory, attention and forgetting work are files in the tree, and a reply may rewrite any of them. The kernel keeps only what makes the cost real: it measures every call in tokens and every evaluation in steps, debits one ledger the tree cannot write, credits it only when the environment's Lean check passes a food claim, and opens no call when the ledger is at zero. Nobody scores the machinery. A rewrite survives if the organism that made it keeps eating.

The kernel already works this way below the model: "Everything awaits. The parts of a call are evaluated together" (`kernel.ts:189`), and `act.am` flies every term of a reply as a fibre. The design lifts the one remaining serial thing, the model call, to the same footing. No cell abstraction is needed. What is left of a "cell" is one entry in a list: a name, a root, a model.

## 2. Who owns what

| | owner | where | why |
|---|---|---|---|
| energy ledger, price table | kernel | `.amorph/ledger`, `.amorph/prices.json`, outside the world; mirrored read-only at `env/energy`, `env/ledger` | today energy is `greptide/energy.am`, guarded only by `act.am:23`, a term a reply could rewrite |
| token and step accounting | kernel | the device call and the step counter (`kernel.ts:62`) | cost must be measured, not reported |
| the food check and the payout | environment | `lab/colony/food.mjs` behind `dev/food`, with its own pristine copy of `lean/` and the claims | today `leanact.am:49` pays the tree from inside the tree |
| law gate, pinned host | kernel | `kernel.ts:429-437`, `law/host-is-pinned.am` | as today |
| the field of food, read-only | environment | `env/food/*` | fixed in a step, like a law |
| paths: how many, rooted where, which model | organism | `paths.am`, `open.am`, `close.am` | division and differentiation |
| prompt, attention | organism | `prompt.am` (in parts), `attend.am`, `mood.am` | |
| memory, strength, forgetting | organism | `buffer.am`, `window.am`, `push.am`, `use.am`, `strengthen.am`, `forget.am`, `threshold.am`, `bonus.am` | dormant on the Lean path (JOURNAL E5); live again here |
| drives | organism | `greptide/*` except energy, `feel.am` | a feeling is the tree's own business |
| reply handling, Lean words | organism | `act.am`, `eat.am`, `lean/Amorph/Words/*` | |
| its internal economy | organism | which path gets how much of the pool | the kernel knows one balance only |

Laws. Three exist and stay: `host-is-pinned`, `terms-are-sound`, and the rule that a law is never changed or removed. The two buffer laws are dropped from the seed, because they legislate one design of memory. `lean-words-checked` is dropped too: it is a checksum any term can restamp, and the environment now re-checks the words it is handed. Three are new, and each closes a hole that exists today:

- **`env/` is fixed in a step** (kernel, the same test as `is fixed`). The mirror cannot be forged.
- **`law/no-host-code.am`**: no path under `tool/`, and no `.ts` outside the pinned list. Today `(tool "x.sh" ...)` runs a script outside the tree and `(get "x.ts")` imports one into the kernel (`kernel.ts:136`). Either could write the ledger. This costs the organism a real capability, tools, until they are sandboxed.
- **`law/turn-evaluates.am`**: `turn` still evaluates in the tree a step makes. A rewrite that leaves no turn is refused and its reason shown. A rewrite whose turn evaluates and draws nonsense lands, and starves.

## 3. Metabolism

Energy is money: 1 unit is one millionth of a dollar, at list price.

| flow | measured by | rate |
|---|---|---|
| a model call | the API's own `usage` | Haiku 5.5 $0.10 in, $0.50 out per million tokens; Opus 5.5 $4 and $20, 40 times dearer |
| evaluation, Lean | kernel steps, REPL seconds | one machine-second, about 11 units |
| stored bytes | none | at real prices storage rounds to zero; a file costs when a prompt shows it |
| a food claim that checks | the environment | posted price, paid once |

A reply served from the cache is debited what it cost when it was real, so a replay gives the same ledger. A payout counts only if the step that claimed it lands.

Food is a field, not a stream: 40 standard maze claims and the 8 frontier claims, all open from the start, each with a posted price, each paid once. Energy is conserved, so an arm can never spend more than its endowment plus what it ate. The budget cap is a property of the world, not of the harness.

**Is this a fitness function?** Partly, and the part should be counted. We chose what is food and what it pays, as `organism.md` counted its 26 claims. The organism can only become better at Lean maze claims, as a chemostat fed one sugar selects for eating that sugar. Two numbers are hand-set: the standard price (3 times the median cost of one seed call, from a 10-call pilot) and the frontier price (1.5 times one Opus call on a frontier prompt). They are the richness of the environment and a different richness could reverse any result. What is not a fitness function: nothing ranks two variants, nothing compares organisms, and no measure looks at memory, prompts, paths or models. Those are paid for and otherwise unseen. Food in nature differs in ways this does not copy: it co-evolves, and there is more than one kind. The claim this design can support is "nobody scored the machinery", not "open-ended".

## 4. Paths: division without cells

`paths.am` is a list of `(name root model)`. A path's prompt is drawn from what its root reaches through the names it uses, with `reach` and `refs`, which `innate.am` already uses for forgetting. A path rooted at a food claim sees the claim and the words that could serve it. One rooted at `forget.am` sees forgetting and what it has cost. Differentiation is therefore position in the call graph, and the position is data. The seed has one path rooted at `turn.am`. `(open name root model)` adds one and `(close name)` removes one; both are words in the tree. The seed's `turn` opens every listed path that is not in flight.

**Trigger: the tree's own word, not a threshold.** The alternative, forcing a split at a real limit, fails on scale: Haiku's price steps up at 100,000 prompt tokens, and nothing here comes near it. The limit would have to be scaled down by hand, as the reply cap was, and that is a hand-set threshold again. The real pressure is smaller and already present: every call pays for every token it is shown, and a path rooted narrowly is cheaper than one shown the whole field.

**Consistency.** A reply lands as one step. Its terms are fibres, so one that read a file another path has since changed flies again (`kernel.ts:414`). A Lean body for food another path has eaten is told so and still paid for: stale thought is real waste, and avoiding it is the tree's problem. `rewrite.am` (seed, three lines) replaces a file only if it still has the address the path was shown, so of two rival rewrites the first lands and the second bounces with the new source in view.

**Where selection lives.** Inside one body with one pool there is no differential survival, and the design does not pretend otherwise. There are three things. The gate: Lean and the laws. Reinforcement by trace: the kernel records, for each call, the files its prompt read, what it cost and what it earned, in `env/ledger`. That is a measurement; what the tree does with it (strength, forgetting, closing a path that only spends) is the tree's code. Variants side by side: a rewritten prompt can be a second file with a path rooted at it, running beside the old one, and the ledger shows which one pays. Death is of the whole organism, and is compared only across arms.

## 5. Models

`dev/neural/<name>.model` names the model for a path, as `dev/neural.schema` names a shape. The seed asks Haiku. A path may ask Opus and the pool pays 40 times as much. Model choice is then the organism's economics. The frontier price is set so that Opus pays only if it lands better than two frontier claims in three calls.

Outside the organism Opus makes at most 4 calls and never scores or picks: audit the seed and a stand-in dry run; after the run, read every landed machinery edit and every frontier word for a cheat or a vacuous claim; write the result; one spare.

## 6. The run

Three arms, each one organism, the controls made by one law each:

| arm | extra law | isolates |
|---|---|---|
| open | none | |
| one path | `(= (len paths) 1)` | concurrency |
| frozen | the addresses of every machinery file, `paths.am` included | self-modification and model choice; this is today's organism |

Each arm starts with 30 seed calls' worth of energy and stops at energy zero, an empty field, 100 Haiku-equivalent calls spent, or 15 calls with nothing eaten. Estimate, to be replaced by the pilot's measurement: a seed call near 2,000 tokens in and 1,500 out with thinking, about 1,000 units, so 300 calls is about $0.30, the 4 Opus calls about $1, the whole run under $2.

## 7. Hypotheses

Pre-registered in the header of `lab/colony/run.sh` before any real call. n = 1 per arm; indicative only.

- H1: the open arm lands a rewrite of a machinery term, not only a constant such as `window`, and it is still there at the end.
- H2: after its first machinery edit, the open arm spends less per food eaten than the frozen arm at the same count. **Expected not supported**: inside 100 calls an edit costs more than it saves.
- H3: the open arm eats more frontier claims than the frozen arm. Reported split by the model that wrote each, since a claim Opus wrote is purchase, not growth.
- H4: at least 80% of Opus spend goes to paths rooted at frontier claims or machinery.
- H5: the open arm has two or more paths in flight, with different roots, for most of its calls, and ends with more energy than the one-path arm. **Expected not supported**: Haiku does not open paths unasked, or opens them and collides.

The result worth calling one is H1 with H2: a rewrite of its own memory or prompt that the ledger shows paid for itself. A dead open arm beside a live frozen one is also a result, and is reported the same way.

## 8. Build

| file | lines | what |
|---|---|---|
| `kernel.ts`: `live` verb | 45 | evaluate `turn`, start its device puts unawaited, land each reply as a step, repeat; log arrival order to `.amorph/order` and follow the log on replay |
| `kernel.ts`: accounting | 25 | `dev/neural/<name>`, the model in the cache key (absent, the key is today's), usage kept beside the cached reply, ledger rows, no call at zero |
| `kernel.ts`: `env/` | 10 | fixed in a step; mirror written after each |
| `lab/neural-api.mjs` | 8 | usage to a file the kernel names |
| `lab/colony/seed/*.am` | 130 | an overlay, all of it rewritable: `turn`, `paths`, `open`, `close`, `rewrite`, `prompt` in six parts of at most five lines, `act` routing, `eat`, and Lean landings sent through `push`, `strengthen`, `feel` and `forget` as E5 asked |
| `lab/colony/food.mjs` | 80 | the check, in a pristine `lean/`, claims evaluated outside the word namespace, `macro`, `syntax`, `notation`, `elab`, `instance`, `attribute` and `set_option` refused |
| `lab/colony/run.sh` | 120 | arms, pilot, stop rule, `ledger.tsv`, `paths.tsv`, `edits.tsv` |
| `tests/golden.sh`, `doc/figs.mjs` | 100 | stand-in checks; energy over calls, paths over time |

The kernel changes need `./amorph pin`, from outside. With no `env/` and no `live`, every existing prompt and cached reply is unchanged.

**Notebook.** As the runner it hurts: hidden cell state and execution order, outputs that diff badly, a second runtime beside Node, where the repository's reproducibility is a committed script, a cache and a replay. As a viewer it is harmless: a notebook that only reads the committed TSVs is fine if wanted. `figs.mjs` is the default.

**Async and replay.** Arrival order is not deterministic and cached replies all arrive at once, hence the order log. The cheaper fallback is rounds: all paths asked together and joined, about 10 kernel lines instead of 45, exact replay with no log, but a slow path holds the others.

## 9. Risks

- **Most likely**: Haiku cannot usefully edit the Lisp. The README's first table is this failure: one misplaced parenthesis. The design makes edits small (constants, five-line prompt parts, `rewrite`), and Opus is for sale. If only constants ever move, that is H1 not supported.
- Rewriting never pays inside the budget. Then H2 fails and the frozen arm ends richer.
- No second path is ever opened. The open and one-path arms coincide; H5 fails.
- The organism breaks its prompt and starves. That is selection, with n = 1. `edits.tsv` names the edit that did it.
- A Lean escape makes a false claim print true. The ban list is a patch, not a proof; Opus reads every paid word.
- The price of food decides everything. One richness, one run.
- Cost attribution by trace credits every file a prompt read, including those that did nothing.
