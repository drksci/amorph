# Tools: what a coding agent has, as body code

A design, not built. Read against `doc/binding.md`, JOURNAL E12 and E13, `etc/sys` and `kernel.ts`.
**Q** marks an open question, not a decision.

## The idea
A coding agent has four things: tools, skills, workflows, and checks. The body already has the last three.
A skill is a binder. A workflow is wants and think paths. A check is a contract. The one thing missing is a
hand: a way to touch files outside the tree. So the kernel gets one device, `dev/sh`, and one rule for it.
Reading, searching, editing, fetching, testing and delivering are all that rule.

## The one rule
`(sh "command") -> (code output)`. The command runs in a throwaway copy of the **work tree**. The work tree
is a git base commit plus the impls of the filled `sh` wants, applied in the order they were paid.

Three things follow, with no further rule:
- **Looking is free of effect.** A thought replies `(sh "grep -rn slug src")`, the way it replies
  `(at "want/")` today. The value lands in `var/log/<path>` and the view shows it. Writes made by the command
  are thrown away with the copy.
- **Editing is a swap.** A want with contract `(sh check text)` takes a shell script as its impl (a
  `git apply` heredoc, a `cat >`, a `sed`). `verify` is `(sh (str impl "\n" check))` and holds on exit 0.
  A bounce carries the tail of the output, so a failing test is perceived without a second call. A landed
  impl moves the work tree forward. There is no edit tool, and no edit that was not checked.
- **Replay holds.** A reply is kept under the hash of (work tree commit, command), as Lean's is under its
  command. The same command on the same tree is never run twice.

`dev/sh` is wired in `.amorph/dev/sh` like `dev/think`: the sandbox (container, network policy, time cap) is
outside the world, so nothing in the body can read or widen it. `device()` already runs a wired command with
stdin; the new code is the prim, the work tree and the contract form.

| Claude Code | Here | Where it lives |
|---|---|---|
| Read, Grep, Glob | `(sh "sed -n 1,80p f")`, `(sh "grep -rn x .")` | prim; wrappers under `tool/` are body units |
| Bash | `(sh cmd)` | prim |
| Edit, Write | impl of a `sh` want, landed by `swap` | existing step |
| WebFetch | `(sh "curl -sL url")`, if the sandbox allows the host | wiring |
| Skill | a unit under `bind/` (acts) or `skill/` (advises) | body |
| Plan, todo list | wants the body posts for itself, as holes | exists (E12) |
| Subagent, fan-out | `(think path model (view want))`, several in one reply | exists |
| Verification | the contract: `(sh check)`, `(lean ...)`, or a term | kernel |
| Deliverable | the work tree: one git commit per paid want | falls out |

## Skills
There are two kinds, and both are units found by the shape of a contract.
- **A skill that acts** is a binder (`bind/<name>`): a function from a want to a swap. Tick offers it each
  open want it has not bounced on. The check decides fit, so nothing describes "when to use". `bind/habit`
  works on `sh` wants unchanged: it tries the impl of each paid want of the same coarse shape.
- **A skill that advises** is a unit `skill/<name>` whose contract is the contract of the want it was learnt
  on and whose impl is text or a function. A sense, `sense/skills`, shows one line per skill whose shape
  matches an open want. The thought reads the whole with `(at "skill/x")`. This is the description list and
  the lazy load of Claude Code skills, in two body units.

A skill is born when a thought that fills a want also swaps in a `bind/` or `skill/` unit in the same reply.
Nothing asks for it. It pays when the family recurs, because binders pay repeats at $0.

**Q** The coarse shape of a `sh` contract. Proposal: the check command with paths and literals removed
(`pytest -q _`). The fine shape is the task text and the check itself.
**Q** Seed `sense/skills`, or only `bind/habit` and `sense/hunger`? The benchmark runs seeded first.

## Workflows
- **Plan.** A thought posts sub-wants of its own with their own checks:
  `(swap "want/t7/parse" false '(sh "pytest -q tests/test_parse.py") '(_))`. They appear in `sense/hunger` and
  are filled by any binder. A test written first is a want. Self-posted wants verify but do not pay (E12).
- **Subagent = division.** Not a separate agent with a summary to hand back, but a cell dividing: a second
  path of the same loop over the same body. One tree, one ledger, one energy; each path has its own working
  memory (its `var/log/<path>` and its view's focus). The kernel already keeps several paths in flight over one
  tree, so this adds nothing. Division is a `think` step naming a new path (`main/2`), from a reply or from tick.
- **Competition, not delegation.** Paths race on the shared tree: every reply is compare-and-swap, so on one
  want the first fill that verifies lands and the others bounce stale, and see why in their own log. Paths
  draw on one energy, so a path that spends without paying starves its siblings; its net in the ledger falls
  and tick stops dividing to it. The join is the winning swap; there is nothing to merge or summarise.
  Competing hypotheses on a hard want are two paths with different models or views on the same site.
  A cheap model on a read-only path is the Explore agent; its log is shared memory any path can `at`.
- **Nesting = recursive thought.** The same step, taken from inside a path: a thought that cannot fill its site
  posts sub-wants (a plan) and divides a child path for each, named under its own (`main/parse`,
  `main/parse/tokens`). The child sees its sub-want in focus, fills or divides again; when the sub-wants are
  paid the parent's site becomes fillable by composition and the parent's next thought (or a binder) closes it.
  Depth is bounded by energy, not by a limit: every level pays its own thoughts from the one ledger.
  Sibling competition and nested recursion are one primitive (a `think` step to a new path); only the name differs.
- **Fan-out and join.** One reply holds several `sh` reads or `think` steps; a sense shows the last record
  of each child path.

**Q** `view` with a focus is specified in `binding.md` but the seed `view.am` takes none. It is needed here.

## How an outside task enters
The harness writes one unit and sets the base commit, the way `seasons.sh` posts Lean wants:

    (u want/t7 (sh "git checkout -q BASE -- tests && pytest -q tests/test_slug.py"
                   "Add slugify(s) to textkit/slug.py: lower case, runs of non-alphanumerics become one dash.")
               (_))

- "Make this test pass": the check is the test command and the text is the task statement.
- "Add function f with these cases": the harness writes the cases as a visible test file in the base commit;
  the check runs it.
- The check restores the files it trusts before it runs, so an impl that edits the tests gains nothing.
  That line is world code, written by whoever posts the want.
- Pay is by the visible check. The hidden check is never in the tree; the harness runs it afterwards.

## Kernel changes
Add (one device, one rule):
1. Prim `sh` over `device('sh', ...)`, with the work tree and the (commit, command) reply cache.
2. `verify` and `land` accept the `(sh check text...)` contract form; a landed impl commits the work tree.
3. A ledger row `sh` per call, priced by `proc/price/sh` per second, counted toward hunger, not calls.

Delete:
- The `tool/<name>.<ext>` device branch in `device()` and `limits.toolCalls`: a tool is a unit over `sh`,
  and the ledger is the limit.
- **Q** `dev/neural`, its `neuralCalls` limits and the `put` to `dev/<name>` path, if `think` has replaced them.
- **Q** The kernel's bottom-up search section: it is a binder and belongs in the body as `bind/search`.

`etc/sys` gains one signature line, `'((sh "command") -> (code output))`, and one instinct turn in which a
`sh` want is read, looked at once and filled. Re-check that the cached prefix still has one breakpoint.

Body code, all of it rewritable: `tool/*` wrappers, `bind/*`, `skill/*`, the senses, `view`, `tick`.
**Q** Is the 120 s device cap right for a test suite?
**Q** Network commands are not a function of the work tree. Cache them by command and day, or not at all?

## Benchmark
Three arms, the same model id and the same thinking effort (E12: effort decides whether amorph acts):
- **V**: `claude -p "$(cat task.txt)" --model M --output-format json`, tools limited to Bash, Read, Edit,
  Write, Grep, Glob, run in a copy of the repo. The JSON result gives cost, usage, turns and duration.
- **L**: a plain loop, `lab/bench/loop.mjs`, on `lab/neural-api.mjs`: one `sh` tool, a system prompt the size
  of `etc/sys`, one cache breakpoint. It separates the paradigm from Claude Code's large prompt.
- **A**: amorph with the changes above, seeded with `bind/habit`, `sense/hunger`, `sense/skills`.

Tasks, in `lab/bench/tasks/<id>/` (`repo/`, `task.txt`, `check`, `hidden/`, `ref.sh`). Python, repos under
300 lines, 12 tasks:
- **S1 to S4**, singles: fix a bug behind a failing test; add a function from cases; a change across two
  files; a refactor that must keep the tests green.
- **F1 to F8**, one family in one repo, in order: "add converter X to the registry", same structure, new
  name and cases. F3 and F7 have every parameter in the task text, so a binder can fill them with no
  thought. F6 is the perturbation: same shape, but the right edit is in a second file.

Harness, `lab/bench/run.sh <arm> <seed>`:
- Each arm gets `task.txt` word for word. V and L get it as the prompt; A gets it as the contract text.
- State persists across F1 to F8 in every arm: the repo for all, and a `NOTES.md` that V and L are told they
  may keep. That is their memory, so reuse is possible for them too.
- Hidden checks run the same way for all: `score.sh` copies `hidden/` over the final tree and runs it in a
  fresh container. For A the final tree is the work tree commit.
- Budget per task: $0.30 (**Q**: reset at C1 to twice what L spends on S2), 25 model calls, 5 minutes.
  A fresh `.amorph` per seed, so no reply cache carries over.
- Counting: every arm is billed from API usage at list price, with cache writes and cache reads at their
  real multipliers. A reply-cache hit in A is billed as a real call. Binder attempts cost $0 of inference,
  but their wall time and `sh` seconds are reported.

Measures per task: hidden pass, $, tokens (fresh in, cache write, cache read, out), wall time, thoughts
(model calls). For A also: the share paid on a non-device path, and attempts with bounces. Over F1 to F8:
$ and thoughts against task index, per arm.

Checkpoints. Stop at the first that fails.

| | Runs | Cost | Go on only if |
|---|---|---|---|
| C0 | no model: `ref.sh` as the impl in A, and applied by hand in V and L | $0 | hidden fails on base and passes on ref, for all 12; A pays each |
| C1 | S2 and F1, one seed, three arms | under $0.50 | A pays both within 15 thoughts. If not, fix the view, not the benchmark |
| C2 | F1 to F4, one seed | under $2 | A's $ on F3 and F4 is under half its F1, or a `bind/` or `skill/` unit was written |
| C3 | all 12, three seeds | under $8 | (final) |

**Wow.** On the singles A passes as many hidden checks as L, within one task, at no more than 1.5 times
L's $. On F3 to F8 A costs a fifth of L per task, at least half of them are paid on a non-device path, and
F6 bounces on its check and reaches a thought. Stronger still: the binder that pays them was written by the
body and not seeded.

**Falsified if** any of these holds over three seeds:
- A passes two or more fewer hidden checks than L at the same budget.
- A's singles cost more than three times L's: tools through code cost too many thoughts.
- The family curve is flat: no reuse by F4.
- Reuse appears but A's total $ over the family is not below L's. That is E13 again: thought is already a
  cheap binder, and binding has nothing to save at this size.
- Tasks paid by a binder fail hidden checks more often than tasks paid by a thought: the visible check is
  too weak a contract to bind on.

**Q** V's own defaults (system prompt size, thinking, any budget flag) must be read from the installed
`claude` version before C1 and recorded, not assumed.
**Q** If V beats L clearly, the gap is Claude Code's prompt and tools, not the paradigm. Compare A to L first.
