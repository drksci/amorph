# organism: a tree whose output binds to it

A design, not a result. Built, and dry-run against a stand-in model and a stand-in Lean REPL (`tests/golden.sh`); no real call has been made and no real result exists.

## 1. The mechanism

A reply that lands is already source in the tree, and the next prompt is already drawn from the tree, so output re-enters as input with no extra step. What is missing is a reason to use it: the study showed that Haiku, free to write 1,000 characters, writes its own breadth-first search and ignores the library. The mechanism is therefore one constraint and one freedom. The constraint: a reply may be at most `cap` characters, small enough that a hard word cannot be written from primitives in one reply and can only be written by calling words that landed before. The freedom: a reply may be a word nobody asked for (a `def` with its own name and type, no claim), which lands if Lean accepts it and is removed again if, two passes later, no word that holds a claim calls it. All open tasks are offered at once, in no order of difficulty. What can be built now lands; what lands changes what can be built next.

| role | in amorph | behaviour |
|---|---|---|
| genome | `lean/Amorph/Words/*.lean`, `law/*.lean.claim`, in git, each at the address of its content | as today |
| expression | `leanprompt.am`, `leansigs.am`: the signature and one-line description of every word | as today; the prompt's address is the key in `.amorph/neural` |
| synthesis | `dev/neural` (Haiku) | outside the tree: the chemistry, not the organism |
| product | the reply, a Lean body of at most `cap` characters | cap is new |
| check | `leancmd.am` to `dev/lean`, `leanjudge.am`: types, totality, the claim on mazes drawn from the reply's own address, every older claim again | as today |
| binding | `leanact.am` writes the word; its type is the site: a later body docks only if Lean elaborates the call. A caller that holds a claim holds what it calls | as today, plus claimless words |
| selection | the check, the cap, and removal of what nothing calls (`forget.am` does this for Lisp words) | removal for Lean words is new |
| reproduction | a copy of the tree per attempt (`lab/maze/run.sh`), the library carried by `MAZE_WORDS`, one commit a pass | as today; see what is rejected |

New code, about 90 lines:

- `lab/organism/run.sh`, about 100 lines (a third of them the header), pre-registration in its header. Passes over the open tasks in alphabetical order, each attempt in a fresh copy seeded from the trunk library (`MAZE_WORDS`, `MAZE_TASK_CAP=1`), a landed word frozen back to the trunk as `lab/study/run.sh` freezes; at the end of a pass, claimless words that landed two or more passes ago and are reached by no word that holds a claim (directly, or through other words, so a helper of a helper stays) are deleted and the rest renumbered and the stamp redrawn; `population.tsv` is written.
- `leanact.am`, about 25 lines, all inert without `dev/cap`: a reply over `dev/cap` characters bounces; a reply that begins `def ` is checked alone (no claim, and no older claims, which a new def cannot break) and written as a word, the task left open. It bounces if its name is taken, is the name of any task in `maze/` (else a helper called `region` would block the task `region` for good), is not a lowercase letter then identifier characters with no dot, or the reply holds a second `def`. `leansigs.am`, 3 lines: a word with no law shows its own first comment line as its description, as a word with a law shows its task text.
- `leanprompt.am`, 2 lines, only when `dev/cap` exists: the cap, and that a reply may instead be one smaller `def`. With no `dev/cap` every prompt is byte for byte what it is today, so every cached reply still answers. Checked: the 26 study tasks and the other `maze/` tasks, library on and off, dev/stderr empty and not, with 24 laws kept, give the same bytes before and after the change.
- `lab/maze/run.sh`, 1 line (`MAZE_REPLY_CAP` to `dev/cap`); `tests/golden.sh`, about 30 lines of stand-in checks, which run with no Lean toolchain: a stand-in REPL that says every `#eval` is true and an error where the source says `BAD` tests leanact's own branches (cap bounce, claimless landing, name bounce, the stamp, the prompt), and `lab/organism/run.sh` is run on 3 tasks with a stand-in model. What Lean itself accepts is not tested there.

## 2. Why the binding is not contrived

Variation comes from one place. The cache returns the same reply to the same prompt, so a new reply exists only when the tree has changed: variation is exactly as wide as the change in the genome. Selection comes from three things that rank nothing: Lean accepts a body or does not, a claim prints true or does not, and a word is called by something that holds a claim or is not. No score is computed, no reply is compared with another, and nobody chooses a survivor.

Nobody writes the order in which tasks fall, the intermediate words, or which words stay. What is hand-written, and should be counted against the claim: the 26 claims (the environment; food is also given), the cap, and the two-pass grace before removal. The cap is a scale model of a real limit. One reply has a finite reliable length whatever anyone does; the cap moves that edge down to where 100 calls can reach it, instead of needing tasks of thousands of lines.

Parts of the analogy that are decoration, and are left out:

- Genome, transcript and protein as three things. Here the stored word and the acting word are one file. The ribozyme is the closer picture, and "transcription factor" is true only of the prompt: a landed signature changes every later prompt.
- Folding. Lean's check is pass or fail, not a minimum of anything.
- Hormones and metabolism. Greptides, mood and strength have never been ablated, and energy never bound in the study. None of them is used.
- Populations, crossover, fitness-proportional reproduction. There is one lineage. A copy per attempt is bookkeeping, not heredity among competitors. Reproduction is the weakest row of the table and the design does not lean on it.
- Replies rewriting `prompt.am` or `act.am`. Possible, since only host code is pinned, and the truest self-regulation. No law says what a better prompt is, so nothing would select. Not in a first run.

## 3. Simple to complex, measured

Pass 1 lands whatever fits under the cap from primitives. From then on a task can fall only when its parts exist, so the order of landing is the order of dependence, found by the run. Under a 400-character cap, the uncapped words of study run 1 put region, distTo, distMap, pathBetween and components out of reach of one cold reply, and five of the six held-out tasks.

- Primary: the frontier. Tasks landed by the bound arm that the unbound arm, given the same number of calls on each, did not land. This is the README's condition: advantage past what one reply can do.
- Secondary, descriptive: the longest chain of calls from a claim-holding word down to primitives; bytes of the library against the 10,542 bytes of run 1's uncapped twenty; claimless words that survive.

Depth alone is not evidence. A wrapper adds depth and no frontier, which is why depth is secondary.

## 4. Economy

Haiku does all synthesis, one call an attempt, replies of at most 400 characters against prompts of roughly 1,000 to 1,500 tokens: about 150,000 tokens for 100 calls, before the CLI's own overhead, which is not measured here. Every reply is kept in `.amorph/neural` under the address of its prompt, as today. Two consequences: a pass in which nothing landed costs nothing to repeat, and pass 1 is the same prompt in both arms, so the control's first try at every task is free.

Opus never scores a word and never picks one. It is the environment's author and its auditor, at most 4 calls:

1. Before: read a stand-in dry run (`MAZE_NEURAL`) and confirm the harness and the cap behave as registered.
2. After pass 1: read `population.tsv` (at most 40 rows) for a degenerate run, such as every reply over the cap.
3. After the stop: read the five deepest words for a claim passed vacuously. A claim is a test, not a proof. A fault is answered by a stronger claim, which is a law added, never by deleting a word.
4. Write the result.

Later, when a niche is exhausted, Opus's one high-value act is writing the claims of the next: a Lean checker with held-out cases, the expensive thing to get right.

## 5. First experiment

Pre-registered in the header of `lab/organism/run.sh`, committed before any real call.

- Pool: the 20 grow and 6 held-out tasks of the study, all open from the start, alphabetical. Cap 400 characters (the kernel has no byte length; all but Lean's arrows and the like are one byte each), fixed from run 1 before this run.
- **bound**: library on. A failed attempt leaves nothing; only the tree carries forward.
- **unbound** (the control that cannot bind its own output): `AMORPH_LEAN_LIBRARY=off`. Same prompt, same cap, same permission to write a `def`; its words are written and never shown or carried. Each task gets as many tries as bound made on it, in one copy with `dev/stderr` carried, so it has the retry information bound lacks.
- Reference, free by replay: study run 1, uncapped, in curriculum order, 20 of 20 in 21 calls.

Hypotheses.

- H1: bound lands more of the 26 than unbound at equal calls per task.
- H2: every word bound lands after pass 1 calls an earlier word, and the longest chain is at least 3.
- H3: at least one claimless word is called by a claim-holding word that lands: a stepping stone nobody supplied. **Expected not supported.** Haiku more likely proposes helpers that type-check and nothing uses.

Measured per arm: tasks landed, by pass; calls; bytes; depth; claimless words made, called, removed. Stop: a pass in which no word lands (a claimless word counts, since it changes the next prompt), or 5 passes, or 60 real calls bound and 40 unbound, whichever is first. n = 1; indicative only; the unsolved reported like the solved.

## 6. Risks

- **Most likely failure**: the organism stalls after pass 1. A search does not fit in 400 characters even over `spread` and `freshNbrs`, the helpers proposed are not the ones needed, and both arms end on the same set. The cap may equally be too loose, and the measure sits at its ceiling again.
- If H1 holds and H3 does not, the stepping stones were the hand-made pool, presented unordered. That is forced reuse, not self-made growth, and should be reported as that.
- Claimless words have no checked behaviour. A wrong one is caught only when a caller's claim fails, and until removed it costs prompt space.
- Run 2 of the study found descriptions raise reuse. A claimless word's description is the model's own and unchecked.
- A claim passed on held-out mazes can still be wrong, and a wrong word called by others spreads.
- One cap, one pool, one run. A different cap could reverse the result.
