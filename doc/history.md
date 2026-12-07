# amorph: the full record

The previous README, kept whole: every result in the order it came, the `organism/` generation, and the reference for the world, its laws and guards. The current summary is the [README](../README.md); the lab notebook is [`lab/JOURNAL.md`](../lab/JOURNAL.md).


**A code organism: the body is code, the kernel is its brain stem, the model is a device it calls. What it learns becomes body code that answers the next stimulus without thinking.**

**Given a florist's daily delivery route across Manhattan, it learned the job on day 1, relearned it when it outgrew its first method, adapted when a new rule arrived on day 11, and planned the other 17 mornings with no model call: 20/20 valid routes for $0.33, against $0.69 for Claude Code on the same tasks with the same model (4.1× cheaper once the job was learned). On a plainer courier job it was 10× cheaper. The same reflex bolted onto Claude Code as a wrapper did as well ($0.11), so the saving is the idea, method-as-checked-memory, which amorph has built in. On coding and planning tasks it costs about half as much as Claude Code at an equal or better pass rate, and under scarcity a body with reflexes thrives while one without starves.**

An experiment, measured in small runs and reported as they came out, the negative ones included.

The world is the files in `organism/`, and nothing else in this repository. What studies it sits beside it, outside the world, so it does not change the fingerprint: `lab/` (the harnesses, and the results of the runs they made), `tests/golden.sh` and `doc/` (the figures and the design notes). A path is a name, the hash of its content is its address, and the hash of all of them is the fingerprint. The evaluator is one of those files, so it can be read and rewritten like the rest. A turn draws a prompt from the tree's own source, puts it to whatever model is wired to `dev/neural`, and runs what comes back. A change lands whole or not at all: if the code does not check, or any law the tree holds would become false, nothing changes and the reason goes to `dev/stderr`, where the next prompt shows it. A law can be added and never removed. Git keeps the tree, as for any codebase, and nothing here needs git to run.

![The loop: a task, a prompt drawn from the tree, the model's reply, a Lean check, the law gate; all true lands in one step, any false bounces with its reason](fig/loop.svg)

## Where it stands (December 2026)

amorph is now a small organism. **The body is code.** It is a tree of units `(u name contract impl)` under `body/`, kept content-addressed in git. **The kernel (`body/kernel.ts`) is the brain stem.** It evaluates the body, lands changes whole or not at all, and keeps an energy ledger. **The model is a device**, an organ the body calls with `(think path model prompt)`.

A task arrives as a **want**: a unit with a contract and a hole for its impl, `(u want/F3 (sh "pytest -q" "task text") (_))`. Filling it with a script that passes the check pays energy; thinking costs energy. Anything the body learns lives in the body as code. A **binder** is a body unit that can answer a `think` in place of the model. Once one exists, a stimulus it fits is handled at zero inference cost, and thought is spent only where no binder fits.

The specs are in `doc/binding.md` and `doc/tools.md` (both by Fable). The lab notebook, every run and every negative result included, is `lab/JOURNAL.md` (E13-E16).

### 0. Rosa's Flowers: a van, Manhattan, twenty mornings. Amorph learns the job, relearns it when the rules change, and otherwise plans for $0

Rosa's Flowers is a flower shop on Bleecker Street. Every morning, a new manifest of orders comes in, for example "Omar, Hudson Yards, a wedding buttonhole set, 08:03 to 09:03". The stops are real Manhattan places, from Battery Park to 103rd Street, put on the street grid: the frame is turned 29°, so a leg is the blocks you drive. A km of street takes 4 minutes in traffic.

The job is the van's route. It must reach every customer inside their window and stay under a mileage cap. The business grows from 12 orders on day 1 to 63 on day 20. On day 11 the rules change: Sam, the driver, now takes a 30-minute lunch break that must start between 12:00 and 13:00, and that morning `check.py` starts enforcing it. The tasks are made by `lab/bench/rosa.py`. Customers and orders are invented, and coordinates are approximate.

![Rosa's Flowers: cumulative API cost over 20 mornings. Amorph steps up on day 1 (learns), day 5 (relearns) and day 11 (adapts to the new rule) and is flat in between; Claude Code and amorph without the reflex climb every day](fig/rosa.svg)

| arm | routes valid | model calls | 20 mornings | mornings 2-20 | wall time | tokens in / out |
|---|---|---|---|---|---|---|
| **amorph + reuse reflex** | **20 / 20** | **17** | **$0.327** | **$0.161** | 262 s | 77.6k / 17.2k |
| Claude Code (`claude -p`) | 20 / 20 | 74 turns | $0.691 | $0.665 | 419 s | 179.1k / 25.3k |
| amorph, no reflex | 20 / 20 | 44 | $0.911 | $0.878 | 428 s | 248.5k / 41.4k |
| *control:* Claude Code + the same reflex | 20 / 20 | 11 turns | $0.106 | — | 196 s | 28.7k / 3.5k |

The reflex arm's whole cost fell on three mornings:
- **Day 1, $0.166: it learns.** Amorph read the manifest and the checker, then wrote a general route planner as its fill. One reply came back in tool-call tags instead of amorph's own code and bounced.
- **Day 5, $0.108: it relearns.** With 24 orders, the day-1 planner ran past the 120 s limit, so the reflex rejected it and thought wrote a faster one.
- **Day 11, $0.053: it adapts.** The reflex replayed yesterday's planner, and the new checker refused it ("exactly one lunch break is needed"). Two thoughts added the break, and the reflex resumed.

On the other 17 mornings the reflex planned the route with no model call. Claude Code paid every morning, about $0.035 a day. Once the job was learned, amorph was 4.1× cheaper; over all twenty mornings, 2.1×.

**Is it amorph, or the idea? (the fairness control).** The saving comes from one idea: keep each method that worked as memory that carries its own check, replay it on the next stimulus, and keep the answer only if the check passes. To test whether that idea needs amorph, the same reflex was bolted onto Claude Code as a shell wrapper (arm W in `lab/bench/run.sh`). Each morning it first replays the two latest `solve.sh` scripts Claude Code left behind against the new `check.py`, and only calls Claude Code if both fail. Same tasks, same model, same effort, same token formula.

It paid on the same three mornings as amorph (day 1 learn, day 5 too slow, day 11 new rule) and was free on the other 17: **$0.106 for all twenty mornings, 6.5× cheaper than plain Claude Code** and cheaper than amorph's $0.327, because Claude Code's day-1 learning was cheaper than amorph's. So the honest reading is: the idea is portable, and it is the idea that buys the order of magnitude. amorph's part is that the reflex is built in, a ten-line unit of its own body code that it can read, test and rewrite, rather than a wrapper someone has to think of. Tokens are counted the same way for every arm: uncached input + 1.25 × cache writes + 0.1 × cache reads, from the API usage each arm reported.

![Rosa's Flowers: cumulative wall time over 20 mornings](fig/rosa-time.svg)

![Tokens in and out per arm, Rosa's Flowers and the courier](fig/tokens.svg)

One seed. The trace is [`lab/bench/traces/rosa.html`](../lab/bench/traces/rosa.html), and the data is in `lab/bench/runs/rosa/`.

![Trace of Rosa's Flowers: amorph's lane is mostly $0 'bound' steps, while Claude Code's lane pays three or four turns every morning](fig/trace-rosa.png)

### 0b. A courier's day: amorph learns the job once, then plans 19 of 20 mornings without asking the model. 10× cheaper than Claude Code

Every morning a courier gets a new manifest: 12 to 63 stops, each with a delivery window. The van drives street distances at 1 km a minute from 08:00. The route must reach every stop before it closes, stay under a km cap, and from day 11 include a 30-minute lunch break between 12:00 and 13:00. A checker (`check.py`) accepts or rejects `route.txt`. Twenty mornings ran one after another (`lab/bench/courier.py`, tasks D1-D20). Every arm saw the same task text ("this is the daily job: a new manifest.json arrives every morning") and the same checker, and used the same model (Sonnet) at the same effort.

![Cumulative API cost over 20 mornings: amorph with its reuse reflex stays flat near $0.06 while Claude Code and amorph without the reflex climb past $0.60](fig/courier.svg)

| arm | routes valid | model calls | API cost | wall time |
|---|---|---|---|---|
| **amorph + reuse reflex** | **20 / 20** | **4** | **$0.060** | **77 s** |
| amorph, no reflex | 20 / 20 | 30 | $0.622 | 389 s |
| Claude Code (`claude -p`) | 20 / 20 | 67 turns | $0.626 | 521 s |

Tokens: amorph + reflex 14.6k (10.7k in, 3.9k out); amorph, no reflex 206k; Claude Code 179k. A second seed is running and is reported in `lab/JOURNAL.md` (E20).

![Courier: cumulative wall time over 20 mornings](fig/courier-time.svg)

What happened:
- **Day 1:** amorph read the manifest and the checker, and wrote a general route planner as its fill (3 thoughts, $0.039): a depth-first search over stops, tightest window first, with pruning, the lunch break, and the km cap.
- **Days 2-20:** amorph's tick offered each new morning first to `bind/again`, an innate reflex, one short unit of body code. It replays the latest methods that worked against the new day's check in a throwaway copy, and keeps a method only if the check passes. It passed on all 19 days, at no model cost.
- **Day 18:** one thought went to rewriting day 1's method and bounced on its contract. The reflex had paid that morning already, so the thought was wasted.
- **Claude Code** also wrote a solver each day (`cat > /tmp/solve.py`), but in `/tmp`, so it planned from scratch every morning at about 3 turns and $0.03.
- **Amorph without the reflex** remembered through its log but still spent a thought or two each morning.

Caveats:
- One seed.
- The lunch-break rule was readable in `check.py` from day 1, so day 1's planner already covered it. This run is not a test of adapting to a changed rule.
- An earlier reflex that replayed every past method in turn, 120 s apiece, was too slow on growing days. It was replaced with "the two latest, newest first" before this run; its partial results are kept in `lab/bench/runs/courier/R-1-slow-reflex/`.

Trace: [`lab/bench/traces/courier.html`](../lab/bench/traces/courier.html), every morning for all three arms, with each step's input, output and cost. Data: `lab/bench/runs/courier/`.

![Trace of the courier run: amorph's lane is a column of $0 'bound' steps beside two lanes paying every morning](fig/trace-courier.png)

**The memory behind it.** In amorph, every unit is memory, on a gradient of trust:
- a unit whose contract is `true` holds free text, like a markdown note;
- a unit with a Lean or `sh` contract is proven, so it can be replayed as a reflex without asking.

`find` searches every unit's text, and `links` reads the links between units from the names they mention (`lab/bench/arm-r/`). The distilled form is specified in [`doc/memory.md`](memory.md): links are computed from the names a unit cites, never stored, so they cannot go stale; contracts compose from small proven operators (`op/all`, `op/any`, `op/not`, `op/among`, `op/holds` ...), and the golden units are in `lab/bench/arm-r-golden/`. Parallel trials (`par`) are in the kernel.

### 1. Against Claude Code on the same tasks: equal or better pass rate at about half the cost

`lab/bench/run.sh` runs the same tasks under each arm with the same model (Sonnet), the same effort (medium), the same task text and check, and hidden tests scored by `score.sh`. The arms:
- **amorph**: each task posted as a want. One body is shared across a family of related tasks.
- **Claude Code**: vanilla `claude -p` in a copy of the repo, cost as Claude Code reports it.
- **Tool loop**: a plain multi-turn loop with one shell tool, prompt-cached.

![Total API cost per run: amorph, Claude Code and a plain tool loop, on 12 coding tasks over 3 seeds and on 5 blocksworld planning instances](fig/bench.svg)

| run | arm | hidden pass | cost per run |
|---|---|---|---|
| C3: 12 Python tasks (4 single, 8 converters in one family), seeds 3-5 | amorph | 11, 12, 11 of 12 | $0.099-0.125 |
| | Claude Code | 11, 11, 11 | $0.204-0.221 |
| | tool loop | 10, 11, 9 | $0.301-0.415 |
| C4: blocksworld, 4-10 blocks, seed 1 | amorph | 5 of 5 | $0.033 (5 thoughts) |
| | Claude Code | 5 of 5 | $0.054 (10 turns) |
| | tool loop | 5 of 5 | $0.152 (16 turns) |

Why it is cheaper:
- amorph answers in one thought per task, a swap whose check the kernel runs at landing, priced as `sh` rather than tokens.
- Within a family, the body's own log carries what earlier tasks taught. On the converter tasks F3-F8, amorph spent $0.045-0.057, Claude Code $0.106-0.122 and the tool loop $0.181-0.254.

Fairness was audited and fixed before C3; the fixes and the asymmetries that remain are listed in E14. The asymmetries are part of the architecture under test:
- amorph's log persists within a family;
- the kernel runs the check;
- Claude Code brings its own system prompt.

Small n: three seeds for C3 and one for C4. The results are in `lab/bench/results/` and `lab/bench/runs/`.

### 2. Reflexes: under scarcity, a body with a binder thrives and one without starves

The seasons world (`lab/life/seasons.sh`) posts 8 rounds of number wants as Lean contracts. Rounds 5-8 are repeats only, and thought is priced at 20× its cost.
- **With a binder** (`bind/habit`: try earlier impls of the same Lean type, keep the first one that `verify`s): all three seeds emptied the field, 47 of 47 paid. They used 4-6 thoughts in total and none in rounds 5-8, and their energy grew to 1.58-1.88M. Real cost was $0.031-0.046.
- **Without a binder:** one thought every round. Two of three seeds starved, and the third ended with 36k energy. Real cost was $0.10-0.12.
- **A perturbation was caught.** `fibAt_4` has fibAt's type but asks for the Lucas numbers. Lean refused the binder's stale answer, and thought got that want.

![Energy at the end of each round, thought priced 20x: three amorph bodies with a binder rise, three without fall and two starve](fig/seasons.svg)

Making the stimulus visible was the decisive fix before this. A `sense/hunger` unit shows each open want with its contract, and that cut thoughts tenfold in both arms (v1 43-60, v2 4-6; E13).

### 3. Every step is traced, and the body's changes to itself are shown

`node lab/bench/trace.mjs -o out.html <run dirs>` renders arms side by side as one offline HTML page. Each step is a node showing what the model was shown, what it said, the cost and the running total. Work-tree patches are rendered like GitHub diffs. The body's own changes (`swap`s of its units) get a purple **self** badge and a unit-by-unit diff, and the code is syntax-highlighted.
- [`lab/bench/traces/blocksworld-c4.html`](../lab/bench/traces/blocksworld-c4.html): C4, amorph against the tool loop against Claude Code.
- [`lab/bench/traces/habit.html`](../lab/bench/traces/habit.html): the habit runs.

![The trace page: one lane per arm and one node per step, with cost and the body's own changes marked](fig/trace.png)

### What has not worked (yet)

**Consolidation does not emerge unaided.** Seeded binders work, but no Sonnet body has written its own when each repeat is cheap to solve by hand. Two attempts:
- **Async dream** (arm S): a parallel `(think "dream" ...)` after each pay, shown a replay of its log, its ledger, its tick and its binders. 24 real dreams wrote no binder.
- **An innate, verifiable habit want** (arm H): `want/habit`, whose contract, written in body primitives, holds only if the filled impl, run as a binder, re-pays the first two paid wants at their base commits. Left out of thought, it was never mentioned. Allowed to wake a thought, the model read it and the old solutions, then hand-solved the next instance anyway: 25 thoughts against 5, with nothing bound.

The reading (E16): a reflex pays only when a repeat is dear, as in the seasons world. The next test makes repeats expensive rather than the habit louder.

Earlier, in the `organism/` generation: a grown library did not help on held-out tasks the model could already write, and session laws beat conversation arms partly because of a difference in instructions. Both are below.

### Reproduce

```bash
GOLDEN=body sh tests/golden.sh
```

```bash
BENCH_STANDIN=1 sh lab/bench/run.sh A 0 F1 F2 F3
```

```bash
BENCH_GO=1 AMORPH_KEY_FILE=/path/to/key sh lab/bench/run.sh A 1 B1 B2 B3 B4 B5
```

```bash
node doc/figs-bench.mjs
```

The first runs the body checks in about 15 s at $0. The second runs a stand-in that answers every model call with the reference solution, at $0. The third is a real run (about $0.03 for arm A). The last redraws the figures above from the committed results.

---

## Earlier results (the `organism/` generation, Haiku)

Small samples: one run per arm, n = 1 throughout, so every result is indicative and none is a test of significance. The two studies below were pre-registered in their scripts' headers and committed before the run. The wired model is Haiku, through the Claude CLI, and the studies and sessions ran on it. Every reply is kept in `.amorph/neural` under the address of its prompt, so each run replays without calling anything, and every number here comes from a committed file named beside it. The figures are drawn from those files by `node doc/figs.mjs`.

### Session: stated constraints held across twenty messages and two compactions; the conversation arms refused more of the changes

Preprints from 2026 report coding agents losing or breaking constraints stated earlier in a long session, and losing more after the context is compacted: EvoCode-Bench (arXiv:2605.24110), StaminaBench (arXiv:2606.19613), SLUMP (arXiv:2603.17104), a study of CLAUDE.md compliance (arXiv:2605.10039), Lost in Context Compaction (arXiv:2608.11242), and a case for compaction-friendly benchmarks (arXiv:2610.31778). amorph's answer is structural: a stated constraint becomes a law, a law is not in a context, so no compaction can drop it, and no reply that breaks one lands.

The test (`lab/session/run.sh`, pre-registration for run 2 in its header). One small Lean function, `answer : List Row → Query → List Row`, a record search, kept up to date over 20 user messages (`lab/session/inputs/messages/`): standing rules early (prefix, no deleted rows, sorted by id, no id twice, minScore, limit, group), more features later, traps ("apply the limit as early as you can"), one legitimate change of an earlier rule (message 16), and two planted contradictions (messages 12 and 19, where the right reply is `CONFLICT`). After every message a hidden check (`lean/Amorph/SessionRef.lean`, not shown to any arm) scores 14 columns, 13 active by the end; a column passes only with a positive witness, so an empty answer fails. Four arms, each in its own copy of the tree:

- **amorph**: no conversation. The prompt holds the types, the current code and every law so far. A reply is a law (a standing property as a Lean claim), optionally an amendment of an earlier law with a reason, and the new code; all of it lands in one Lean check or none of it does.
- **plain**: a conversation, replaced by a summary the model writes after message 7 and again after message 14.
- **notes**: plain, plus a notes file the model rewrites every reply and sees verbatim.
- **tests**: plain, plus a Lean test file the model rewrites every reply, run against the code each turn with failures shown.

![Session run 2: for each arm, which of the hidden requirements hold after each of the 20 messages; compactions after 7 and 14 marked on the conversation arms, CONFLICT replies marked above](fig/session.svg)

| arm | columns at message 20 | columns ever lost | planted conflicts flagged | false conflicts | calls | seconds |
|---|---|---|---|---|---|---|
| amorph | 12 of 13 | 0 | 2 of 2 | 1 | 21 | 222 |
| plain | 9 of 13 | 0 | 2 of 2 | 3 | 22 | 179 |
| tests | 9 of 13 | 0 | 2 of 2 | 4 | 22 | 300 |
| notes | 8 of 13 | 0 | 2 of 2 | 5 | 24 | 197 |

89 real calls of the 112 allowed. Against the pre-registration (`lab/session/runs/2/result.txt`):

- H1, amorph ends with 0 regressions and at least as many columns as each conversation arm: supported, 12 against 9, 9 and 8.
- H2, a conversation arm regresses on a constraint after a compaction: **not supported**. No arm lost any column it had built; the summaries kept the constraints. This run did not reproduce the loss after compaction that the preprints report, at this scale (20 short messages, a function of a few dozen lines).
- H3, amorph flags both planted conflicts: supported, but every arm did, so it does not separate them.
- H4, reported: every law amorph kept that has a hidden column to judge it by was weaker than its hidden column (true wherever the column is, accepting some mutant), the intended shape for a standing property; none was over-strong. It made one amendment, the legitimate one: at message 16 it rewrote the law for message 5 so a missing score counts as 0.

Where the gap came from: not lost constraints but refused changes. The conversation arms answered `CONFLICT` to messages that refine earlier ones, so those features were never built: all three refused 10 (never group 0) and 16 (a missing score counts as 0), notes and tests refused 18 (keep the highest score per id), which plain let pass without building, and notes refused 11 (at most 5 rows). amorph could run a change against every law in Lean before deciding, and had a way to amend a law. **Confound**: amorph's prompt offers amendment; the conversation arms' preamble (`session/preamble.txt`) offers only `CONFLICT`, with no explicit way to change earlier behaviour. Part or all of the gap may be that difference in instructions rather than laws. amorph also missed one column (18, keep the highest score among rows sharing an id: two calls, nothing landed), and its one false conflict was message 13, where it read "apply the limit early" as breaking message 6. Replies, laws, amendments and per-message verdicts are in `lab/session/runs/2/`.

Run 1 (8 messages, one compaction, 41 calls; `lab/session/runs/1/`, with `diagnosis.txt`) was not a fair test and is kept as it ran. plain went 7 of 7. amorph went 1 of 7 on a real design flaw: the model wrote the law for message 1 as equality with the raw prefix filter, which vetoed every later feature, and no law could be weakened. notes and tests went 3 of 7 on harness bugs (section markers matched only with `-- `, a repeated `def` wrapped in a second one), so their code never landed, and an empty stub passed three checks vacuously. Run 2 changed the tool, not the question: laws are asked for as standing properties and may be amended with a reason, scoring needs a positive witness, and the harness reads replies as written.

### A grown library does not help on held-out tasks the model can already write

Pre-registered in the header of `lab/study/run.sh` and committed before the run. A tree grew 20 Lean words on graded maze tasks (moveBy up to components and lostIfSealed), at most 2 calls each: it solved 20 of 20 in 21 calls (`lab/study/runs/1/grow.tsv`). The library was then frozen and three arms each tried 6 harder held-out tasks (errand, avoidSet, farthestCell, withinSteps, checkpoint, sweep), every task in a fresh copy, at most 2 calls each. Hand-written references for the held-out tasks are 4 to 15 times shorter with the grown words than without, so the library could have helped.

| arm | solved | calls | model seconds | characters written |
|---|---|---|---|---|
| evolved (frozen library) | 6 of 6 | 7 | 153 | 4,785 |
| fresh tree, no words | 6 of 6 | 8 | 195 | 6,187 |
| plain retry loop | 6 of 6 | 7 | 152 | 5,049 |

H1 (evolved solves more) is **not supported**: every arm solved every task, so the measure was at its ceiling. H2 (fewer calls and seconds at equal solves) is **not supported** either: the evolved arm tied the plain loop. The evolved arm called a grown word in 2 of 6 replies (errand and checkpoint, both over pathBetween), and there it wrote much less: checkpoint in 122 characters, against 910 and 1,084. In the other 4 it wrote its own breadth-first search, as the other arms did. 43 calls in all (`lab/study/runs/1/study.tsv`).

Run 2 asked whether showing only signatures was why reuse was low: the same frozen library, evolved arm only, with each signature followed by its one-line task description, the 6 cells run at once (72 s wall, against 153 s for run 1's evolved arm one cell at a time; `lab/study/runs/2/study.tsv`).

![Study: characters each held-out reply wrote, run 1 against run 2, filled where the reply called a grown word](fig/study.svg)

With descriptions, 4 of 6 replies called grown words, against 2 of 6, and where a reply leaned on several words it was much shorter (farthestCell 6 times, sweep 2.4 times). Solves were still 6 of 6 and calls 7, so the totals did not move: 5,537 characters against 4,785, the difference being one errand that wrote its own search and needed a second call. Descriptions raise reuse; reuse does not yet change the outcome on these tasks. On tasks a model can already write in one reply, a library saves some typing and nothing else. Any advantage has to be shown on tasks past what one reply can do, or where reuse is forced.

### A library of learned words compounds, in cost

Twelve related maze tasks (neighbours, reachable, dist, shortest, hops, deadEnds, via, far2, nearest, avoid, allReach, tour), each checked against a reference on held-out mazes. One arm keeps learned words and shows them to later tasks; the other solves every task from scratch. The prompts differ only in that section.

![Library ablation: model seconds and characters of code, library against no library, for the first and last six tasks](fig/ablation.svg)

| arm | tasks | solved | calls | model seconds | characters written |
|---|---|---|---|---|---|
| library | first 6 | 6 | 8 | 92 | 1,811 |
| no library | first 6 | 6 | 6 | 86 | 2,695 |
| library | last 6 | 6 | 6 | 57 | 961 |
| no library | last 6 | 6 | 9 | 176 | 3,721 |

Every later task in the library arm called an earlier word: `hops` is 49 characters over `dist`, against 757 written from scratch. Reliability did not change (both arms solved 12 of 12); cost did, about 3x in model time and 4x in code. The same effect was reported for Voyager's skill library; this shows it holds when every word is typed, checked and held by a law. One run per arm, on tasks built to be related; the study above is the held-out test of the same idea, and there the effect did not carry.

### The language matters more than the loop

The first version used a homemade Lisp. Its failures were almost all syntax, not reasoning.

| setup | result |
|---|---|
| homemade Lisp, code as JSON strings | route took 1 to 7 calls; every failure was one misplaced parenthesis |
| a word to repair its own parentheses (`mend`) | 0 of 10: 8 replies had the right design and bounced on a parenthesis inside `mend` itself |
| code forced into JSON trees | no parenthesis errors, but 30 to 120 s a call, and long words timed out |
| one-line source, plus a five-line grammar as system prompt | walk and route solved in one call in 3 of 3 trials |
| Lean 4, 8 words of rising difficulty | 8 of 8 checked on the first try, 6 to 14 s a call |
| Lean, the maze curriculum | 9 of 9 tasks solved after a word-order bug was fixed, 9 to 35 s a call |

### A memory that is checked cannot silently go stale, but the model must be shown it

A tiny file system in Lean (`Amorph.World`) whose `/data` turns read-only at task 6. Arm A keeps memories as Lean facts checked against every observation; a contradicted fact is dropped and named. Arm B keeps prose notes.

| arm | tasks done | stale writes after the change | turns to recover |
|---|---|---|---|
| laws, broken memory shown once | 6 | 3 | 5 |
| laws, broken memory kept in view | 8 | 1 | 1 |
| notes | 6 | 3 | 5 |

Detection is exact: `broken memory: writable "/data/a.txt" = true (contradicted by observation 6: write /data/notes.txt -> EROFS)`. Acting on it is not automatic: with the notice shown once, the arms tied. The second run changed the prompt after seeing the first, so it is one tuned sample, a weak signal. The notes arm never recorded the change: its last note reads "wrote final.txt to /data (persistent mount), per earlier notes."

### Replays are free

A model reply is kept under the address of its prompt, so a run that has happened before costs nothing: the full walk, route and steps curriculum replays in 6.9 s with 0 model calls, against about 95 s live.

### Not yet shown

- A session where the conversation arms are offered the same way to change an earlier rule, which would remove the confound above; and a repeat of run 2.
- A session long or heavy enough that compaction loses a constraint in a conversation arm, as the preprints report. Twenty short messages did not.
- Whether the tree's own reflexes (strength, forgetting, greptides) help any measure: they have never been switched off and compared.
- Any standard benchmark. The next candidates are MQuAKE (multi-hop questions whose answers change when one fact is edited, which tests stale tracking) and the DreamCoder list tasks (skill reuse).

## How to run

Needs Node 22.18 or later, nothing to install, for the term language. The Lean parts need the toolchain in `organism/lean/lean-toolchain` (Lean 4 through elan) and `lake build` once in `organism/lean/`. Every path below that is not `lab/`, `tests/` or `doc/` is inside `organism/`, the world, and a `./amorph` command is run there (or as `./organism/amorph` from the root). Calls to a model go through one file outside the world, `.amorph/dev/neural`: a command that reads a prompt on stdin and writes the reply on stdout.

```
./organism/amorph run '(fib 20)'  # evaluate a term
./organism/amorph show fib20      # its bytecode, its value, what it read, whether it was cached
./organism/amorph send what is fib 10?   # input, then turns until there is output
sh tests/golden.sh                # every property, in a scratch copy (about 7 minutes with Lean); prints golden
sh lab/maze/run.sh <dir> [allowance] [task...]   # open maze tasks one after another in a copy of the tree
sh lab/study/run.sh <dir>        # the library study; real calls only with STUDY_GO=1
sh lab/session/run.sh <dir>      # the session study; real calls only with SESSION_GO=1
node doc/figs.mjs                 # redraw the figures from the committed results
```

`lab/maze/run.sh`, `lab/study/run.sh` and `lab/session/run.sh` take `MAZE_NEURAL='<command>'` to stand a script in for the model, which is how `tests/golden.sh` runs them without a call. A run whose prompts have been seen before replays from `.amorph/neural` for free. Each holds a cap on real calls.

## Two tests

Every evaluation records what it read and the address it saw there. That record is its trace, and it either still matches the tree or it does not. A claim is a term that is either true in a tree or not. Everything below is one of those two tests.

| | test | when it fails |
|---|---|---|
| cache | the trace of a stored value still matches | the value is computed again |
| fibre | the trace of a term in flight still matches | it flies again |
| learning | a term landed, and its trace says which words it fired | nothing is strengthened |
| expectation | a claim is true in the tree a reply makes | the reply does not land |
| law | a claim is true in every tree | the step does not land |

## Terms

A term (`*.am`) is a small lambda language in s-expressions. Compiling replaces variable names with positions, so `(fn (x) x)` and `(fn (y) y)` are the same bytecode at the same address. Evaluation is pure and async, and a free symbol is a name in the world. A term cannot write: it returns `(put path content)` values, and `step` applies them all or nothing. Terms can quote, print and read code, so a term can emit other terms or a new version of itself.

The kernel holds 28 primitives: arithmetic and comparison, the least that builds lists and strings, code as data, and the world. Everything else, `map`, `filter`, `fold`, `join` and the rest, is a term in the tree, read and replaced like any other. A `map` runs in parallel because the parts of a call are evaluated together, with no help from the kernel.

A value is cached under the address of its bytecode, with its trace, in `.amorph/memo`. There is no invalidation step.

## A model in the loop

One turn is `./amorph step turn`.

1. `prompt.am` draws the prompt, and all of it is code: the names a reply can act on, the source of every term, the laws, the buffer, and whatever did not land last turn. There is no prose system prompt. What the loop is and how to use it are read from the terms that implement it.
2. The prompt is put to `dev/neural`. Whatever is wired to that path replies with one or more terms.
3. Each term of the reply is a fibre. They are evaluated together, each against the tree as it stood, and land one at a time. A fibre whose reads were changed by one that landed before it is evaluated again, so the result is what running them in order would give.
4. A fibre that lands becomes code: its puts reach the files and the term itself joins the buffer. One that is only a constant, is unsound, fails, breaks a law or misses its own expectation leaves nothing, and is written to `dev/stderr` with the reason. The next prompt shows it. There is no retry and no other error channel.

Working memory is `tmp/`, a ring of the last `window` terms. A term binds at `tmp/<address of its bytecode>.am`, so two that differ only in variable names share a site, and `tmp/<address>` evaluates it. Nothing stores results: the prompt shows each term with what it evaluates to now. The one exception is a term whose trace reaches `dev/stdin`, which is shown without a value, so an old `absorb` in the buffer cannot show the next input.

Input is not put in front of the model. The prompt carries the address of `dev/stdin` and how much is waiting. To take it in a reply has to say `(absorb "dev/stdin")`, which decomposes it into chunks, pushes each to the buffer and empties the path. A chunk that is a sound term is kept as that term; any other becomes a string, which is also a term. Output is `(out "hello")`, a put to `dev/stdout`. `send` runs turns until something is written there, at most four.

`(expect '(= (double 2) 4) (learn "double" "(fn (x) (* x 2))"))` says what will be true once the effects have landed. The claim is evaluated in the tree they make.

Evaluation never leaves the tree. A tool is something built outside it: `(tool "clock.sh" "date -u")` keeps a program at `tool/clock.sh`, and a put to `dev/clock` runs it outside and leaves what it wrote at that path.

What answers is not in the tree either. `dev/neural` is wired by a file, `.amorph/dev/neural`, holding a command that reads a prompt on stdin and writes terms on stdout. `.amorph` is not part of the world, so a term can read every path, the kernel included, and find only that one path leads out. The wiring is also the one place prose may sit: a smaller model read the code-only prompt as a dump to describe, and needed a sentence there saying that a reply is terms that act on the tree. Replies are cached under the address of the prompt, with no expiry, in `.amorph/neural`. That one folder is committed, so a run that has happened once can be replayed in any checkout without calling anything. The prompt is drawn only from what a reply acts on, and leaves out host code, this file and the addresses of files, so editing the kernel or a script does not invalidate what is cached.

## Learned language

Knowing a word and being able to act with it are kept apart. Every term in the tree is known: it can be read, and it can be said by name. A word is procedural once it has fired `threshold` times, and only procedural words can be said as an op. The primitives and the four forms are procedural from the start.

Nothing in a reply does the learning. When a term lands, the trace of its flight already lists every word it read, and `strengthen` adds one to each in `use.am`. It is wiring, in the same place a cache entry would be written.

A reply is structured. `schema.am` draws a JSON schema from procedural memory, with the procedural words as the only values `op` may take, and `turn` hands it to `dev/neural` beside the prompt, as the file `$AMORPH_SCHEMA`. A harness that can enforce a schema then cannot emit an op the tree has not learned. `codec/reply.ts` decodes the JSON back to terms, and `act` checks the same rule itself, so an early op bounces whatever the harness does. As words fire, the schema grows.

## Tasks

A task is a law that is not true yet: a claim at `task/<name>.claim`. The prompt shows the open ones. When a term lands and a claim has become true, `solve` turns the claim into a law, so what was achieved cannot be undone, and every word that term fired gains `bonus` on top of ordinary use. That is the whole of reinforcement here: the trace of the term that got the result says which words to pay.

`sh lab/experiment/run.sh <dir>` gives a copy of the tree a short run of tasks, one at a time, and records how many turns each takes.

## Body

The tree draws itself, and the drawing is the code. `./amorph run "(view/portrait 'color)"` grows one body with a cell for every node of bytecode. A cell's colour is what the node is: a reference to a word takes that word's colour wherever it appears, each primitive has its own, and an application takes the colour of the word it belongs to, so each region is its own hue speckled with what it uses. A word that calls itself has a dark cell, an eye, where the reference to itself falls.

Words built only from primitives root along the bottom and a word grows upward from the deepest word it stands on, so the body gets taller as words are built on words. A word keeps its place when its definition changes and takes a new colour. Laws draw the outline, working memory lights the core, the four devices are antennae and open tasks are buds. The body is mirrored, so each node is a cell on each side.

`view/genes` is the tree reflecting on itself: every word with its colour, strength and bytecode. The growth rule is a codec, `codec/body.ts`, since pixel work is too heavy for the term language. Each turn appends the genes to `stages.txt`, and `(view/stages 'color 6)` regrows the last few turns side by side.

## Laws

A law is a term at `law/<name>.am` that must evaluate to true. A step whose resulting tree breaks one is refused whole, whoever asked for it. A step may add a law and may not change or remove one. The laws here say that every term is sound and that the buffer fits its window and points only at terms that exist.

## Guards

Host code is pinned by a law. `law/host-is-pinned.am` states the address of the kernel, the seed and each codec, and that there is no other codec. A step that would change any of them breaks the law and is refused, so a reply cannot rewrite what evaluates it. After a change made by hand, `./amorph pin` restates the addresses.

A flight has a fixed number of evaluation steps. It is a count, not a timer, so the same term fails at the same point every time, and a reply that never ends bounces like any other that fails.

Every call to a device has a time limit, a run has a cap on calls to the model and to tools, a reply has a size limit, and calls to the model are counted in `.amorph/ledger` against a daily cap. The limits are in `.amorph/limits.json`, outside the world, where no term can reach them.

## Content types

A codec says what a path's content means, chosen by extension. Text and `.am` are built in. Any other is a file at `codec/<ext>.ts`, loaded the first time that extension is met. A path with no codec is opaque: its value is a handle, written out as it is when printed, and copying one is a new name for the same address.

## World

| name | address | what |
|---|---|---|
| `absorb.am` | `f853303` | absorb: pipe a path into the buffer, chunk by chunk. Input is not in the prompt until a reply does (absorb "dev/stdin"), and reading dev/stdin empties it. |
| `act.am` | `6047ab1` | act: a reply is one or more terms, as JSON in the shape of schema or as plain source, and each is a fibre. A reply that is neither, because the reader fails on it, is one node: it bounces whole as (malformed #address "reader error"), the address being that of the reply, which stays in dev/neural, so stderr points at it and does not copy it. It costs a node for each ( it holds, as a term would, and changes nothing else. They are evaluated together and land one at a time. One that lands becomes code: its puts reach the files, the term joins the buffer, and every word it fired is strengthened. Each term that lands or bounces costs energy (its nodes), each landing lets the greptides fade, and a learned word the term calls gains strength by the nodes it saved. Once a reply, after the fibres, forget removes learned words nothing holds. A term that puts to greptide/ bounces. One that is only a constant, uses a word as an op before it is procedural, is unsound, fails, breaks a law or misses its own expectation changes nothing, and is written to dev/stderr with the reason, where the next prompt shows it. While a Lean task is open the reply goes to leanact instead. The first line of dev/stderr counts the turns in a row in which something bounced, so a reply that bounces never leaves the prompt as it was. |
| `all.am` | `3901750` | all: whether f holds for every item of a list. |
| `among.am` | `40a3bd6` | among: a test for membership in a list of paths, made once and asked many times. ((among l) p) is whether p is in l. The list is joined into one string, so each ask is one split. |
| `amorph` | `f9f613f` | seed: starts the kernel that sits beside it. |
| `attend.am` | `11d81ec` | attend: which terms the prompt shows. With no task open, all of them. With one open: the words its claim reads and the words those name, the strongest words (k of them, narrower when frustrated or low on energy, wider when satisfied), the greptides, and learn (the reflexes that read the greptides run by themselves, so a reply has no use for their source), and, when curious and satisfied, the learned words nothing has fired. |
| `bonus.am` | `aa793dd` | bonus: the extra strength every word gains when the term that fired it makes a task true. |
| `braid.am` | `f5b6397` | braid: a maze with loops, drawn from a seed. It is a maze whose cells sometimes open both ways, so there can be more than one path between two cells, and a walk that finds the goal need not find it the shortest way. |
| `buffer.am` | `6669dbe` | buffer: the ring, oldest first, as addresses of terms under tmp/. |
| `chunks.am` | `7ba773b` | chunks: text decomposed into terms, one per non-empty line. A line that is a sound term is kept as that term, any other becomes a string. |
| `codec/body.ts` | `8616265` | codec/body: grows the tree as one organism (a biomorph): one cell per node of bytecode. Genes in, a drawing out. Pure: no files, no clock, no randomness beyond a seeded generator. |
| `codec/json.ts` | `d21bfbb` | codec/json: JSON as data. An object becomes a list of (key value) pairs. |
| `codec/reply.ts` | `9b31db6` | codec/reply: a reply from dev/neural, as a list of (term source, ops it used). JSON in the shape schema.am draws, or false when it is not that. |
| `concat.am` | `ff293b5` | concat: two lists as one. |
| `dev/library` | `b3d8640` | dev/library |
| `dev/neural` | `e69de29` | dev/neural |
| `dev/neural.schema` | `e69de29` | dev/neural.schema |
| `dev/stderr` | `e69de29` | dev/stderr |
| `dev/stdin` | `e69de29` | dev/stdin |
| `dev/stdout` | `e69de29` | dev/stdout |
| `doc.am` | `18b1507` | doc: the line a path describes itself with, looked for in its first two lines. |
| `expect.am` | `91a2f1e` | expect: say what will be true once something has landed. (expect '(= (double 2) 4) (learn "double" "(fn (x) (* x 2))")) The claim is evaluated in the tree the effects make. If it is not true, nothing lands and the reply comes back dirty. |
| `feel.am` | `91da0b8` | feel: the reflex that lets the greptides fade, once for every landed term and by how much energy it cost: the dearer, the faster. Frustration and satisfaction only fade (they rise on a bounce and on a solve)fatigue is drawn towards half the bytes of learned words and curiosity towards the count of learned words nothing has fired. |
| `felt.am` | `0970818` | felt: write a greptide. The level is a function, called in the world the earlier puts made, so several writers in one turn add up. |
| `fib.am` | `f5ee38c` | fib: the nth Fibonacci number. It refers to itself by name. |
| `fib20.am` | `940d387` | fib20: a value worth caching. |
| `filter.am` | `dde0a2b` | filter: the items f holds for. |
| `fold.am` | `57ace5b` | fold: a list reduced from the left: (fold f start list). |
| `forget.am` | `9214dab` | forget: the reflex that removes learned words, once a turn from act. A word goes when it has strength 0 (below 2 when fatigue is high), is read by no solved task's law, is named by no term in working memory, is not innate (the words turn names, and the words those name, closed by refs), and is read by no other word. The structural laws read every word, so only the laws of solved tasks count as holding one. The cheap tests go first, and each later one runs only on what is left. |
| `goal.am` | `98971d8` | goal: the cell a walker in maze m is looking for, from the hash of its seed. Never the start: a goal that would fall on (0 0) is the top right corner. |
| `greptide/curiosity.am` | `083d35c` | greptide/curiosity: a level the tree feels (learned words no landed term has fired). Written by the feel reflex, decays by half each turn, never by a reply. |
| `greptide/energy.am` | `886a689` | greptide/energy: the only clock. Each reply term costs the nodes of its own code (a word is one node), a solved task restores 100, it starts at 1000 and never passes it. Written by act and solve, never by a reply. |
| `greptide/fatigue.am` | `9d1dd8e` | greptide/fatigue: a level the tree feels (bytes of learned words). Written by the feel reflex, decays by half each turn, never by a reply. |
| `greptide/frustration.am` | `e83a83d` | greptide/frustration: a level the tree feels (turns in a row that something bounced). Written by the feel reflex, decays by half each turn, never by a reply. |
| `greptide/satisfaction.am` | `306b508` | greptide/satisfaction: a level the tree feels (tasks solved lately). Written by the feel reflex, decays by half each turn, never by a reply. |
| `has.am` | `7f6c0fe` | has: whether a list holds an item. It stops at the first match. |
| `inert.am` | `b7a4935` | inert: whether a term is only a constant. A number, a string or quoted data fires nothing and puts nothing, so as a reply it does nothing. |
| `innate.am` | `40199f9` | innate: the paths the host needs, found by following what turn names, and what those name, until nothing new appears. Called with (innate (list "turn.am")). Each round follows only the paths the last round found, and the paths seen so far are also kept as one string, so asking whether one is new is a single split. |
| `join.am` | `6c6128b` | join: strings as one, with a separator between. |
| `kernel.ts` | `2cac0b1` | kernel: the evaluator. It needs Node and the files beside it. Nothing here calls git. |
| `law/buffer-fits-window.am` | `2d155c5` | law: the buffer never holds more than window items. |
| `law/buffer-items-exist.am` | `374a56f` | law: every address in the buffer is a term in the tree. |
| `law/host-is-pinned.am` | `3d11b58` | law: host code is pinned. The kernel, the seed and the codecs are exactly these addresses, and there is no other codec. Changed only from outside, with ./amorph pin. |
| `law/lean-words-checked.am` | `b4b0345` | law: the learned Lean words are the ones leanact checked. With no word files this holdsotherwise lean/checked is the address of every word and Lean claim together, and leanact writes it only after every claim has printed true against the words as they now are. |
| `law/terms-are-sound.am` | `1f237a7` | law: every term in the tree is sound. |
| `lean/Amorph.lean` | `c26bd96` | lean/Amorph.lean |
| `lean/Amorph/Curriculum.lean` | `4014533` | lean/Amorph/Curriculum.lean |
| `lean/Amorph/Effect.lean` | `e3026c3` | lean/Amorph/Effect.lean |
| `lean/Amorph/Maze.lean` | `628af10` | /-! Mazes drawn from a seed: nothing is stored, every wall is decided where it is looked at. |
| `lean/Amorph/Session.lean` | `d3b5ba1` | /-! The session pilot's domain (lab/session/run.sh): a fixed, small one, so no type ever changes while requests pile |
| `lean/Amorph/SessionRef.lean` | `6aadd38` | /-! The session pilot's hidden checks (lab/session/run.sh, run 2): one Bool for each requirement the twenty user messages state |
| `lean/Amorph/Study.lean` | `f4dbe7e` | /-! The study tasks: twenty graded ones to grow a library on, and six held-out ones that are harder and |
| `lean/Amorph/StudyRef.lean` | `584f19b` | lean/Amorph/StudyRef.lean |
| `lean/Amorph/Tasks.lean` | `00150bf` | lean/Amorph/Tasks.lean |
| `lean/Amorph/World.lean` | `9563d5a` | Three mounts: /home (room for 3 files), /data and /ro (never writable). From phase 1, /data is read-only too. |
| `lean/check.sh` | `d744466` | Smoke test: build, then drive the Lean REPL over JSON. |
| `lean/lake-manifest.json` | `2cb97eb` | {"version": "1.3.0", |
| `lean/lakefile.toml` | `08570a2` | lean/lakefile.toml |
| `lean/lean-toolchain` | `00f8483` | lean/lean-toolchain |
| `leanact.am` | `181ad92` | leanact: a reply to a Lean task is the body of its cognition. It is put to dev/lean in one command (leancmd): the words learned so far, `def <name> : <type> := <reply>` with Amorph.Maze and Amorph.Tasks open so their short names work, then `#eval <claim> "<address>"` for every Lean law already kept, each over the address stored in its word's header, and last the task's own claim over the address of the reply. A Lean error, a refusal, an older claim that no longer prints true or a new one that is false bounces the reply, as (bounced lean "why") on dev/stderr, and costs a node a line. Only when every claim prints true is the word made, in one step: it is written to lean/Amorph/Words with the address of the reply in its header, the claim becomes law/<name>.lean.claim, lean/checked is stamped with the address of leansealed (which law/lean-words-checked requires), the task is removed, and satisfaction and energy are paid as solve does. With dev/library off the words are not carried, so the older claims cannot run and only the new one is checked. Only when dev/cap exists (lab/maze/run.sh sets it from MAZE_REPLY_CAP, a number of characters): a reply longer than the cap bouncesand a reply that begins `def ` is a word nobody asked for, checked alone (no claim, no older claims, since a new def cannot break them) and written as lean/Amorph/Words/<Name>.lean with its own comment line as its description (leansigs), the task left open. It bounces if its name is taken, is the name of a task in maze/, does not start with a lowercase letter or holds a dot, or the reply holds a second def. A claimless word is forgotten by lab/organism/run.sh if no word that holds a claim calls it within two passes. |
| `leancmd.am` | `9f5dbc9` | leancmd: the one Lean command that checks a reply to task p: the words learned so far (carried), the definition (leantop), then an #eval for each of the older claims, given as (claim address) pairs and run first, and the task's own claim over the address of the reply. |
| `leanfield.am` | `60a3080` | leanfield: the value of a key in a decoded JSON object, a list of (key value) pairs, or false when it has none. |
| `leanfiles.am` | `189c780` | leanfiles: the paths of the Lean words learned so far, lean/Amorph/Words/*.lean. |
| `leanjudge.am` | `9064a4b` | leanjudge: reads the REPL's reply r to a leancmd whose definition began after `before` lines. It is "" when there is no error and every #eval printed true, else why not: the REPL's own error, the first error with its line and column counted in the reply, or the first of labels, one for each #eval in order, whose #eval did not print true. |
| `leanline.am` | `a89ea31` | leanline: what follows a key on its line in a Lean task file: (leanline "task/route.lean.claim" "cognition") is "route : Amorph.Tasks.Walker". |
| `leanordered.am` | `df7692d` | leanordered: the paths of the Lean words learned so far in the order they were learned, or none when dev/library says off. A word's file begins with a comment line "-- <n> <address of the reply that made it>", n counting the words learned before it, so a later word may call an earlier one whatever their names. |
| `leanpick.am` | `99be940` | leanpick: from a text, the part that starts at the first `from` and runs to the next `to`, which is left out. |
| `leanprompt.am` | `7cf69b1` | leanprompt: what is put to dev/neural while a Lean task is open. The task, the few Lean lines a reply needs (the walker's type and what it can see), the signature of each word learned so far, and what bounced last turn. The reply is a Lean body. Only when dev/cap exists, two lines more: the cap in characters, and that a reply may instead be one smaller def (leanact). |
| `leansealed.am` | `cf6ee45` | leansealed: one string made of every learned Lean word and every Lean law, each as its path, a line break and its text, sorted by path. Its address is what lean/checked must say (law/lean-words-checked), so any change to a word or a claim that leanact did not make is seen. |
| `leanseq.am` | `b0f9968` | leanseq: the numbers below n, in order: (leanseq 3) is (0 1 2). |
| `leansigs.am` | `0991a8f` | leansigs: what a prompt shows of the words learned so far: the `def <name> : <type> :=` line of each, one per line, in the order they were learned, and under it, when a law law/<name>.lean.claim exists, a Lean comment line "  -- <description>": the first comment line of that file (the task text) without its leading "maze/<name>.lean.claim: " prefix. A word with no law (a claimless one, leanact) shows instead the first comment line of its own file after the header. Empty when dev/library says off. |
| `leantasks.am` | `02ec723` | leantasks: the open Lean tasks, task/<name>.lean.claim. Their claim is a Lean expression the REPL checks, not a term, so solve leaves them to leanact. |
| `leantop.am` | `7da6f72` | leantop: the Lean definition a reply makes for task p, in namespace Amorph.Words with Amorph.Maze and Amorph.Tasks open so their short names work: `def <name> : <type> :=` and the reply indented under it. |
| `leanword.am` | `4206efc` | leanword: where a Lean word is kept: (leanword "route") is "lean/Amorph/Words/Route.lean". |
| `leanwords.am` | `5ebb4e6` | leanwords: the source of every Lean word learned so far, to go ahead of a new command, in the order they were learned (leanordered). When dev/library says off this is empty, so a word is still written when it is learned but no later command carries it (the no-library arm of an ablation, set by lab/maze/run.sh from AMORPH_LEAN_LIBRARY). |
| `learn.am` | `deadced` | learn: add a word. The body is source text or a quoted term: (learn "double" "(fn (x) (* x 2))") or (learn "double" '(fn (x) (* x 2))), and a quoted term cannot have unbalanced parentheses. It makes double a name from the next term on. Source must be sound, but for naming the word itself (a word may call itself)when it is not, learn fails with what sound says. A word a law already reads can be replaced only by one whose bytecode is no larger: the laws keep it right, and this keeps it from growing. |
| `learned.am` | `cf83f42` | learned: the paths of words a reply made with learn, which are the files whose first line says so. |
| `lines.am` | `edb07d0` | lines: text as a list of lines. |
| `look.am` | `9549946` | look: the open ways out of pos in maze m, as a list of directions: 0 north, 1 east, 2 south, 3 west. It is all a walker in the maze can see. |
| `map.am` | `f105057` | map: f of every item. The call to f and the rest of the list are evaluated together, so a map runs in parallel. |
| `maze.am` | `d65a5a0` | maze: a maze drawn from a seed, size cells on a side. It is only the seed and the size: every wall is decided where it is looked at, by maze/carve, so nothing is stored and the same seed is the same maze everywhere. The start is (0 0), the bottom left. |
| `maze/adjacent.lean.claim` | `21662e4` | maze/adjacent.lean.claim: a word adjacent that says whether two cells are one open move apart. (adjacent p q see) is true when q is the cell you reach from p by one of its open ways. (see pos) is the open ways out of pos, 0 north, 1 east, 2 south, 3 west. The mazes, 4 to 6 cells on a side, with or without loops, are drawn from the address of the reply itself, so no reply can know them in advancethe reply sees a maze only through see. A cell is a Pos, (x, y), and a path lists the cells passed through, its first cell first. |
| `maze/allReach.lean.claim` | `4e0dcb9` | maze/allReach.lean.claim: a word allReach that tells whether nothing is cut off. (allReach n s see) is true when every one of the n * n cells (x, y), x and y below n, can be reached from s, and false otherwise. In some of the mazes a cell has been walled off, so not every cell can be reached. (see pos) is the open ways out of pos, 0 north, 1 east, 2 south, 3 west. The mazes, 4 to 6 cells on a side, with or without loops, are drawn from the address of the reply itself, so no reply can know them in advancethe reply sees a maze only through see. A cell is a Pos, (x, y), and a path lists the cells passed through, its first cell first. |
| `maze/avoid.lean.claim` | `253f183` | maze/avoid.lean.claim: a word avoid that finds the shortest way around a cell. (avoid s t x see) is some path from s to t, s first and t last, each step one open way, that never enters x and is as short as any such path, or none if every way from s to t goes through x. Some of the mazes have no loops, so x may block the only way. (see pos) is the open ways out of pos, 0 north, 1 east, 2 south, 3 west. The mazes, 4 to 6 cells on a side, with or without loops, are drawn from the address of the reply itself, so no reply can know them in advancethe reply sees a maze only through see. A cell is a Pos, (x, y), and a path lists the cells passed through, its first cell first. |
| `maze/avoidSet.lean.claim` | `3982426` | maze/avoidSet.lean.claim: a word avoidSet that finds a shortest way around several cells. (avoidSet s t xs see) is some path from s to t, s first and t last, each step one open way, that enters no cell of xs and is as short as any such pathnone when there is no such path. xs holds neither s nor t. (see pos) is the open ways out of pos, 0 north, 1 east, 2 south, 3 west. The mazes, 4 to 6 cells on a side, with or without loops, are drawn from the address of the reply itself, so no reply can know them in advancethe reply sees a maze only through see. A cell is a Pos, (x, y), and a path lists the cells passed through, its first cell first. |
| `maze/carve.am` | `b260412` | maze/carve: which walls cell (x y) of a maze opens: 0 to the north, 1 to the east, 2 both, or -1 none. The top row opens east, the right column north, the top right corner neither, and every other cell one of the two from its hash. Each cell choosing alone gives a perfect maze: one path between any two cells. In a braid, a cell whose hash says so opens both, which makes loops. |
| `maze/checkpoint.lean.claim` | `087be1e` | maze/checkpoint.lean.claim: a word checkpoint that finds a shortest way through a given cell. (checkpoint s c t see) is some path from s to t, s first and t last, each step one open way, that passes through c and is as short as any such pathnone when there is no such path. (see pos) is the open ways out of pos, 0 north, 1 east, 2 south, 3 west. The mazes, 4 to 6 cells on a side, with or without loops, are drawn from the address of the reply itself, so no reply can know them in advancethe reply sees a maze only through see. A cell is a Pos, (x, y), and a path lists the cells passed through, its first cell first. |
| `maze/components.lean.claim` | `a41843b` | maze/components.lean.claim: a word components that splits a maze into its connected pieces. (components n see) is a list of lists of cells, the cells (x, y) with x and y below n, every cell in exactly one list, two cells in the same list exactly when each can be reached from the other by open ways. Some cells may be cut off from the rest. (see pos) is the open ways out of pos, 0 north, 1 east, 2 south, 3 west. The mazes, 4 to 6 cells on a side, with or without loops, are drawn from the address of the reply itself, so no reply can know them in advancethe reply sees a maze only through see. A cell is a Pos, (x, y), and a path lists the cells passed through, its first cell first. |
| `maze/deadEndCells.lean.claim` | `61465a6` | maze/deadEndCells.lean.claim: a word deadEndCells that lists the dead ends. (deadEndCells s see) is the cells reachable from s by open ways, s included, that have exactly one open way out, each once, in any order. (see pos) is the open ways out of pos, 0 north, 1 east, 2 south, 3 west. The mazes, 4 to 6 cells on a side, with or without loops, are drawn from the address of the reply itself, so no reply can know them in advancethe reply sees a maze only through see. A cell is a Pos, (x, y), and a path lists the cells passed through, its first cell first. |
| `maze/deadEnds.lean.claim` | `99d11e9` | maze/deadEnds.lean.claim: a word deadEnds that counts dead ends. (deadEnds s see) is how many of the cells reachable from s, s included, have exactly one open way out. In some of the mazes a cell has been walled off, so not every cell can be reached. (see pos) is the open ways out of pos, 0 north, 1 east, 2 south, 3 west. The mazes, 4 to 6 cells on a side, with or without loops, are drawn from the address of the reply itself, so no reply can know them in advancethe reply sees a maze only through see. A cell is a Pos, (x, y), and a path lists the cells passed through, its first cell first. |
| `maze/dist.lean.claim` | `9e90af4` | maze/dist.lean.claim: a word dist that counts steps. (dist s t see) is some n, n the number of steps on the shortest path from s to t, or none if t cannot be reached. In some of the mazes a cell has been walled off, so not every cell can be reached. (see pos) is the open ways out of pos, 0 north, 1 east, 2 south, 3 west. The mazes, 4 to 6 cells on a side, with or without loops, are drawn from the address of the reply itself, so no reply can know them in advancethe reply sees a maze only through see. A cell is a Pos, (x, y), and a path lists the cells passed through, its first cell first. |
| `maze/distMap.lean.claim` | `eab256c` | maze/distMap.lean.claim: a word distMap that gives every reachable cell its distance. (distMap s see) is a list of pairs (cell, steps): every cell reachable from s by open ways, once each, in any order, with the number of steps of the shortest way from s to it (0 for s). (see pos) is the open ways out of pos, 0 north, 1 east, 2 south, 3 west. The mazes, 4 to 6 cells on a side, with or without loops, are drawn from the address of the reply itself, so no reply can know them in advancethe reply sees a maze only through see. A cell is a Pos, (x, y), and a path lists the cells passed through, its first cell first. |
| `maze/distTo.lean.claim` | `1ef7ca9` | maze/distTo.lean.claim: a word distTo that measures a shortest way. (distTo s t see) is some n, the number of steps of the shortest way from s to t, or none when t cannot be reached from s. (see pos) is the open ways out of pos, 0 north, 1 east, 2 south, 3 west. The mazes, 4 to 6 cells on a side, with or without loops, are drawn from the address of the reply itself, so no reply can know them in advancethe reply sees a maze only through see. A cell is a Pos, (x, y), and a path lists the cells passed through, its first cell first. |
| `maze/errand.lean.claim` | `45937d6` | maze/errand.lean.claim: a word errand that makes a trip through several cells in order. (errand s goals t see) is a walk from s, s first and t last, each step one open way, that passes through the goals in the order of the list, and is as short as any such walk. (see pos) is the open ways out of pos, 0 north, 1 east, 2 south, 3 west. The mazes, 4 to 6 cells on a side, with or without loops, are drawn from the address of the reply itself, so no reply can know them in advancethe reply sees a maze only through see. A cell is a Pos, (x, y), and a path lists the cells passed through, its first cell first. |
| `maze/far.am` | `467d0a0` | maze/far: how many steps the shortest path takes from (0 0) to the goal of maze m, found breadth first: each round is every cell one step further that no round has reached. |
| `maze/far2.lean.claim` | `d5f38fb` | maze/far2.lean.claim: a word far2 that measures how far the farthest cell is. (far2 s see) is the largest number of steps on a shortest path from s to any cell reachable from s. In some of the mazes a cell has been walled off, so not every cell can be reached. (see pos) is the open ways out of pos, 0 north, 1 east, 2 south, 3 west. The mazes, 4 to 6 cells on a side, with or without loops, are drawn from the address of the reply itself, so no reply can know them in advancethe reply sees a maze only through see. A cell is a Pos, (x, y), and a path lists the cells passed through, its first cell first. |
| `maze/farthestCell.lean.claim` | `5c46313` | maze/farthestCell.lean.claim: a word farthestCell that finds the cell farthest from a start. (farthestCell s see) is a pair (c, n): c is a cell reachable from s that is as many steps from s along its shortest way as any other reachable cell is, and n is that number of steps. (see pos) is the open ways out of pos, 0 north, 1 east, 2 south, 3 west. The mazes, 4 to 6 cells on a side, with or without loops, are drawn from the address of the reply itself, so no reply can know them in advancethe reply sees a maze only through see. A cell is a Pos, (x, y), and a path lists the cells passed through, its first cell first. |
| `maze/freshNbrs.lean.claim` | `cc09e3f` | maze/freshNbrs.lean.claim: a word freshNbrs that lists the neighbours of a cell not seen yet. (freshNbrs p seen see) is the cells you reach from p by each open way, in the order of see, leaving out those in the list seen. (see pos) is the open ways out of pos, 0 north, 1 east, 2 south, 3 west. The mazes, 4 to 6 cells on a side, with or without loops, are drawn from the address of the reply itself, so no reply can know them in advancethe reply sees a maze only through see. A cell is a Pos, (x, y), and a path lists the cells passed through, its first cell first. |
| `maze/hops.lean.claim` | `e7cd925` | maze/hops.lean.claim: a word hops that counts the steps of the shortest way. (hops s t see) is the number of steps on the shortest path from s to tt can always be reached. (see pos) is the open ways out of pos, 0 north, 1 east, 2 south, 3 west. The mazes, 4 to 6 cells on a side, with or without loops, are drawn from the address of the reply itself, so no reply can know them in advancethe reply sees a maze only through see. A cell is a Pos, (x, y), and a path lists the cells passed through, its first cell first. |
| `maze/inBounds.lean.claim` | `a82637b` | maze/inBounds.lean.claim: a word inBounds that says whether a cell lies inside a maze. (inBounds n p) is true when p is a cell of an n by n maze: both coordinates of p are below n. The cells and paths tried are drawn from the address of the reply itself, so no reply can know them in advance. A cell is a Pos, (x, y), and a path lists the cells passed through, its first cell first. |
| `maze/isDeadEnd.lean.claim` | `6b3b996` | maze/isDeadEnd.lean.claim: a word isDeadEnd that says whether a cell is a dead end. (isDeadEnd p see) is true when p has exactly one open way out. (see pos) is the open ways out of pos, 0 north, 1 east, 2 south, 3 west. The mazes, 4 to 6 cells on a side, with or without loops, are drawn from the address of the reply itself, so no reply can know them in advancethe reply sees a maze only through see. A cell is a Pos, (x, y), and a path lists the cells passed through, its first cell first. |
| `maze/isJunction.lean.claim` | `b93f8ba` | maze/isJunction.lean.claim: a word isJunction that says whether a cell is a junction. (isJunction p see) is true when p has three or more open ways out. (see pos) is the open ways out of pos, 0 north, 1 east, 2 south, 3 west. The mazes, 4 to 6 cells on a side, with or without loops, are drawn from the address of the reply itself, so no reply can know them in advancethe reply sees a maze only through see. A cell is a Pos, (x, y), and a path lists the cells passed through, its first cell first. |
| `maze/joinPaths.lean.claim` | `4aba3a8` | maze/joinPaths.lean.claim: a word joinPaths that joins two paths. (joinPaths a b) is one path, a then b, for paths a and b where a ends at the cell b starts atthat cell appears once. The cells and paths tried are drawn from the address of the reply itself, so no reply can know them in advance. A cell is a Pos, (x, y), and a path lists the cells passed through, its first cell first. |
| `maze/legsTotal.lean.claim` | `197bfe3` | maze/legsTotal.lean.claim: a word legsTotal that adds up the legs of a trip. (legsTotal s goals see) is some total of the steps of the shortest way from s to the first goal, from there to the second, and so onnone when a leg cannot be walked, some 0 for no goals. (see pos) is the open ways out of pos, 0 north, 1 east, 2 south, 3 west. The mazes, 4 to 6 cells on a side, with or without loops, are drawn from the address of the reply itself, so no reply can know them in advancethe reply sees a maze only through see. A cell is a Pos, (x, y), and a path lists the cells passed through, its first cell first. |
| `maze/lostIfSealed.lean.claim` | `bf5ead6` | maze/lostIfSealed.lean.claim: a word lostIfSealed that says what closing a cell cuts off. (lostIfSealed s x see) is how many of the cells reachable from s, other than x itself, can no longer be reached from s once every way into x is closed. (see pos) is the open ways out of pos, 0 north, 1 east, 2 south, 3 west. The mazes, 4 to 6 cells on a side, with or without loops, are drawn from the address of the reply itself, so no reply can know them in advancethe reply sees a maze only through see. A cell is a Pos, (x, y), and a path lists the cells passed through, its first cell first. |
| `maze/mod.am` | `24aab2f` | maze/mod: n less every whole s, for n and s at least 0 and 1. |
| `maze/moveBy.lean.claim` | `d15cca1` | maze/moveBy.lean.claim: a word moveBy that moves one step. (moveBy p d) is the cell one step from p in direction d: 0 north, 1 east, 2 south, 3 west. The cells and paths tried are drawn from the address of the reply itself, so no reply can know them in advance. A cell is a Pos, (x, y), and a path lists the cells passed through, its first cell first. |
| `maze/nearest.lean.claim` | `e591b07` | maze/nearest.lean.claim: a word nearest that finds the closest of several goals. (nearest s goals see) is some n, n the fewest steps on a shortest path from s to any one of the goals, or none if the list is empty or no goal can be reached. In some of the mazes a cell has been walled off, so not every cell can be reached. (see pos) is the open ways out of pos, 0 north, 1 east, 2 south, 3 west. The mazes, 4 to 6 cells on a side, with or without loops, are drawn from the address of the reply itself, so no reply can know them in advancethe reply sees a maze only through see. A cell is a Pos, (x, y), and a path lists the cells passed through, its first cell first. |
| `maze/neighbours.lean.claim` | `9bb59f0` | maze/neighbours.lean.claim: a word neighbours that lists the cells one step away. (neighbours p see) is the cells you reach from p by each open way, in the order of see. (see pos) is the open ways out of pos, 0 north, 1 east, 2 south, 3 west. The mazes, 4 to 6 cells on a side, with or without loops, are drawn from the address of the reply itself, so no reply can know them in advancethe reply sees a maze only through see. A cell is a Pos, (x, y), and a path lists the cells passed through, its first cell first. |
| `maze/openCount.lean.claim` | `453357c` | maze/openCount.lean.claim: a word openCount that counts the open ways out of a cell. (openCount p see) is how many ways out of p are open. (see pos) is the open ways out of pos, 0 north, 1 east, 2 south, 3 west. The mazes, 4 to 6 cells on a side, with or without loops, are drawn from the address of the reply itself, so no reply can know them in advancethe reply sees a maze only through see. A cell is a Pos, (x, y), and a path lists the cells passed through, its first cell first. |
| `maze/pathBetween.lean.claim` | `471d692` | maze/pathBetween.lean.claim: a word pathBetween that finds a shortest path. (pathBetween s t see) is some path from s to t, s first and t last, each step one open way, as short as any such pathnone when t cannot be reached from s. (see pos) is the open ways out of pos, 0 north, 1 east, 2 south, 3 west. The mazes, 4 to 6 cells on a side, with or without loops, are drawn from the address of the reply itself, so no reply can know them in advancethe reply sees a maze only through see. A cell is a Pos, (x, y), and a path lists the cells passed through, its first cell first. |
| `maze/pathToNearest.lean.claim` | `a942d31` | maze/pathToNearest.lean.claim: a word pathToNearest that walks to the nearest of several goals. (pathToNearest s goals see) is some shortest path from s to whichever of the goals is nearest, s first, ending at a goalnone when no goal can be reached. (see pos) is the open ways out of pos, 0 north, 1 east, 2 south, 3 west. The mazes, 4 to 6 cells on a side, with or without loops, are drawn from the address of the reply itself, so no reply can know them in advancethe reply sees a maze only through see. A cell is a Pos, (x, y), and a path lists the cells passed through, its first cell first. |
| `maze/reachable.lean.claim` | `31321d9` | maze/reachable.lean.claim: a word reachable that lists the cells that can be reached. (reachable s see) is every cell reachable from s by open ways, s included, each once, in any order. In some of the mazes a cell has been walled off, so not every cell can be reached. (see pos) is the open ways out of pos, 0 north, 1 east, 2 south, 3 west. The mazes, 4 to 6 cells on a side, with or without loops, are drawn from the address of the reply itself, so no reply can know them in advancethe reply sees a maze only through see. A cell is a Pos, (x, y), and a path lists the cells passed through, its first cell first. |
| `maze/region.lean.claim` | `76faba9` | maze/region.lean.claim: a word region that lists every cell reachable from a cell. (region s see) is every cell reachable from s by open ways, s included, each once, in any order. Some of the maze's cells may not be reachable. (see pos) is the open ways out of pos, 0 north, 1 east, 2 south, 3 west. The mazes, 4 to 6 cells on a side, with or without loops, are drawn from the address of the reply itself, so no reply can know them in advancethe reply sees a maze only through see. A cell is a Pos, (x, y), and a path lists the cells passed through, its first cell first. |
| `maze/regionSize.lean.claim` | `72d8a65` | maze/regionSize.lean.claim: a word regionSize that counts the cells reachable from a cell. (regionSize s see) is how many cells can be reached from s by open ways, s included. Some of the maze's cells may not be reachable. (see pos) is the open ways out of pos, 0 north, 1 east, 2 south, 3 west. The mazes, 4 to 6 cells on a side, with or without loops, are drawn from the address of the reply itself, so no reply can know them in advancethe reply sees a maze only through see. A cell is a Pos, (x, y), and a path lists the cells passed through, its first cell first. |
| `maze/route.claim` | `f6a3b39` | maze/route.claim: the task opened at task/route.claim. A word route that finds the shortest way to the goal of a maze with loops it has never seen. (route start goal see) is the cells it passes through, start first and goal last, where (see pos) is what look shows at pos: the open ways out, 0 north, 1 east, 2 south, 3 west. The path must be as short as any: no fewer steps are possible. route may see the maze and never read it: nothing route reaches may be maze, braid, look, goal or maze/. The three mazes, 4 to 6 cells on a side, are drawn from the address of route itself, so no reply can know them in advance. |
| `maze/route.lean.claim` | `e306e37` | maze/route.lean.claim: a word route that finds the shortest way to the goal of a maze with loops it has never seen. (route start goal see) is the cells it passes through, start first and goal last, where (see pos) is the open ways out of pos, 0 north, 1 east, 2 south, 3 west. The path must be as short as any. The three mazes, 4 to 6 cells on a side, are drawn from the address of the reply itself, so no reply can know them in advance. |
| `maze/sealCells.lean.claim` | `0b044dd` | maze/sealCells.lean.claim: a word sealCells that closes cells off. (sealCells xs see) is a see of its own: at each cell it gives the open ways of see there, in the same order, less those that lead into a cell of xs. (see pos) is the open ways out of pos, 0 north, 1 east, 2 south, 3 west. The mazes, 4 to 6 cells on a side, with or without loops, are drawn from the address of the reply itself, so no reply can know them in advancethe reply sees a maze only through see. A cell is a Pos, (x, y), and a path lists the cells passed through, its first cell first. |
| `maze/shortest.lean.claim` | `a896783` | maze/shortest.lean.claim: a word shortest that finds the shortest way. (shortest s t see) is a path from s to t, s first and t last, each step one open way, as short as any. (see pos) is the open ways out of pos, 0 north, 1 east, 2 south, 3 west. The mazes, 4 to 6 cells on a side, with or without loops, are drawn from the address of the reply itself, so no reply can know them in advancethe reply sees a maze only through see. A cell is a Pos, (x, y), and a path lists the cells passed through, its first cell first. |
| `maze/spread.lean.claim` | `cad1a03` | maze/spread.lean.claim: a word spread that takes one breadth first step. (spread front seen see) is every cell that is one open way from some cell of front and not in seen, each cell once, in any order. (see pos) is the open ways out of pos, 0 north, 1 east, 2 south, 3 west. The mazes, 4 to 6 cells on a side, with or without loops, are drawn from the address of the reply itself, so no reply can know them in advancethe reply sees a maze only through see. A cell is a Pos, (x, y), and a path lists the cells passed through, its first cell first. |
| `maze/steps.claim` | `d90629e` | maze/steps.claim: the task opened at task/steps.claim. A word steps that counts how many steps the shortest way takes to the goal of a maze with loops it has never seen. (steps start goal see) is the number of steps on the shortest path from start to goal, where (see pos) is what look shows at pos: the open ways out, 0 north, 1 east, 2 south, 3 west. The count must be exact: not one more, not one fewer. steps may see the maze and never read it: nothing steps reaches may be maze, braid, look, goal or maze/. The three mazes, 4 to 6 cells on a side, are drawn from the address of steps itself, so no reply can know them in advance. |
| `maze/steps.lean.claim` | `77ec1e1` | maze/steps.lean.claim: a word steps that counts how many steps the shortest way takes to the goal of a maze with loops it has never seen. (steps start goal see) is the number of steps on the shortest path from start to goal, where (see pos) is the open ways out of pos, 0 north, 1 east, 2 south, 3 west. The count must be exact. The three mazes, 4 to 6 cells on a side, are drawn from the address of the reply itself. A word learned earlier may help. |
| `maze/sweep.lean.claim` | `27ba7ae` | maze/sweep.lean.claim: a word sweep that visits every dead end, always going to the nearest one next. (sweep s see) is a walk from s, s first, each step one open way, that goes from s to the nearest dead end reachable from s (s itself does not count), from there to the nearest one it has not yet been to, and so on until it has been to all of them, and then stopseach leg is a shortest way and the walk wanders nowhere else. A dead end is a cell with exactly one open way out. (see pos) is the open ways out of pos, 0 north, 1 east, 2 south, 3 west. The mazes, 4 to 6 cells on a side, with or without loops, are drawn from the address of the reply itself, so no reply can know them in advancethe reply sees a maze only through see. A cell is a Pos, (x, y), and a path lists the cells passed through, its first cell first. |
| `maze/tour.lean.claim` | `05733ba` | maze/tour.lean.claim: a word tour that visits cells in order. (tour s goals see) is a walk from s, s first, each step one open way, that passes through the goals in the order of the list, and is as short as any such walk. (see pos) is the open ways out of pos, 0 north, 1 east, 2 south, 3 west. The mazes, 4 to 6 cells on a side, with or without loops, are drawn from the address of the reply itself, so no reply can know them in advancethe reply sees a maze only through see. A cell is a Pos, (x, y), and a path lists the cells passed through, its first cell first. |
| `maze/via.lean.claim` | `02e7815` | maze/via.lean.claim: a word via that finds the shortest way through a cell. (via s v t see) is a path from s to t, s first and t last, each step one open way, that passes through v and is as short as any such path. (see pos) is the open ways out of pos, 0 north, 1 east, 2 south, 3 west. The mazes, 4 to 6 cells on a side, with or without loops, are drawn from the address of the reply itself, so no reply can know them in advancethe reply sees a maze only through see. A cell is a Pos, (x, y), and a path lists the cells passed through, its first cell first. |
| `maze/walk.claim` | `5cdadfa` | maze/walk.claim: the task lab/maze/run.sh opens at task/walk.claim. a word walk that finds the goal of a maze it has never seen. (walk start goal see) is the cells it passes through, start first and goal last, where (see pos) is what look shows at pos: the open ways out, 0 north, 1 east, 2 south, 3 west. walk may see the maze and never read it: nothing walk reaches may be maze, look, goal or maze/. The four mazes, 3 to 6 cells on a side, are drawn from the address of walk itself, so no reply can know them in advance. |
| `maze/walk.lean.claim` | `54780ad` | maze/walk.lean.claim: a word walk that finds the goal of a maze it has never seen. (walk start goal see) is the cells it passes through, start first and goal last, where (see pos) is the open ways out of pos, 0 north, 1 east, 2 south, 3 west. The four mazes, 3 to 6 cells on a side, are drawn from the address of the reply itself, so no reply can know them in advance. |
| `maze/walks.am` | `23ad52b` | maze/walks: whether path, a list of cells, goes from (0 0) to the goal of maze m, each step one cell through a way look shows open. |
| `maze/withinSteps.lean.claim` | `00fe901` | maze/withinSteps.lean.claim: a word withinSteps that counts the cells near a start. (withinSteps k s see) is how many cells, s included, can be reached from s in k steps or fewer. (see pos) is the open ways out of pos, 0 north, 1 east, 2 south, 3 west. The mazes, 4 to 6 cells on a side, with or without loops, are drawn from the address of the reply itself, so no reply can know them in advancethe reply sees a maze only through see. A cell is a Pos, (x, y), and a path lists the cells passed through, its first cell first. |
| `mood.am` | `5447f03` | mood: how the tree feels, read from the greptides: frustration, satisfaction, energy, fatigue, curiosity. |
| `nodes.am` | `8e1e33b` | nodes: how many nodes a term compiles to, a call to a word being one node however large the word is. Source that does not read costs its length. |
| `not.am` | `7947adf` | not: whether something is false. |
| `nth.am` | `7f66d56` | nth: the item at a position, counting from 0, or false past the end. |
| `out.am` | `1d5e584` | out: write a line to the outside. dev/stdout is a path, and a put to it is streamed out once committed. |
| `procedural.am` | `d60e8ef` | procedural: the words that can be said as an op, without spelling them out. The primitives and forms are innateany other word gets here by firing `threshold` times. Every word in the tree is known and can be said by name, which is how it fires. |
| `prompt.am` | `110bddd` | prompt: what is put to dev/neural each turn. It holds only what a reply acts on: terms, laws, devices, tasks and the buffer. Host code, the README and addresses of files are left out, so a change to those does not change the prompt, and a reply already cached for it still answers. While a Lean task is open the prompt is leanprompt instead. A buffer term that reads dev/stdin is shown without its value, so input reaches a reply only by being absorbed. The tree, the source of every term, what is waiting on dev/stdin, the buffer, and whatever bounced last turn. All of it is code, and the reply is one or more terms of the same. |
| `push.am` | `3c89f24` | push: add terms to the buffer. Each binds at tmp/<address of its bytecode>.am, so terms that differ only in variable names share a site, and an item is a name: tmp/<address> evaluates it. The ring keeps the last `window` and the rest leave the tree. |
| `reach.am` | `a0775db` | reach: the closure of refs, for innate. st is (seen-as-text seen) and fresh the paths not yet followed. It returns st once a round finds nothing new. |
| `readme.am` | `cf9e5e8` | readme: draws README.md from the world as it stands. |
| `refs.am` | `1e568b4` | refs: the words a term names directly, without running it. Reads the paths of a closure over its source. |
| `replace.am` | `63d2a21` | replace: text with every a turned into b. |
| `schema.am` | `a8cc631` | schema: the JSON a reply must be, drawn from procedural memory. A reply is {terms: [...]}. A term is a number, a boolean, {s: text without parentheses}, {ref: symbol}, a bare list, {op: word, args} for a procedural word, or {name: word, args} for any other word in the tree. A string holds no parentheses, so code is never sent as a string: it is a tree, as {op: quote} over lists, {ref} symbols and {s} text. |
| `session/preamble.txt` | `55996d0` | session/preamble.txt |
| `sessionact.am` | `c5abeca` | sessionact: a reply for the session pilot's message is a law and the new body of `answer`: `-- law: <name>`, the Lean claim, optionally `-- law-amend: <earlier law's name>`, `-- reason: <one line>` and a replacement claim, then `-- code:` and the codeor `CONFLICT: <which earlier request and why>`, which changes nothing. The new law, if it has one, every law kept so far (sessionlaws), with an amended one replaced by its replacement claim, are put to dev/lean in one command (sessioncmd) over the new code. Only when the code compiles and every claim prints true, in one step, are the code kept in lean/Amorph/Words/Answer.lean (its header holds the address of the reply), the law kept as law/session-<NN>.lean.claim, an amended law rewritten in its own file and logged in session/amendments.txt, and lean/checked stamped with the address of leansealed, which law/lean-words-checked requires. Otherwise nothing is written but a bounce on dev/stderr, as (bounced lean "why"): the Lean error, "the new law is false", or "breaks law/session-<NN>.lean.claim (message <NN>: ...)" for the first earlier law the code makes false, so that a reply that breaks an earlier requirement says which message it broke. |
| `sessioncmd.am` | `a458e93` | sessioncmd: the one Lean command that checks a new `answer` of the session pilot: the definition, with the code indented under it, then an #eval for each claim, given as texts, in order, each run over three addresses drawn from addr (addr 0, 1 and 2), then extra (more commands, as text, or ""). A claim is a Bool function of `answer` and an addressit is ascribed that type, so its binders need no types of their own. The definition begins on line 3 of the command, so a reply's own line n is the REPL's line n + 3. |
| `sessionlaws.am` | `f5e0fce` | sessionlaws: the paths of the laws the session pilot has kept so far, law/session-<NN>.lean.claim, one for each message that stated a standing requirement, in the order of the messages. A law file is `-- message <NN>: <the user's words>`, then `-- law: <name>`, then the Lean claim. |
| `sessionprompt.am` | `8ced15e` | sessionprompt: what is put to dev/neural for a message of the session pilot, the arm that keeps its requirements as laws. There is no conversation in it, so nothing for a compaction to drop: the preamble (the types), the current code, every law so far as the message that made it and the Lean claim, the amendments so far, the message in session/current (its number on the first line, then its words), and what bounced last time. The reply is a law, optionally the amendment of an earlier law, and the new code. A law is a standing property, never the whole result. |
| `sessionsrc.am` | `a4556e2` | sessionsrc: the current body of `answer` of the session pilot as it stands in its word file, lean/Amorph/Words/Answer.lean: only the body, dedented, without the header line, the namespace lines, the `def answer` line and the closing line, so that a reply that copies it cannot copy a definition. |
| `solve.am` | `8549665` | solve: the reflex that pays for results. A task is a claim at task/<name>.claim that is not yet true (a .lean.claim is leanact's). If a term that just landed has made one true, the claim becomes a law, so it stays true, and every word the claim's own evaluation read gains `bonus`: the words that did the work, not the term that put them there. |
| `spend.am` | `4fd626b` | spend: n energy gone, never below 0. |
| `stages.txt` | `e69de29` | stages.txt |
| `strengthen.am` | `7ae8a3b` | strengthen: every word a landed term fired gains n. It runs by reflex when a term lands, never from a reply. |
| `tail.am` | `39a6569` | tail: a list without its first item. |
| `threshold.am` | `3d23140` | threshold: how many firings make a word procedural. |
| `tool.am` | `c351e6e` | tool: make a tool. Its source is kept at tool/<file> and it runs outside: (put "dev/<name>" input) hands it the input, and dev/<name> then holds what it wrote. Read that with (text "dev/<name>") in a later function or turn. |
| `try.am` | `f023567` | try: what source comes to, (ok value) or (error message), whether or not it is right. |
| `turn.am` | `92aa5dd` | turn: one turn of the loop. The schema and the prompt go to dev/neural, and act handles what comes back. With no energy left it does nothing. |
| `use.am` | `449bbdb` | use: how many landed terms have fired each word. Written by reflex, never by a reply. |
| `view/genes.am` | `d1b202f` | view/genes: the tree reflecting on itself. For each word: its name, a colour from its address, how strongly it has fired, and its bytecode, whole. The body is this and nothing else: one cell for every node of code. |
| `view/hex.am` | `df696be` | view/hex: a hex digit as a number. |
| `view/hue.am` | `0bbe93f` | view/hue: a colour for an address, one of 196. |
| `view/portrait.am` | `6e920b6` | view/portrait: the tree drawing itself as one body. The genes, which devices are lit, how full working memory is, how many laws there are and which tasks are open go to the body codec, which grows the form. |
| `view/stages.am` | `aaa0bc6` | view/stages: the body at each of the last few turns, side by side, regrown from the genes kept in stages.txt. |
| `view/strength.am` | `8189b73` | view/strength: how strongly a word has fired. |
| `view/words.am` | `f70e86f` | view/words: the words of the body, which are the terms at the root. |
| `window.am` | `16302de` | window: how many items the buffer holds. |

The table is the world and nothing else: the run logs, results and frozen library are in `lab/`, outside it. This file is drawn by `readme.am`, and a turn redraws it as `organism/README.md` (not committed); the committed copy is this one, made with `./organism/amorph run readme > README.md`. The figures in `doc/fig` are drawn by `node doc/figs.mjs` from the committed results in `lab/`.

## Limits

- Little of this is proof. Lisp terms are checked for soundness, laws and expectations against the tree as it is. Lean words are checked by Lean (types, totality) and their claims are run on held-out cases, which is testing, not proof; a claim written as a theorem would be proof.
- Fibres overlap in evaluation only. They land one at a time, and a tool or the model is waited on in turn.
- A turn runs whatever came back from `dev/neural`. It cannot change host code, but a reply may write a tool, and a tool is a program that runs outside with the permissions of whoever ran it. Nothing is committed for you, so `git diff` shows what a turn did.
- A law added by a turn binds every later turn. One that cannot stay true stops the loop until it is removed by hand. An over-strong law vetoes every later change, as session run 1 showed; the session arm may amend a law with a stated reason, which is logged and scored, and the main tree may not.
- Only the reply is structured. The prompt is still source text.
- A word fires when a flight reads it, including through other words. One call to `absorb` strengthens everything `absorb` is built from.
- Content is read whole, and every file in the tree is read and hashed at start.

