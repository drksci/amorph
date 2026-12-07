# Lab journal

One entry per step, newest last, never rewritten: a later entry corrects an earlier one. Each entry gives the question, the hypothesis (or where it is pre-registered), what was done, what was observed, what it means, and what comes next. Numbers come from committed files named in the entry; "stand-in" means no model was called.

Earlier results, for context (see README): laws held constraints across two compactions (session run 2, H1 supported, H2 not); a grown word library cut cost on related tasks about 3x but did not help on held-out tasks a cold model can already write (study runs 1 and 2).

---

## 2026-12-06 · E1 · Can the tree grow as an organism whose output binds back into it?

**Question.** Can amorph grow from simple to complex with its own output re-entering as substrate, the way a gene product regulates its own gene, with no fitness function bolted on, and at low cost?

**Method.** Design only. Fable read the kernel and harnesses and wrote `doc/organism.md`.

**Observation.** The loop is already closed (a landed reply is source; the next prompt is drawn from the source). What is missing is a reason to bind: in the study, Haiku rewrote its own search when free to write 1,000 characters.

**Conclusion (design).** One constraint and one freedom:
- a reply cap (400 characters), so a hard word fits only by calling landed words;
- a reply may be an unasked, claimless helper `def`, removed if no claim-holding word reaches it within two passes.

All 26 study tasks are open at once. Selection is only what already exists: Lean, the laws, the cap, being called. Biology kept as mechanism: type as binding site, stored word = acting word. Rejected as decoration: folding, greptides as metabolism, populations and crossover.

**Hypotheses (pre-registered in `organism.sh` header).**
- H1: the bound arm lands more tasks than the unbound control at equal calls per task.
- H2: every word landed after pass 1 calls an earlier one; some call chain reaches depth 3.
- H3: an unasked helper becomes a real stepping stone. *Expected not supported.*

**Next.** Build it.

---

## 2026-12-06 · E2 · Build and stand-in dry run

**Question.** Does the machinery do what the design says, without changing anything that existed?

**Method.** Sonnet built it (commit da9921c): `organism.sh`; cap and claimless words in `leanact.am`; two prompt lines in `leanprompt.am`; descriptions in `leansigs.am`; 8 new golden checks. All new behaviour is gated on `dev/cap`.

**Observation.**
- golden.sh: 114 ok, 0 FAIL (106 before). Lean section skipped: no toolchain in the container.
- Prompts without `dev/cap` are byte-identical to before over all 26 tasks, library on and off.
- Dry run with a stand-in model and a fake Lean REPL: bound 24 of 26, unbound 23; the one extra is `distTo`, which needed the unasked helper `nbrs`. A never-called helper was removed after two passes; `nbrs` was kept. 62 stand-in calls.

**Conclusion.** The mechanism works as specified on stand-ins. Nothing is known yet about Haiku. Deviations from the design: the cap counts characters, not bytes; removal follows calls transitively.

**Next.** Real Lean, then the real run.

---

## 2026-12-06 · E3 · Housekeeping: separate the organism from the lab

**Question.** The kernel loads every non-dotted file in its directory as the world (`kernel.ts:75`), so harnesses, past results, README and figures are part of the organism, change its fingerprint, and are copied into every arm. Does separating them change any experiment?

**Hypothesis.** No: the tree moves down one level with relative paths unchanged, so every prompt, and so every cached reply's address, stays the same.

**Method.** Move to `organism/` (the tree), `lab/<experiment>/` (harness, inputs, runs), `tests/`, `doc/`. Lean 4.36.0 installed in the container.

**Done when.** golden ok count unchanged and 0 FAIL; prompts byte-identical; figures redraw byte-identical; root holds only README, .gitignore and the four folders.

**Observation.** Commit 1676977.
- golden: 114 ok, 0 FAIL before and after without Lean; with Lean 4.36 in the container, 178 ok, 0 FAIL (the Lean section, 64 checks, runs here for the first time).
- Prompts: 82 (41 claims, library on and off) byte-identical between the old tree and `organism/`.
- The world shrank from 434 files to 166, exactly the old world minus what moved out.
- Figures redraw byte-identical.
- Two things stayed in the world because the tree reads them: `session/preamble.txt` (read by `sessionprompt.am`), and README.md, which `act.am` redraws from `readme.am` each turn; the root README is now that render, committed.

**Conclusion.** Hypothesis held: the lab is out of the organism and nothing it measured changed.

---

## 2026-12-06 · E4 · Organism run 1 (real calls)

**Question.** E1's H1 to H3, on a real model.

**Method.** `ORGANISM_GO=1 sh lab/organism/run.sh`, cap 400 characters, at most 60 bound and 40 unbound calls. The model is Haiku 5.5 (`claude-haiku-5-5`) through the Messages API (`lab/neural-api.mjs`). Earlier runs used Haiku through the Claude CLI, so model and wiring both differ from them; within this run both arms share them.

**Observation.** `lab/organism/runs/1/result.txt`. 93 real calls.
- Bound: 26 of 26 in 53 calls over 5 passes; landings per pass 14, 18, 20, 25, 26. Each pass's words opened the next.
- Unbound: 14 landed of the 21 tasks it reached before its 40-call cap. On the same 21 tasks: bound 21, unbound 14.
- Every word landed after pass 1 calls earlier words; call depth reaches 4 (components, distMap, sweep).
- The six held-out study tasks, written in 1,000+ characters in study run 1, all landed under 400 characters over grown words.
- No unasked (claimless) word was ever proposed.

**Conclusion.** H1 and H2 supported, H3 not (as registered). Under a cap the tree grows a reusable hierarchy, four levels deep, and reaches tasks the unbound arm does not. But the cap is hand-set, so this shows it *can* grow such a hierarchy under pressure, not that it would without one. The unasked-word channel was never used, so the binding came only from words tasks asked for.

**Next.** Replace the cap with metabolism and let the machinery evolve too (`doc/life.md`).

---

## 2026-12-06 · E5 · Which of the tree's own memory and drives do the Lean-era experiments use?

**Question.** The tree already holds working memory, strength, forgetting and drives as files it writes and reads with the same terms (everything is code). Do the experiments since the move to Lean use them?

**Method.** Read the source; written up in `doc/concepts.md`. Checked by hand: `act.am` line 3 hands every reply to `leanact` while a Lean task is open, and `leanact.am` names none of feel, push, strengthen, forget or attend.

**Observation.** maze, study and organism go through `turn` → `act` → `leanact`; session skips `turn` entirely. On that path the buffer and window, strength (`use.am`), the procedural gate, `feel` (decay), `attend` and `mood`, the Lisp `forget`, `expect` and `solve`'s bonus never run. `leanact` still writes frustration, satisfaction and energy; only energy has any effect (it is the loop clock). The organism run's removal of claimless words is a shell function in the harness, not the tree's `forget`.

**Conclusion.** The mechanisms the user expects an organism to have exist as code but have been dormant since the Lean turn. The organism design reimplemented forgetting outside the tree instead of using it. That is a design fault to correct, not a finding about the mechanisms: they have never been ablated or used on Lean tasks.

**Next.** After run 1: route Lean landings through the tree's own reflexes (push into the buffer, strengthen the words a landed body calls, let `forget` remove claimless words by strength, let `attend` set how many signatures the prompt shows), so pruning and attention are the tree's, not the harness's. Then ablate them.

---

## 2026-12-06 · E6 · Frontier: tasks and harness built, no real call made

**Question.** Does a small model with its own grown library close the gap to a large model on tasks past what the study's six held-out tasks asked?

**Hypothesis.** Pre-registered in the header of `lab/frontier/run.sh`: H1 the gap exists (cold Opus solves at least 2 more of 8 than cold Haiku, else the study is void), H2 the grown arm beats cold Haiku by 2, H3 grown is within 1 of Opus at under a fifth of its cost, H4 (reported) grown replies are shorter where they call grown words.

**Method.** Eight new Lean claims (`lean/Amorph/Frontier.lean`, `maze/<name>.lean.claim`): keyDoors, tourAny, countShortest, breakWalls, cutCells, patrol, farthestPair, nested. Each claim computes its truth by a search over a state space or a relaxation to a fixed point; each has two references (`FrontierRef.lean`), from scratch and over the study's grow words, and wrong answers it must reject (`sh lab/frontier/lengths.sh` for the sizes). Harness `lab/frontier/run.sh`, three arms, at most 48 real calls. `lab/lib.sh` gained two opt-in variables, MAZE_CACHE (a reply cache per model, so Haiku and Opus do not read each other's replies) and MAZE_USAGE (the token counts the kernel otherwise drops); `lab/neural-api.mjs` gained AMORPH_MAX_TOKENS (default unchanged) and prints the stop reason.

**Observation.** golden: 183 ok, 0 FAIL, with Lean. Every claim accepts both references and rejects its wrong answers (checked also on five other addresses). A stand-in run of the harness finishes and calls no model.

**Next.** `FRONTIER_GO=1 sh lab/frontier/run.sh <scratch dir>` with the key available to the wiring.

---

## 2026-12-06 · E7 · Frontier run 1: does a grown library close the gap between Haiku and Opus?

**Hypothesis.** Pre-registered in `lab/frontier/run.sh`: H1 there is a gap (cold Opus ≥ cold Haiku + 2), else void; H2 grown Haiku ≥ cold Haiku + 2; H3 grown within 1 of Opus at under a fifth of the cost.

**Method.** 8 hard maze tasks (E6), three arms, at most 2 calls each, each task in a fresh copy. Grown uses run 1's 26 words. 26 real calls.

**Observation.** `lab/frontier/runs/1/`. Cold Haiku 7 of 8, cold Opus 8 of 8, grown 8 of 8. Grown called a grown word in 2 replies. Cost: grown $0.028, cold Haiku $0.018, Opus $0.35.

**Conclusion.** Void: Haiku 5.5 writes these tasks in one reply, so there is no gap to close. Third time the same lesson (study runs 1 and 2, now this): a library is used only when the task does not fit in one reply. Writing harder single tasks is a losing race against the model. The leverage has to come from what one reply cannot do at all: long-running, stateful, open-ended work, which is the colony.

**Next.** Build the colony (`doc/life.md`).

---

## 2026-12-06 · E8 · Colony: body and harness built, no real call made

**Question.** Can `doc/life.md` be built as written: one struct, one rule, one loop, one cost, with the model as a device of the body?

**Hypothesis.** Pre-registered in the header of `lab/life/run.sh`: H1 the pilot gate (within 10 calls the grown arm lands a reply and eats a food unit), H2 grown eats more than frozen from the same endowment, H3 grown's energy per food falls over the run, H4 a swap of view or of a sense slot by grown lands and stays (expected not supported).

**Method.** A new world `body/` beside `organism/`, whose kernel is untouched so earlier runs still replay. `body/kernel.ts` is the organism's kernel plus 236 lines (19 removed), each change marked `body:`: units `(u name contract impl)`, `swap` as compare-and-swap on a literal address, rule 2 (a reply lands iff every standing contract verifies: the units', the food's, and `env/laws.am`'s), `was/` for amendments, Lean contracts through the existing REPL in `organism/lean`, the devices `think`, `verify`, `food`, `energy`, `price`, `clock`, `touched`, the vtable primitive `at`, a ledger outside the world mirrored at `env/ledger.am`, the `live` loop with an arrival log for exact replay, and no `put`, no host code, no `tool/`. Senses, a workspace of thoughts, kinds of thought, refs and callers were designed as seed in turn. At the user's direction the seed was then cut back to primitives, so that whether the body grows them is what the run measures. The seed is `turn` and `view`. `view` shows the kernel's raw record of the last reply (`back/main`: what was said, landed or bounced and why, what it evaluated to, its effect, the paths in flight), then whatever slots under `sense/` dispatch to (none), then a hole. One law in `env/laws.am` keeps the record in view. Food: the 49 maze claims, each a type and two cases computed from the references (`lab/life/food.sh`), visible only through `(food)`. `lab/neural-api.mjs` sends `AMORPH_SYSTEM_FILE` as the system prompt: 13 device signatures and 5 utterances, the last building a sense as an example. Harness `lab/life/run.sh`: three arms (frozen: the seed under two more laws that pin `view` and keep `sense/` empty), caps ($2, 4 Opus calls, 100 Haiku-equivalent calls an arm), `LIFE_PILOT=1`.

**Observation.** golden: all checks pass with Lean, the prior 183 and the new body checks (counts in the commit message of this entry). A stand-in pilot passes its gate: 10 calls, the grown arm lands two replies that swap units and eats `moveBy`. The mutant report shows `turn`'s contract rejects none of six mutants (it only asks that turn evaluates) and the food's rejects four. A stand-in reply that adds a sense sees it in the next view, and one that asks `(food)` sees the food there. A fresh copy replays a run with two paths in flight, from the arrival log and the kept replies, to the same tree and ledger, with no call.

**Conclusion.** Built as designed, with the deviations listed under "As built" in `doc/life.md`: 41 standard food, not 40; a seed of two units; the kernel grew by 236 lines, not 135; Lean checks unpriced; a frozen arm defined by laws. Nothing is known yet about a real model, and with this little seed the top risk (nothing lands) is larger.

**Next.** The pilot: `LIFE_GO=1 LIFE_PILOT=1 sh lab/life/run.sh <scratch dir>` with the key available to `lab/neural-api.mjs`; then, if the gate passes, the three arms.

---

## 2026-12-06 · E9 · Colony pilot: does a minimal body, told only code, start to feed and change itself?

**Hypothesis.** Pre-registered gate (`lab/life/run.sh`): within 10 calls the grown arm lands a reply with a swap and eats one food unit; if not, env/sys gets more utterances once, still code; if it fails again the grown arm is not run.

**Method.** Seed of two units (turn, view) and one sense, the raw record of the last reply. System prompt: 13 device signatures and 5 code utterances. Haiku 5.5. A first attempt ran without the key and spun (fixed: failed calls now count, three in a row stop the loop); it made no calls.

**Observation.** `lab/life/runs/pilot/`. Under a cent each.
- Pilot 1: all 10 replies were prose ("`(_)` is still undefined here… I can't execute code… paste the rules"). Every one bounced as `unknown name: I`; the bounce was shown, and the model did not adapt.
- Revision (the one allowed): the system file carries three earlier turns, each a state and a code reply (`(food)`, a swap that eats a made-up food, `(list (energy) (names))`), sent as conversation turns. Still no prose anywhere.
- Pilot 2: from call 2 every reply was code and landed: `(names)` seven times, `(energy)` once, a bare `(_)` once. No swap, no `(food)`, nothing eaten.

**Conclusion.** Gate failed twice; as registered, the grown arm is not run. Two findings. First, a model given no prose does not take itself to be the body; shown replies in the language as earlier turns, it speaks only code at once. Second, the seed is amnesic: each turn sees only its last outcome, so the body perceives `(names)`'s answer, says `(names)` again, and cycles. A body with no memory at all cannot begin to grow one: nothing carries an intention from one turn to the next.

**Next.** Decision for the user: (a) give the seed the most primitive memory, the last few raw records instead of one (still no workspace, no kinds, nothing interpreted), and rerun the pilot; or (b) run the pre-registered fallback, the seed with today's words as an unwired library.

---

## 2026-12-06 · E10 · Quick pilots, following the signal (exploratory, after the pre-registered gate failed)

Each a few cents, Sonnet 5.5 unless noted; `lab/life/runs/pilot/3` to `9`. One change at a time.

| pilot | change | what the body did |
|---|---|---|
| 3 | Sonnet, last 5 records, three code turns as examples | engaged with the made-up food in the examples (`twice`): verified, swapped, never asked for real food. The examples leaked a fake world. |
| 4 | one example turn only | `(energy) (food) (names)`, reads env/laws, food, prices; repeats with period 6 against a memory of 5 |
| 5 | 20 records, 20 calls | explored wider (its own back/main, env/sys, turn, view); starved at call 12: each call dearer with a longer memory |
| 6 | energy in each record (felt), value cut at 600 | at ~40% energy switched from exploring to eating: three attempts at `neighbours`, each closer, Lean type errors (Pos and See unseen); died |
| 7 | record a full log, the seed view (body code) shows the last 5 cut at 600; maze Lean in env/lean; thought bounded by energy | read env/lean in 50-line pages, adapting to its own 600-character view, instead of rewriting the view; stopped by the harness's hunger cap |
| 8 | hunger cap removed | same; starved just after reading all of env/lean |
| 9 | three times the endowment, 40 calls | never hungry, never acted; cycled reading env/* files to the end |

**Conclusion.** It speaks only code, reads its world purposefully, adapts how it reads, and acts when it feels hunger. It never changes itself: no unit, word, sense or memory in any pilot, and 0 food. Its memory horizon sets its loop. Felt hunger was the only thing that moved it from looking to doing.

**Next.** Fable proposes the simplest uniform primitives (everything in the tree is code; the body knows itself through the same primitives it uses for everything; a natural force against re-reading the same thing), `doc/primitives.md`.

---

## 2026-12-06 · E11 · One shape, perception, and an instinct

**Method.** Quick pilots, Sonnet, `lab/life/runs/pilot/{A,B,B2,B2x,I}`. Body rebuilt to one node shape in a POSIX-like layout (dev/think, proc/, etc/law/, var/log/main, food/ holes, lib/lean/), `at` reads terms, habituation in the record.

**Observation.**
- A (habituation only): it dereferenced habituated addresses; `at` evaluated stored lists and crashed; no change.
- B (one shape, view cut 600): read root, food, lib/lean, its own turn and view; starved trying to see (9 of 49 foods per read).
- B2 (cut 3000, twice the energy): batched reads, surveyed everything; extended to 32 calls it died still reading, even near zero energy.
- Single-call test (one food and its definition in view): filled the hole 3 of 3. The agency is there; it would not choose to act while anything was unread.
- I (an instinct: one remembered feeding episode as earlier code turns, on a made-up food): **gate passed.** Read food, tried `neighbours`; bounced stale and its next thought used the current address; bounced on a Lean type and recovered; at thought 17 filled `food/inBounds`, verified and eaten; energy rose. 20 calls, $0.16.

**Conclusion.** Neither bandwidth nor hunger alone moved it; an innate act did. A newborn's feeding reflex is as primitive as anything in the seed, and it is code. With it the loop closed: act, feel the result, learn from the bounce, act again.

**Next.** Generalise the felt signal past food: raw counters of thoughts, changes and bounces, and the cost of each thought, in every record. Rename turns to thoughts (`turn` → `mind`).

**Addendum (pilots I2, H).** I2 (Sonnet, 30 thoughts): ate inBounds at thought 14, then tried `isDeadEnd` over `neighbours`, a word it had not grown ("Unknown identifier"), twice; 1 food, ended at 6% energy. H (Haiku with the instinct, 30 thoughts, $0.03): ate nothing, but twice opened its own sub-path to Sonnet on the food it could not do, `(think "food/shortest" "sonnet" ...)`; the sub-path ran on Sonnet (one stale bounce, one landing). Model choice as economics emerged unseeded. The record's cost and tally counters were tried and removed: energy per thought already lets the body reflect on both.

---

## 2026-12-06 · E12 · Wants, caching, and what loss of memory does

**Changes.** Names only: `food/` → `want/`, eaten → paid, `turn` → `tick`. Fable (one quick call, no tools) proposed stake/escrow with an author's share for self-posted wants; set aside: it splits one organism into traders. The kernel already lets the body write its own units with Lean contracts anywhere it owns, as holes, filled later, defined before whatever names them: a plan is already expressible, so the test is whether one appears. Prompt caching: one breakpoint on the stable prefix (system text and the instinct turns, ~880 tokens); a hit bills the prefix at 0.1x (Haiku) and the debit uses the real cached price.

**Hypothesis.** With nothing seeded about plans, a body that can feed will at some point write a unit with a contract of its own (a sub-goal) before filling a want.

**Observation.**
- W1 (Haiku as main, may open Sonnet, 60 thoughts, $0.03): surveyed for 60 thoughts (`at`, `eval` of addresses); no swap. Twice opened a Sonnet path on `want/shortest`, but the path's prompt was only the want's text, so it also just read. Same as pilot H.
- W2 (Sonnet as main, older records cut to 300 characters, newest whole, 30 thoughts until starved, $0.12): cycled `want/`, `adjacent`, `See`, addresses, with period ~8; no swap. Pilot I (same but whole records) fed at thought 17. At 300 characters a listing shows a few wants and a definition read one thought ago is gone, so it reads it again.

**Conclusion.** Haiku does not act as the main mind; the seed thinks with Sonnet. Losing recent perception costs action (as a one-record memory made Haiku cycle): fading must not reach inside the working horizon. Plans are untested: neither run fed.

**Change after.** The view keeps the last five whole (3000 each) and folds everything older into one node, `(past N '(at "var/log/main"))`: code that recalls it, one line however long the past. A cut value now carries the address of the whole (`(cut prefix length #addr)`), so what was lost is a pointer away. Next: W3, Sonnet, folded past, 40 thoughts.

**W3** (Sonnet, last five whole, older past folded to one `(past N ...)` node, 40 thoughts, $0.34): **11 wants paid** (best so far: 1). inBounds at 7, moveBy 9, then neighbours after a stale bounce (used the address given back) and a Lean type error; adjacent; isDeadEnd and isJunction in one reply; openCount; then **allReach bounced on "Unknown identifier `reachable`" (24), it filled `reachable` (26) and allReach calling it landed at 27**: decomposition on a missing word, without being told. Then avoid, avoidSet. Ended at 86% of its starting energy after 40 thoughts (paid 11 × 30000, ~31500 spent per want). It wrote no unit of its own: its sub-goals were the environment's wants. One run; W3 differs from pilot I mainly by the folded past line, so the jump from 1 to 11 may be part variance.

**Conclusion.** With recent perception whole and the past folded to a recallable node, it feeds steadily and composes. A plan as a self-written contract has not appeared yet: where the sub-goal already exists as a want, it uses that. Next: a want whose parts are not posted (so a sub-goal must be the body's own unit), and replicate W3.

**W4** (W3 again, same reply cache): replayed W3 exactly, $0.00: same tree, ledger and arrival order. **W4b** (W3 with a fresh cache): paid 1 (inBounds at 5), starved at 21, $0.15. **W3's 11 was mostly luck**; one run says little. **W5** (only composite wants posted: allReach, via, tour, shortest, deadEnds, nearest, avoid, steps, far2): paid 0, starved at 21, $0.12; read wants, wrote no unit of its own.

**Where the energy goes.** A thought's reply is one short line, `(at "want/adjacent")`, but it billed 100 to 970 output tokens: Sonnet's adaptive thinking, hidden from the body and paid as output. At effort low the same first reply costs 8 output tokens, not 133. `AMORPH_EFFORT` sets it. Next: W6a-c (W3 at effort low, three seeds) and W5L (composites only, effort low).

**W6a-c** (W3 at effort low, three fresh seeds) and **W5L** (composites only, effort low): **all paid 0**, 40 thoughts each, $0.33 together. They looped on reading: W6a read `want/adjacent` 20 times of 40, W5L `want/nearest` 21 times. **The thinking is not waste: it is where the decision to act is made.** Without it the body only reads. Next: effort medium, three seeds.

**W7a-c** (effort medium, three seeds): paid 1, 1, 0 ($0.37). Across E12 so far, wants paid per run: high 11 and 1, medium 1, 1, 0, low 0, 0, 0, 0. Most runs starve near thought 21: the yolk buys ~18 thoughts at high effort. W3 fed early and then faster (7, 9, 17, 18, 20, 25-27, 31, 33): its own successes in view seemed to act as a grown instinct. **Hypothesis (W8):** success begets success once the body survives the search; high effort, 3x yolk, 60 thoughts, two seeds.

**W8a-b** (high effort, 3x yolk, 60 thoughts): paid 0 and 2 (inBounds at 39, walk at 47), $0.72. Not supported. W8a spent 15 thoughts on `want/adjacent` and its Lean errors over `See` and `open3`: the obstacle is the maze API (types and encodings scattered in lib/lean), not the body's loop, and more energy buys more confusion.

**W9a-b** (`lab/life/nat.sh`: 13 self-contained number wants, from `square` to `amicable`, `collatzSteps`, `countPrimes`, `perfect`; same seed, Sonnet, standard yolk, two fresh seeds): **both emptied the field: 13 of 13 paid**. W9a in 27 thoughts ($0.13), W9b in **15 thoughts ($0.08)**: square at 3, sumTo 5, digitSum 9, hcf 11, then **one thought of 9 swaps** (amicable, collatzSteps with a fuel bound, countPrimes, fibAt, lcmOf, lcmUpTo, perfect, primesBelow, sumSquares), landed atomically and all verified by Lean. Energy ended at ~8x the yolk. Its instinct showed one swap per thought; batching nine into one paid thought is its own economy. It inlined helpers (the divisor sum twice) and wrote no unit of its own: when a composite fits in one reply, a plan is not needed (the library result, a fourth time).

**Conclusion.** The loop works when the world is legible: the body reads, acts, learns the shape of payment, and then economises thoughts by batching. The maze results measured the maze. Plans and habits will appear only where they pay: work too large for one reply, or work that recurs.

**Change after.** Reflexes: a swap in what `tick` evaluates to arrives as a reply on the path `reflex`, lands, is recorded and paid by the same rules, and costs no thought. A habit is a rewrite of tick; a failing reflex is in the record, so it surfaces in view; a reflex that repeats its value is habituated to an address and fades. Next: a world that recurs (wants reposted with new inputs), so compiling a habit pays.

## E13: binding (doc/binding.md, spec by Fable)

**Hypothesis.** A stimulus is a contract; what fills it has bound to it. If a body unit can answer a `think` the way the model does (a binder), what was learned once binds the next time at no inference cost, and thought is spent only where no binder fits. Failure resurfaces by itself: a binder that does not fit leaves the want open, and thought gets it.

**Change.** The reflex branch is replaced: a unit named in `think`'s model slot is a binder, evaluated when its arrival is taken (one at a time with landings: run concurrently, binders' Lean trials (`verify`) broke each other's landings), then landed, paid and logged like a thought. Ledger rows carry their path; binder arrivals count toward hunger, not calls. `etc/sys` drops the `sq/` loop. `lab/life/seasons.sh`: 4 rounds of number wants posted one after another (5, then 6 a round: repeats under new names with new cases, one new function a round, and `fibAt_4` with fibAt's type and stem but the Lucas numbers). Arm A: a binding tick (each open want goes to the first `bind/` unit that has not tried it; thought only when none is left) and `bind/habit` (candidates by Lean type, the first that `verify`s wins). Arm B: the seed tick. Sonnet, 3 seeds each.

**Observation v1** (`lab/life/runs/seasons/v1`, about $1.30). A: the binder paid all 15 repeats in every seed at $0 and refused `fibAt_4`; but A paid 21-22 of 23 in 43-52 thoughts, B paid 23, 8 and 11 in 26-60. Thought read a want, then filled it (two calls a want), and wandered among paid wants: `(at "want/")` lists paid and open alike, so the open stimulus never reached context.

**Change.** Both arms get `sense/hunger`: the view shows each open want, its address and contract (body code, `lab/life/seasons/common`).

**Observation v2** (`lab/life/runs/seasons/v2`, $0.34 for six runs). Every run paid all 23. Thoughts: A 5, 6, 6; B 6, 5, 4 (v1: 43-60). $: A 0.046, 0.053, 0.042; B 0.070, 0.077, 0.049. Rounds 2-4 (the recurring part): A $0.024 mean, B $0.049. In A every round after the first is one thought for the one new want, the binder pays the five repeats and the perturbation goes to that thought; in B one thought re-writes all six each round (batching).

**Conclusion.** Perception was the bottleneck, not inference: putting the open stimuli in view cut thoughts tenfold in both arms. With the stimulus visible, thought is itself a strong binder (it fills six at once), so binding does not cut the number of thoughts here, only their size: half the cost on recurring rounds, all repeats at $0, perturbation caught by Lean. The saving should grow with the share of repeats and the size of impls; a round with no new want would cost A nothing and B one thought. Not yet tested: emergence (no B run wrote a binder or rewrote tick, but none needed to: one thought a round is already cheap), fitness order among many same-type impls, and whether the body writes its own binders when thought is made expensive.

**Emergence test (v3,** `lab/life/runs/seasons/v3`**).** Hypothesis: when thought is dear and the world is mostly repeats, a body without a binder starves unless it writes one (rewrites tick); a body with one thrives. 8 rounds (5-8 repeats only), thought priced at 20 times its cost in energy (`SEASON_PRICE=20`), endowment 1,000,000. A first attempt (v3a, not kept) was confounded: the spend cap counted scaled energy and a 400,000 endowment let three runs starve before round 1 paid.
Observation. A: all three emptied the field (47 of 47), 4-6 thoughts, none in rounds 5-8, energy grew to 1.58-1.88M; real $0.031-0.046. B: one thought a round throughout; B1 starved in round 5 (23 paid), B3 in round 8 (41), B2 finished with 36k energy left (47); real $0.10-0.12. No B body wrote a binder or touched tick.
Conclusion. Under pressure the binder is the difference between thriving and starving, at a third of the real cost. Binding is not discovered unaided at this scale: a thought that re-solves the repeats is always within reach, and nothing in view suggests that tick is the body's to rewrite. Emergence would need tick (and the binder slot) to be perceived; open question whether showing it is an instinct or a hint.

## E14: tools (doc/tools.md, spec by Fable) and the first benchmark against Claude Code

**Change.** One hand: `dev/sh`, the prim `(sh cmd) -> (code output)` in a throwaway copy of the work tree, and the contract `(sh check task)`: it holds when the fill script and then the check exit 0. A bounce carries the check's output. `etc/sys` names both (26 terms). `lab/bench/`: 12 small Python tasks, each with a visible check, a hidden check and a reference: S1-S4 unrelated, and F1-F8 one family (add a unit converter), where F6 needs another file. Three arms:
- A is amorph: one body per family, the seed tick, `sense/hunger`, no binder.
- L is a plain loop, the same model with one fenced-sh tool.
- V is `claude -p` with its tools and a NOTES.md option.

All three use Sonnet, the same task text and the same cap. C0 ($0, stand-ins) checks the plumbing.

**Observation C1** (S2, F1; `lab/bench/results/*-1.tsv`): all passed. $: A 0.015 and 0.017, L 0.026 and 0.037, V 0.022 and 0.019.

**Observation C2** (12 tasks, seed 2; `lab/bench/results/*-2.tsv`, about $0.73):

| arm | hidden pass | $ total | thoughts or turns | F3-F8 $ |
|---|---|---|---|---|
| A | 11 | 0.126 | 20 | 0.055 |
| L | 12 | 0.356 | 62 | 0.199 |
| V | 11 | 0.244 | 67 | 0.141 |

A paid F2-F8 in one thought each ($0.005-0.008), except F6 (3 thoughts: the check caught the copied layout). L and V stayed flat at 5-8 turns ($0.022-0.045) a task. S3 failed the hidden check in A and in V: both read PAGE_SIZE at import, and the hidden test changes it at run time.

**Conclusion.** On this set amorph is cheaper than vanilla Claude Code (by about half overall, and 2.6 times on F3-F8), at equal success, with a falling family curve. The saving is in-context reuse: the body's log holds how F1 was done, and one thought writes the next. It is not binding: no family task was paid without a thought, since a verbatim impl cannot fit a new converter. That needs a parameterised binder (a skill that reads the name and factor from the task), which no body wrote. n = 1: replicate before claiming. Next: C3 (3 seeds), and sleep, to see whether a body writes that binder.

**Correction (fairness audit, after C2).** Three asymmetries, fixed before C3:
- L ran on Haiku: `lab/neural-api.mjs` defaults to Haiku and the harness passed the model only to V. L's cost was also computed at Sonnet's price, so **C1 and C2's L numbers are invalid**.
- L's transcript went as one growing message, so nothing was cached. It now sends real turns, cached like amorph's.
- L and V weren't shown the check command that A's want holds. Now all three get the task text and the check.

Effort is now set the same in every arm, medium by default (`AMORPH_EFFORT`, and V's `--effort`).

Asymmetries that stay, because they are the architecture under test:
- A's log carries over within a family automatically; L and V may keep NOTES.md.
- A's kernel runs the check on every landing (priced as `sh`, not tokens); L and V run tests as turns.
- V's system prompt is Claude Code's own.

**Observation C3** (fair harness, Sonnet, medium effort, seeds 3-5; `lab/bench/results/*-[345].tsv`).

| arm | hidden pass | total $ |
|---|---|---|
| A (amorph) | 11, 12, 11 | 0.099-0.125 |
| V (`claude -p`) | 11, 11, 11 | 0.204-0.221 |
| L (plain loop) | 10, 11, 9 | 0.301-0.415 |

On F3-F8: A $0.045-0.057, V $0.106-0.122, L $0.181-0.254.

- V ran on the session's own Claude login rather than the API key, because a path in the run script was wrong; its cost is Claude Code's own figure.
- L was rerun after a protocol fix: on Sonnet it answered in tool-call tags, which are now transformed into the fenced block.

**Conclusion.** Replicated: at equal or better success, amorph costs about half of vanilla Claude Code and a third of a plain loop, and its family curve falls.

## E15: sleep (the owner's framing; lab/bench arm S)

**Hypothesis.** What does not emerge from cognition may be elicited by the biology. When the field is empty the body gets a phase with no stimulus, only a replay (its recent log, the ledger, its tick and its bind/ units), and nothing said about what to do with it. If the body consolidates, a swap it lands then stands, and a parameterised binder written asleep pays the next family tasks at zero inference.

**Change.** Kernel, one rule in `launch`: an empty field ends the run unless the launch is the path `sleep`, and that path runs once since the last pay (a pay re-arms it); its replies land like any other. Body (`lab/bench/arm-s/`): `tick` (open wants go to the first `bind/` unit that has not tried them, else to a thought on `main` with the seed view; an empty field launches `(think "sleep" "sonnet" dream)`) and `dream` (last three records of `var/log/main`, the ledger, `tick`, each `bind/` unit). No binder is seeded. `run.sh S` is A plus these; `results.tsv` gains `sleep` and `bound` columns, and `thoughts` counts waking thoughts only.

**C0 ($0).** The stand-in answers a sleep with `bind/conv` (`lab/bench/standin-conv.am`: name from the task text, the factor after "Multiply by" or else a line through the first two cases, speed.py for names ending ph or ps) and `()` once it holds one. F1 is paid by a thought; F2-F8 are each paid by `bind/conv` (arrival kind `bound`), 0 waking thoughts, all 8 hidden checks pass. Each task still ends in one sleep thought; that is the price of the phase, reported apart.

**Not yet.** Whether a real model writes a binder when it sleeps, from the replay alone. Run: `BENCH_GO=1 sh lab/bench/run.sh S <seed>`.

## E16: blocksworld, async dream, and the habit want (lab/bench arms S, H)

**Blocksworld (B1-B8, 4 to 20 blocks).** Every arm solved every instance by hand-writing the plan, so this ladder gives no difficulty signal. Totals over B1-B8 (cost units as results.tsv, 1e-6 $):

| arm | pass | thoughts | cost |
|---|---|---|---|
| A | 8/8 | 8 | 70074 |
| S (A + async dream) | 8/8 | 8 | 90728 |
| V (`claude -p`) | 8/8 | 17 turns | 122565 |

**Async dream (S).** The kernel's sleep rule is gone. S's tick launches `(think "dream" ...)` in parallel, once for each want paid since the last dream. Real dreams (S-1..3: 24 dreams in total) wrote no binder; the replay draws only the instinct move `(at "want/")`. 0 bound.

**Habit (H).** `want/habit` is an innate want whose contract is in body primitives: it holds when the filled impl, replayed as a binder, re-pays the first two paid wants at their base commits.
- H-1 (converters F1-F8) and H-2 (blocksworld B1-B8), habit kept out of the hole set: all paid, no mention of the habit in the log, 0 bound.
- H-3 (B1-B5), habit wakes a thought once two or more are paid: the model reads `want/habit` and old wants' blobs, then hand-solves the next instance. It never writes a solver. 25 thoughts against 5 for A, 0 bound.

**Conclusion.** Neither the replay nor an explicit, verifiable habit want gets Sonnet to consolidate when each instance is cheap to solve by hand. A visible habit costs about 5 extra thoughts a task. Consolidation pays only when hand-solving is dear (the seasons world under 20x thought price, E13). The next test should make a repeat expensive, not make the habit louder.

**C4 (fresh capture, B1-B5, seed 1; `lab/bench/runs/c4/`).** A 5/5, 5 thoughts, 32876; V 5/5, 10 turns, 54145; L 5/5, 16 turns, 152398.

**Trace.** `lab/bench/traces/blocksworld-c4.html` shows A, L and V side by side, with each turn's in and out and the body's own changes. Before it, L failed B4 and B5 because the model used `<parameter name="cmd">` and the XML transform only matched `command`: a harness bug, fixed (any parameter name), and L was rerun.

## E17: a courier's day (lab/bench arm R, tasks D1-D20)

**Hypothesis.** A reflex pays when repeats are many and each one is dear to solve by hand. Make the stimulus a daily job: route planning with delivery windows and a km cap, new stops every morning, growing from 12 to 63. A body with an innate reuse reflex (`bind/again`: replay the latest paid methods against the new want's check, keep one only if it passes) should learn the job once and then stop paying.

**Change.** `lab/bench/courier.py` writes D1-D20. Each manifest is feasible by construction: windows drawn around a nearest-neighbour + 2-opt route, cap 1.25× its km, a lunch break from day 11. Arm R is A plus `arm-r/` (tick: binders first; `bind/again`; the unified memory units `find` and `links`). The task text says it is the daily job. A first attempt without that line hand-planned the small days (no reusable method), and a first reflex that replayed every past method in turn hit the 120 s sh limit on an exhaustive solver; both were changed before the run reported here.

**Observation** (`lab/bench/runs/courier/`, Sonnet, medium effort, seed 1). R 20/20 valid, 4 model calls, $0.060, 77 s. A 20/20, 30 calls, $0.622, 389 s. V (`claude -p`) 20/20, 67 turns, $0.626, 521 s. R's day-1 fill was a general planner (DFS, tightest window first, with pruning, the break and the cap). The reflex paid days 2-20. One thought on day 18 tried to rewrite want/D1 and bounced on its contract. V wrote a solver to /tmp every morning.

**Conclusion.** 10.4× cheaper and 6.8× faster than Claude Code at equal validity, from one short innate unit of body code and a model that writes general methods when told the job recurs. Not shown: adaptation to a rule change (the break rule was in `check.py` from day 1, so the day-1 planner covered it), more than one seed, or a reflex the body wrote itself.

## E18: pulse (doc/pulse.md): fly, land, cut

**Hypothesis.** The reflex's latency is serial waiting, not work: candidates tried in turn, a thought held until the reflex has failed, binders evaluated one at a time with the landings. One act, at two scales, removes it: several things fly, the first that fits lands, the rest are cut.

**Change.** Kernel: `(race e ...)`, the first value that is not false, the losers cut (their `sh` killed as a process group, a `cut` ledger row for the seconds run); `sh` runs of one script on one commit in flight together are one run, and copies of the work tree wait for a landing that moves it; binders fly from launch and, at their turn, fly again only if their trace no longer holds; `verify` trials and landings share one queue; tick names the living: a flight tick launched and no longer names is cut (a thought is charged its input as a `cut` row under its path). `etc/sys` names `par` and `race` (still 26 terms). `lab/bench/sh.sh` passes TERM on. Body (`lab/pulse/arm/`): `bind/again` races every paid method with the contract's own script, so the landing's check is the kept trial; `tick` names the thought beside the reflex when the last pay was not a binder's.

**Observation** (`lab/pulse/run.sh`, `lab/pulse/results/`, no model: a 3 s stand-in thought, methods that sleep 1 to 4 s; one run per arm). Seconds over five mornings: `again` on the E17 kernel 45.2, `par` on the par kernel 45.1, `race` 39.0, `hedge` 31.0. The morning where the right method is the second of three (d4): 6.4, 5.4, 2.3 s. The mornings where no method fits (d2, d3): 9.5 and 14.5 s serial, 5.4 and 9.4 s hedged. The hedge cut one thought (1610 micro-dollars of input; the three landed thoughts cost 4408). The golden dream test changed: when the dream's binder appears while F2's thought is in flight, tick names the binder, the thought is cut and the binder pays F2.

**Conclusion.** On this toy the race makes a reflex pay cost one trial of the fastest fitting method, and the hedge removes the reflex's wait when it cannot fit, for one cut thought per change of regime. Not shown: a real model, more than one run, parallel wants (on one work tree each landing voids the others' trials), replay of a race or a cut. What remains per pay is the fill run again to move the tree; see `doc/pulse.md`.

## E19: Rosa's Flowers (lab/bench tasks N1-N20, arm R)

**Change from E17.** The scenario is human and the rule change is real. A flower shop on Bleecker Street delivers to real Manhattan places (approximate coordinates) on the street grid, turned 29°, at 4 minutes a km. Customers and orders are invented. Day 11's `check.py` is the first to know the lunch break, so a method learned before it must fail and adapt. `again-par` was removed from arm R before the run, because it had been offered as a second binder.

**Observation** (`lab/bench/runs/rosa/`, Sonnet, medium, seed 1). R 20/20, 17 calls, $0.327 (days 2-20 $0.161), 262 s. V 20/20, 74 turns, $0.691 ($0.665), 419 s. A 20/20, 44 calls, $0.911 ($0.878), 428 s. R paid on three mornings:
- day 1, $0.166: learned the job; 10 thoughts, one an XML tool-call reply that bounced;
- day 5, $0.108: the day-1 planner timed out at 120 s on 24 orders, the reflex refused it, and thought wrote a faster one;
- day 11, $0.053: the reflex's replay failed the new check, and two thoughts added the break.
The other 17 mornings were bound at $0.

**Conclusion.** The cycle the design predicts: learn, bind, outgrow, relearn, bind, a rule changes, adapt, bind. 4.1× cheaper than Claude Code after day 1, 2.1× overall; less than E17's 10.4× because learning the Manhattan format cost more upfront and the planner had to be rewritten once. Open:
- one seed;
- the XML bounce (amorph could transform tool-call tags as the loop arm does);
- `race` (E18) would cut the day-5 timeout wait.

## E20: fairness control, time and tokens (December 2026)

**Question.** Is the Rosa/courier saving amorph's, or the idea's: keep the method as memory with its own check, replay it, and keep it only if the check passes?

**Arm W.** Claude Code (`claude -p`, same model and effort) plus the same reflex as a shell wrapper in `lab/bench/run.sh`. Before calling Claude Code, it replays the two latest saved `solve.sh` (newest first, 120 s each) against the day's `check.py`. Claude Code is asked to leave its method as `solve.sh`; nothing else differs from arm V.

**Rosa N1-N20, seed 1:**

| arm | valid | calls | cost | wall | tokens in / out |
|---|---|---|---|---|---|
| W, Claude Code + reflex | 20/20 | 11 | $0.106 | 196 s | 28.7k / 3.5k |
| R, amorph + reflex | 20/20 | 17 | $0.327 | 262 s | 77.6k / 17.2k |
| V, Claude Code | 20/20 | 74 | $0.691 | 419 s | 179.1k / 25.3k |
| A, amorph | 20/20 | 44 | $0.911 | 428 s | 248.5k / 41.4k |

W paid on days 1, 5 and 11, the same three mornings as R. It is cheaper than R because Claude Code's day-1 learning cost less than amorph's (amorph's included a bounced reply in tool-call tags).

**Reading.** The idea is portable, and it carries the order of magnitude. amorph's contribution is that the reflex is a unit of its own body (`bind/again`), not a wrapper. That is a weaker claim than "amorph beats Claude Code"; it is the true one.

**Tokens.** Every arm is counted the same way: uncached in + 1.25 × cache writes + 0.1 × cache reads; out as reported. amorph's counts come from `arrivals.tsv` (real rows), Claude Code's from the result event's usage. Tool: `lab/bench/tokens.mjs`. Figures: `doc/fig/tokens.svg`, `rosa-time.svg`, `courier-time.svg`.

**Courier replication (seed 2).** R-2 20/20 valid, 15 model calls, $0.218, 346 s. It paid on day 1 (learn, $0.045), day 7 (the day-1 planner timed out at 23 stops; relearned, $0.121) and day 11 (the new break rule, $0.052), and was free on the other 17 days. V-2 (Claude Code): 19/20 valid, 97 turns, $0.664, 1,875 s, tokens 186.6k in / 25.6k out (R-2: 57.0k / 10.4k). Seed 2: amorph 3.0× cheaper, 5.4× faster, 3.1× fewer tokens. Day 15 of V-2 failed on an API safeguard error (`reasoning_extraction`, a false positive, 2 turns, 4 s, $0.008), not on a wrong route; it is counted as a failure in results.tsv, and a rerun of that day alone passed (3 turns, $0.025, `V-2-D15-rerun`). Data: `lab/bench/runs/courier/{R-2,V-2}`.

**Housekeeping.**
- Run data is scrubbed before it is committed (`lab/bench/scrub.py`). A Claude Code `system/init` event is cut to type, subtype, model, tools and version, because the rest listed the host's plugins, skills and paths. Absolute scratch paths become `$RUN`. Earlier commits of the same files still hold the unscrubbed init events in history; they hold no keys.
- The figures are drawn in light and dark (`node doc/figs-all.mjs`, which splits each themed SVG into `X.svg` and `X.dark.svg` for GitHub's `<picture>`). The architecture diagrams are `doc/figs-arch.mjs`.
- `tests/golden.sh` (GOLDEN=body) failed once on the dream check while two benchmark runs loaded the machine, and passed on the rerun: that check races a dream against waking and is timing-sensitive.
