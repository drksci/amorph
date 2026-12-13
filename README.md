<h1 align="center">amorph</h1>

<h3 align="center">A code organism that remembers what worked, and stops paying for it</h3>

<p align="center">
  <a href="https://drksci.com"><picture><source media="(prefers-color-scheme: dark)" srcset="https://drksci.com/badge/by-drksci-dark.svg"><img src="https://drksci.com/badge/by-drksci.svg" alt="by drksci" height="20"></picture></a>
  &nbsp;<a href="https://drksci.com/amorph"><b>Read the write-up on drksci.com</b></a>
</p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="doc/fig/morph.dark.svg">
    <img src="doc/fig/morph.svg" width="860" alt="The body of amorph grown as one mirror-symmetric creature, a cell per node of its code, over twenty mornings of planning a florist's van route across Manhattan. The slate innate body (kernel, tick, view, ledger, memory) and the green reflex sit at the centre; a cyan method grows on day 1, a violet one on day 5 when the first planner gets too slow, and amber wings on day 11 when a lunch-break rule arrives. On every other morning the reflex replays the latest method, and the API cost stays at $0.327 against Claude Code's $0.691.">
  </picture>
</p>
<p align="center"><sub>The body of the Rosa's Flowers run, grown as one creature: a cell per node of its code, mirror-symmetric, by the growth rule of <code>organism/codec/body.ts</code>. A new method grows in a new colour on the three mornings thought was paid for. On the other 17 mornings the reflex replays it, and the cell it adds is soft.<br><a href="doc/fig/morph.gif">GIF</a> · <a href="doc/fig/morph.webm">WebM</a> · <a href="doc/fig/morph/">one still a morning</a> · drawn by <code>node doc/figs-all.mjs</code> from <code>lab/bench/runs/rosa/R-1</code></sub></p>

<br>

### tl;dr

Most agents start every task from scratch: they read it and think it through again at full price. In amorph the body is code, and the model is an organ the body calls.

When a call produces a method that passes its check, amorph keeps the method in its body *with that check attached*. When the next stimulus arrives, a reflex replays the methods the body already has against the new check. If one passes, the answer lands at no inference cost. The model is called only when nothing the body knows still works.

We ran two real-world planning jobs, a florist's van and a courier, for 20 mornings each (the courier with two seeds). amorph was **2-10× cheaper than Claude Code** on the same tasks, with the same model and the same checker, and every route was valid.

On coding and planning tasks, where nothing repeats, it costs about **half as much as Claude Code** at an equal or better pass rate.

We also bolted the same reflex onto Claude Code as a 14-line shell wrapper, and it did as well. So the saving comes from the idea of keeping each method as memory that carries its own check, and any agent can use it. In amorph the reflex is built in, as six lines of the body's own code that it can read, test and rewrite.

<br>

<p align="center">
  <a href="#the-idea">The idea</a> ·
  <a href="#anatomy">Anatomy</a> ·
  <a href="#results">Results</a> ·
  <a href="#fairness-control-the-same-reflex-on-claude-code">Fairness</a> ·
  <a href="#time-and-tokens">Time and tokens</a> ·
  <a href="#what-has-not-worked">What has not worked</a> ·
  <a href="#reproduce">Reproduce</a>
</p>

<br>

## The idea

A model call is expensive, slow and different every time. A script that passed a check is cheap, fast and the same every time. Much of what an agent is asked on a Tuesday, it was asked on Monday in a slightly different shape.

amorph keeps what it learns in its body, as code:

- Memory is code with a contract. Everything amorph knows is a unit, `(u name contract impl)`. The contract says how far to trust it:
  - `true` marks a free-text note, like a markdown memory;
  - an `sh` check or a Lean proposition marks a *proven* method.
- A proven method can be replayed without asking. Replaying costs a shell run, not tokens. If the world has changed, the check says so, so a memory with its check attached cannot silently go stale.
- The model is a device. `(think path model prompt)` is just another call in the body's language. A **binder** is a body unit that can answer a `think` in the model's place. When one fits, thought is skipped.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="doc/fig/idea.dark.svg">
    <img src="doc/fig/idea.svg" width="820" alt="Schematic: a stimulus and its checker arrive. The reflex replays the latest methods that passed against the new check. If one passes, the answer lands with no model call. If all fail, the model is called; the new method lands only if its check passes, and it is kept as memory for the reflex next time.">
  </picture>
</p>
<p align="center"><sub>The reflex. Thought is spent only on learning, on outgrowing an old method, or on a change in the rules.</sub></p>

<br>

## Anatomy

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="doc/fig/arch.dark.svg">
    <img src="doc/fig/arch.svg" width="860" alt="Architecture: the world posts a want into the body, a tree of units (want, bind, sense, tick, view, find and links, op, etc/law, proc/ledger, var/log, dev/think, etc/sys). The body thinks through the model device, whose reply is a term the kernel runs. The kernel evaluates, lands changes whole or not at all, checks contracts, keeps the ledger and runs flights in parallel.">
  </picture>
</p>

Three layers, each with one job:
- **The body** is everything the organism knows and does: units in one git tree.
- **The kernel** is the brain stem. It is the only code that touches the tree, the ledger and the outside world.
- **The model** is a device. It is shown the body in the body's own language, and it answers in that language.

### 1 · A POSIX-style body

The body is laid out like a Unix root, with senses, laws, prices, the ledger and the model itself as paths in one tree:
- a thought reads any of them with `(at "path")`;
- it changes them with `swap`.

A path is a name, the hash of a unit's content is its address, and git keeps the tree.

```text
body/
├── tick.am            the heartbeat: from the body's state, which paths to keep in flight     ~ /sbin/init
├── view.am            renders what thought is shown: last records, senses, a hole             ~ the shell prompt
├── dev/think.am       (think path model term): the model, as a device                         ~ /dev
├── etc/sys            the language, 26 terms, sent as the system field                        ~ /etc
├── etc/law/view.am    a law: view must keep showing the last outcome                          ~ /etc, root-owned
├── proc/ledger.am     energy, spent, clock, calls, paid wants (a read-only mirror)            ~ /proc
├── proc/price/        sonnet.am, haiku.am, opus.am, sh.am, node.am: what each act costs       ~ /proc
├── var/log/main       one record per reply: said, took (landed | bounced why), value, effect  ~ /var/log
├── want/              open and paid tasks: (u want/N7 (sh check task) impl)                   ~ a spool
├── bind/again.am      a reflex: answers a think in place of the model
├── sense/             slots whose code view runs on every call                                ~ /sys
└── lib/lean/          Lean sources that contracts may cite                                    ~ /usr/lib
```

One primitive changes code. `(swap name was contract impl)` replaces the unit `name` only if it is still the version at address `was`. This is compare-and-swap, so concurrent thoughts cannot clobber each other. There is no `put`, no patch and no apply step.

### 2 · Biological roles

Each organ is the smallest piece of code that does the job. Every row below is a file or a kernel rule, and the runs measure what it does.

| organ | in amorph | what it does |
|---|---|---|
| brain stem | `body/kernel.ts` | Keeps the body alive: evaluates, lands, prices. Knows nothing of the task. |
| heartbeat | `tick` | Each beat names the paths to keep in flight. A path it stops naming is cut. |
| metabolism | `proc/ledger` | One currency, micro-dollars. Thought, evaluated nodes and `sh` runs debit it; food credits it. |
| hunger | `want/` | A contract with a hole. An impl that makes the contract hold is food. |
| starvation | energy 0 | No path opens. In the seasons world, 2 of 3 bodies without a reflex starved. |
| senses | `sense/` | Code that `view` runs every call: what the body chooses to see of itself. |
| cortex | `dev/think` | The model: slow and dear, consulted when nothing faster fits. |
| reflex | `bind/again` | Answers a stimulus with no thought: it replays a proven method and keeps it if the check passes. |
| memory | every unit | A trust gradient from free-text note to proven method. Links are computed, never stored. |
| immune system | `etc/law`, contracts | A change that breaks a law, or its own contract, is refused whole. |
| sleep | a `dream` path | Consolidation off the critical path. Tried: it wrote no reflex unaided ([below](#what-has-not-worked)). |

### 3 · The life of a want

A task arrives as a want: a unit whose impl is a hole, `(_)`. Filling the hole with an impl whose contract holds pays energy. One morning, end to end:

```mermaid
sequenceDiagram
  autonumber
  participant W as World
  participant T as Body (tick)
  participant R as Reflex (bind/again)
  participant K as Kernel
  participant M as Model (dev/think)
  W->>K: want/N7 posted, its impl a hole
  K->>T: a beat, the body as it stands
  T->>R: an open hole, fly the reflex first
  R->>K: trial runs of the latest paid impls against today's check, raced, in a throwaway copy
  alt a remembered method passes
    R->>K: swap want/N7 to that impl
    K->>K: compare-and-swap, the contract re-check is the kept trial
    K-->>W: route valid, want paid, no model call
  else none passes (learning, outgrown, or the rules changed)
    R-->>T: empty list, no answer
    T->>M: think main sonnet view
    M->>K: sh cat check.py, to look
    K-->>M: the value, shown on the next call
    M->>K: swap want/N7 to a new planner script
    K->>K: lands whole if the contract holds, else bounces with the reason in var/log
    K-->>W: route valid, want paid, thought debited
  end
```

The fast path costs a shell run and the slow path a model call. Both land through the same kernel check, so a reflex cannot pass off a stale answer.

### 4 · Think: what the model sees and says

The model is never told about verification, landing or the ledger. Its system prompt is the body's language (`etc/sys`), its prompt is whatever `view` renders, and it answers with terms the kernel runs. The excerpts below are Rosa's Flowers, day 11, from [`lab/bench/runs/rosa/R-1/N11.io.jsonl`](lab/bench/runs/rosa/R-1/N11.io.jsonl), abridged.

The language, as the system field carries it (`body/etc/sys`):

```lisp
'(u name contract impl)
'((at "name") (at "dir/") (at "") (at #address) -> term)
'((eval term) -> value)
'((swap name was contract impl) (swap name was impl) (swap name was) -> step)
'((think path binder code) -> step)
'((sh command) -> (code output))
'((u name (sh check task) script) -> holds when script, then check, exit 0 in the work tree)
'(((read source) -> term) ((show value) -> source) (fn let if par race list cons head slice len split str = < + - * quote))
```

What `view` showed. The reflex had just replayed yesterday's planner, and the new checker refused it:

```lisp
(past 6 '(at "var/log/main"))
((said "(sh \"cat solve.py | head -50; python3 check.py\")")
 (took landed) (value ((1 "... line 2: no lunch break: exactly one BREAK is needed ..."))))
(open #d6e97c74... (u want/N11 (sh "python3 check.py" "Rosa's Flowers ... News from Rosa: Sam needs
  a 30-minute lunch break, starting between 12:00 and 13:00 ...") (_)))
(memory: every unit is memory ... (find "words") ... (links "name"))
(_)
```

The model looked first, then acted:

```lisp
(sh "ls; cat check.py; head -c 600 manifest.json; cat solve.py | head -40")

(swap "want/N11" #d6e97c7485a5430f91ae6d0cd3f8a130729b54ed "python3 - <<'E'
import json,sys
m=json.load(open('manifest.json'))
...   depth-first over stops, tightest window first, one BREAK starting 12:00-13:00, km cap
E")
```

The swap landed because the address still stood and the contract held. From day 12 on, the reflex replayed this new planner, and the model was not called again.

### 5 · The reflex unit

`bind/again` is a unit like any other, so the body that holds it can read, test and rewrite it. It takes the two latest paid impls from the ledger and tries each against the new want's check in a throwaway copy of the work tree. The first that passes becomes a `swap`; if none passes, it returns `()` and the tick thinks.

```lisp
; bind/again: what paid last, tried on this want. The newer of the two latest paid impls that passes the want's
; check in a throwaway copy of the work tree is the swap; none is ().
(u bind/again true
  (fn (w) (let (impl (op/last (fn (i) (= (head (sh (str "{\n" i "\n} && " (op/nth (op/nth (at w) 2) 1)))) 0))
                              (op/map (fn (p) (op/nth (at (str "want/" p)) 3)) (slice (op/key 'paid proc/ledger) -2))))
    (if impl (swap w (hash w) impl) (list)))))
```

This distilled form is in [`lab/bench/arm-r-golden/`](lab/bench/arm-r-golden/); the benchmark arm ran an equivalent one-line unit, `lab/bench/arm-r/bind/again.am`.

### 6 · Memory

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="doc/fig/memory.dark.svg">
    <img src="doc/fig/memory.svg" width="860" alt="Memory as a gradient of trust: a note (contract true), a claim (a term), a method (an sh check), a proof (Lean). Below, a graph of units linked by the names they cite, computed at read time.">
  </picture>
</p>

There is no separate notes store. Every unit is memory, and its contract places it on a gradient of trust:
- a free-text unit is shown and searched like a markdown note, never replayed;
- a proven unit is replayed as a reflex, and refused if it is stale.

Three body units turn this into a searchable, linked knowledge base:

| word | what it does | how |
|---|---|---|
| `find` | free-text search over every unit | `(find "lunch break")` returns each unit whose text has every word, with a snippet |
| `links` | the deep links of a unit, both ways | `(links "want/N11")` gives `(mentions ...)` and `(mentioned-by ...)` from whole-word name citations, computed at read time, never stored, so a link cannot rot |
| `op/` | contracts composed from proven parts | `op/all`, `op/any`, `op/not`, `op/among`, `op/has`, `op/cites`, `op/holds` ... each carries its own contract; `op/holds` lifts "this unit stands under its contract now" into a claim another contract can use |

```lisp
; op/among: whether a list holds an item.
(u op/among (= (list (op/among 2 '(1 2)) (op/among 3 '(1 2))) '(true false))
  (fn (x l) (op/any (fn (y) (= x y)) l)))
```

Because links and contracts are computed from the sources, a new memory is linked as soon as it names something, and maintained as long as it stands. Spec: [`doc/memory.md`](doc/memory.md).

### 7 · Parallelism: race and par

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="doc/fig/pulse.dark.svg">
    <img src="doc/fig/pulse.svg" width="860" alt="Parallelism. Left, schematic lanes for day 4: serial tries three methods one after another (6.4 s); par runs all and waits for the slowest (5.4 s); race lands the first passing method and cuts the rest (2.3 s); hedge races the reflex against a thought and cuts the thought (2.5 s). Right, measured five-day totals: 45.2, 45.1, 39.0 and 31.0 seconds.">
  </picture>
</p>

In amorph several things fly, one lands, and the rest are cut. A flight only looks, and a landing is a checked compare-and-swap, one at a time. Three kernel rules do the rest:

1. **`race` is a special form.** `(race e1 e2 ...)` starts every branch. The first value that is not `false` wins, and the rest are cut: evaluation stops, and a running `sh` gets TERM, then KILL, as a process group. A race over a list needs no second form, because the recursion is itself a branch:
   ```lisp
   (fn (self ps) (if (= (len ps) 0) false (race (try (head ps)) (self self (slice ps 1)))))
   ```
2. **A trial is a rumour, a landing is the proof.** `sh` results are kept under (work-tree commit, script), so two requests for one script on one commit are one run. Trials may be speculative and shared at no cost. A binder flies from launch, beside thought. At landing, the kernel compares the binder's trace with the tree that stands; if the tree moved, the binder flies again.
3. **Tick names the living.** A flight that tick launched and no longer names is cut. So racing a reflex against a thought takes no kernel notion: the body names both, and once the want is paid, tick names neither, and the loser is cut.

`par` is the other form: every argument at once, every value kept. Measured on the five-day pulse world: serial 45.2 s, `par` 45.1 s, `race` 39.0 s, and a hedge (reflex raced against a thought) 31.0 s. On day 4 alone, `race` took 2.3 s against 6.4 s serial. Spec: [`doc/pulse.md`](doc/pulse.md). Data: [`lab/pulse/results/`](lab/pulse/results/).

### 8 · The kernel

`body/kernel.ts` is about 1,100 lines of TypeScript with no dependencies, run on Node 22.18 or later. It has five jobs, none of them specific to a task:

| job | rule |
|---|---|
| **evaluate** | the term language: 26 terms (`fn let if par race list cons head slice len split str = < + - * quote` plus `u at eval swap think sh read show`) |
| **land** | a reply lands if and only if every contract standing in the tree it makes holds: all of it or none |
| **check** | `sh` contracts run the impl, then the check, in a throwaway copy of the work tree; Lean contracts go to Lean |
| **price** | every thought (list price per token), node (0.001 µ$) and `sh` run (50 µ$) debits one ledger; only a paid want credits it |
| **trace** | every model call goes to the trace file with its prompt, reply and cost, and every step to `var/log` |

<br>

## Results

Every arm ran the same tasks with the same model (Sonnet) at the same effort (medium), against the same checker. Costs are as each arm's API usage reported them, and every run is committed.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="doc/fig/summary.dark.svg">
    <img src="doc/fig/summary.svg" width="820" alt="Total API cost per run on every benchmark. On the repeated planning jobs, the reflex arms are far below Claude Code and amorph without the reflex. On coding and blocksworld, amorph costs about half of Claude Code and a third of a plain tool loop.">
  </picture>
</p>
<p align="center"><sub>Every benchmark on one dollar axis. Labels: total cost, then checks passed.</sub></p>

### Rosa's Flowers: twenty mornings in Manhattan

Rosa's Flowers is a flower shop on Bleecker Street. Every morning a new manifest of orders arrives, for example "Omar, Hudson Yards, a wedding buttonhole set, 08:03 to 09:03". The stops are 73 real Manhattan places, from Battery Park to 103rd Street.

They sit on the street grid, turned 29°, so a leg is the blocks you drive, at 4 minutes a km. The van must reach every customer inside their window and stay under a mileage cap, and the business grows from 12 orders on day 1 to 63 on day 20.

On day 11 the rules change. Sam, the driver, now takes a 30-minute lunch break that must start between 12:00 and 13:00, and that morning's checker starts enforcing it.

The tasks are made by [`lab/bench/rosa.py`](lab/bench/rosa.py). Customers and orders are invented.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="doc/fig/rosa.dark.svg">
    <img src="doc/fig/rosa.svg" width="820" alt="Rosa's Flowers: cumulative API cost of planning a delivery van's route over 20 mornings. amorph with its reflex steps up on days 1, 5 and 11 and is flat in between; Claude Code and amorph without the reflex climb every morning.">
  </picture>
</p>

| arm | routes valid | model calls | 20 mornings | mornings 2-20 | wall time | tokens in / out |
|---|--:|--:|--:|--:|--:|--:|
| **amorph + reflex** | **20 / 20** | **17** | **$0.327** | **$0.161** | **262 s** | **77.6k / 17.2k** |
| Claude Code (`claude -p`) | 20 / 20 | 74 turns | $0.691 | $0.665 | 419 s | 179.1k / 25.3k |
| amorph, no reflex | 20 / 20 | 44 | $0.911 | $0.878 | 428 s | 248.5k / 41.4k |
| *control:* Claude Code + the same reflex | 20 / 20 | 11 turns | $0.106 | $0.076 | 196 s | 28.7k / 3.5k |

amorph's whole cost fell on three mornings:

- **Day 1, $0.166: it learns.** It read the manifest and the checker, and wrote a general route planner as its fill.
- **Day 5, $0.108: it relearns.** With 24 orders the day-1 planner ran past the 120 s limit, so the reflex rejected it, and thought wrote a faster one.
- **Day 11, $0.053: it adapts.** The reflex replayed yesterday's planner, and the new checker refused it. Two thoughts added the break, and the reflex resumed.

Claude Code paid every morning, about $0.035 a day. Once the job was learned, amorph was 4.1× cheaper; over all twenty mornings, 2.1×.

<p align="center">
  <img src="doc/fig/trace-rosa.png" width="820" alt="Trace page for Rosa's Flowers: amorph's lane is mostly $0 'bound' steps, while Claude Code's lane pays three or four turns every morning.">
</p>
<p align="center"><sub>The trace, <a href="lab/bench/traces/rosa.html"><code>lab/bench/traces/rosa.html</code></a>: amorph's lane is a column of $0 "bound" steps. Data: <code>lab/bench/runs/rosa/</code>.</sub></p>

### A courier's day: twenty mornings, two seeds

The courier job has the same shape with a plainer setting: 12 to 63 stops with delivery windows, street distances, a km cap, and from day 11 a lunch break ([`lab/bench/courier.py`](lab/bench/courier.py)). Every arm saw the same task text: "this is the daily job: a new manifest.json arrives every morning".

| arm | seed | routes valid | model calls | mornings free | API cost | wall time |
|---|--:|--:|--:|--:|--:|--:|
| **amorph + reflex** | 1 | **20 / 20** | **4** | **19** | **$0.060** | **77 s** |
| Claude Code | 1 | 20 / 20 | 67 turns | 0 | $0.626 | 521 s |
| amorph, no reflex | 1 | 20 / 20 | 30 | 0 | $0.622 | 389 s |
| **amorph + reflex** | 2 | **20 / 20** | **15** | **17** | **$0.218** | **346 s** |
| Claude Code | 2 | 19 / 20 * | 97 turns | 0 | $0.664 | 1,875 s |

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="doc/fig/courier.dark.svg">
    <img src="doc/fig/courier.svg" width="820" alt="Courier, seed 1: amorph with the reflex stays flat near $0.06, while Claude Code and amorph without the reflex climb past $0.60.">
  </picture>
</p>
<p align="center"><sub>Seed 1: amorph learns on day 1, and the reflex plans the other 19 mornings, 10.4× cheaper than Claude Code.</sub></p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="doc/fig/courier-2.dark.svg">
    <img src="doc/fig/courier-2.svg" width="820" alt="Courier, seed 2: amorph with the reflex steps up on days 1, 7 and 11 and is flat in between; Claude Code climbs every morning.">
  </picture>
</p>
<p align="center"><sub>Seed 2, a replication. The day-1 planner got too slow on day 7 and was relearned, and day 11 brought the new rule: the same learn, outgrow and adapt cycle as Rosa's.</sub></p>

\* Day 15 of Claude Code's seed-2 run failed on an API safeguard error (a false positive, flagged as a request for the model's reasoning, after 2 turns and 4 s), not on a wrong route. Rerun alone, it passed in 3 turns for $0.025 (`lab/bench/runs/courier/V-2-D15-rerun/`). On seed 2 amorph was 3.0× cheaper and 5.4× faster than Claude Code.

On seed 1 the lunch-break rule was readable in `check.py` from day 1, so day 1's planner already covered it. That run does not test adapting to a changed rule. On seed 2, and in Rosa's Flowers, the checker changes on day 11.

### One-off tasks: coding and planning

On one-off tasks there is nothing for a reflex to replay, so this measures the body itself: one thought per task, answered as a `swap` whose check the kernel runs at landing.

| benchmark | arm | hidden tests passed | cost per run |
|---|---|--:|--:|
| C3: 12 Python tasks, seeds 3-5 | **amorph** | **11, 12, 11 of 12** | **$0.099-0.125** |
| | Claude Code | 11, 11, 11 | $0.204-0.221 |
| | plain tool loop | 10, 11, 9 | $0.301-0.415 |
| | amorph + reflex (seed 3) | 11 | $0.149 |
| C4: blocksworld, 4-10 blocks | **amorph** | **5 of 5** | **$0.033** (5 thoughts) |
| | Claude Code | 5 of 5 | $0.054 (10 turns) |
| | plain tool loop | 5 of 5 | $0.152 (16 turns) |

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="doc/fig/bench.dark.svg">
    <img src="doc/fig/bench.svg" width="760" alt="Total API cost per run: amorph, Claude Code and a plain tool loop, on 12 coding tasks over 3 seeds and on 5 blocksworld planning instances.">
  </picture>
</p>

C3 is 4 single tasks and 8 converters in one family. Where nothing repeats, the reflex finds nothing to replay. On C3 it cost a little more than the plain body ($0.149 against $0.099-0.125), still under Claude Code.

### Seasons: repeats under scarcity

The seasons world posts 8 rounds of number wants as Lean contracts. Rounds 5-8 are repeats, and thought is priced at 20× its cost.
- With a binder, all three seeds emptied the field: 47 of 47 paid, no thoughts in rounds 5-8, and energy grew to 1.6-1.9M.
- Without one, two of three seeds starved.
- A planted perturbation was caught: `fibAt_4` has fibAt's type but asks for the Lucas numbers. Lean refused the binder's stale answer, and thought got that want.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="doc/fig/seasons.dark.svg">
    <img src="doc/fig/seasons.svg" width="760" alt="Energy at the end of each round, with thought priced 20x: three amorph bodies with a binder rise; three without fall, and two starve.">
  </picture>
</p>

<br>

## Fairness control: the same reflex on Claude Code

To find out whether the saving comes from amorph or from the reflex, we bolted the reflex onto Claude Code, which was otherwise unchanged (arm W in [`lab/bench/run.sh`](lab/bench/run.sh)). Each morning, a shell wrapper first replays the two latest `solve.sh` scripts Claude Code left behind against the new `check.py`. It calls Claude Code only if both fail. The tasks, model, effort and token formula are the same as for every other arm.

It paid on the same three mornings as amorph (day 1 learn, day 5 too slow, day 11 new rule) and was free on the other 17. All twenty mornings cost **$0.106, 6.5× cheaper than plain Claude Code**. That is also cheaper than amorph's $0.327, because Claude Code's day-1 learning cost less than amorph's.

Most of the saving, then, comes from the idea: keep each method that worked as memory with its own check, replay it on the next stimulus, and keep the answer only if the check passes. Any agent can do this.

What amorph adds is doing it by default. The reflex is a unit of its own body, next to the memory it replays, and the body can read, test and rewrite it. The kernel prices thoughts and checks in one ledger, and nobody has to write a wrapper.

The claim the data support is therefore narrower than "amorph beats Claude Code": agents that keep checked methods beat agents that don't, by 2-10× on repeated work.

<br>

## Time and tokens

Tokens are counted with one formula for every arm: uncached input + 1.25 × cache writes + 0.1 × cache reads, with output as reported ([`lab/bench/tokens.mjs`](lab/bench/tokens.mjs)). amorph's counts come from its ledger; Claude Code's come from its result events.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="doc/fig/tokens.dark.svg">
    <img src="doc/fig/tokens.svg" width="820" alt="Tokens in and out per arm over twenty mornings, for Rosa's Flowers and the courier. The reflex arms spend a fraction of the others.">
  </picture>
</p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="doc/fig/rosa-time.dark.svg">
    <img src="doc/fig/rosa-time.svg" width="820" alt="Rosa's Flowers: cumulative wall time over 20 mornings, per arm.">
  </picture>
</p>
<p align="center"><sub>Wall time from manifest posted to checked route: model time plus checks and replays. A replayed planner takes seconds; a learning morning takes minutes.</sub></p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="doc/fig/courier-time.dark.svg">
    <img src="doc/fig/courier-time.svg" width="820" alt="Courier, seed 1: cumulative wall time over 20 mornings, per arm.">
  </picture>
</p>

### Every step is traced

`node lab/bench/trace.mjs -o out.html <run dirs>` renders arms side by side as one offline HTML page:
- each step is a node with what the model was shown, what it said, the cost and the running total;
- work-tree patches are rendered like GitHub diffs;
- the body's changes to its own units get a **self** badge and a unit-by-unit diff.

<p align="center">
  <img src="doc/fig/trace.png" width="820" alt="The trace page: one lane per arm and one node per step, with cost and the body's own changes marked.">
</p>
<p align="center"><sub>Traces: <a href="lab/bench/traces/rosa.html">Rosa's Flowers</a> · <a href="lab/bench/traces/courier.html">courier</a> · <a href="lab/bench/traces/blocksworld-c4.html">blocksworld</a> · <a href="lab/bench/traces/habit.html">habit</a></sub></p>

<br>

## What has not worked

- Consolidation does not emerge unaided. Seeded reflexes work, but no Sonnet body has written its own reflex when each repeat is cheap to solve by hand.
  - An asynchronous "dream" after each payment wrote no binder in 24 dreams.
  - An innate, verifiable "habit" want was read, then ignored: the model hand-solved the next instance anyway (25 thoughts against 5, nothing bound).

  So far it looks as if a reflex pays only when a repeat is dear.
- A reply in the wrong dialect bounces. On day 1 of Rosa's Flowers, one reply came back in tool-call tags instead of amorph's own terms and was refused. The plain tool loop already translates these; the kernel does not yet.
- The samples are small. Rosa's Flowers is one seed and the courier two; C3 has three seeds and C4 one. Every number here comes from a single run, reported as it came out. Failed and superseded runs are kept beside them in `lab/bench/runs/`.
- In the earlier `organism/` generation, a grown library did not help on held-out tasks the model could already write. That record is in [`doc/history.md`](doc/history.md).

<br>

## Reproduce

Requirements:
- Node 22.18 or later;
- for real runs, an Anthropic API key in a file;
- for the Claude Code arms, the `claude` CLI.

```bash
GOLDEN=body sh tests/golden.sh
```

```bash
python3 lab/bench/rosa.py
```

```bash
BENCH_GO=1 AMORPH_KEY_FILE=/path/to/key BENCH_OUT=/tmp/rosa sh lab/bench/run.sh R 1 N1 N2 N3 N4 N5 N6 N7 N8 N9 N10 N11 N12 N13 N14 N15 N16 N17 N18 N19 N20
```

```bash
node doc/figs-all.mjs
```

What each command does:
1. Runs the body's own checks, in about 15 s, at $0.
2. Generates Rosa's twenty mornings.
3. Runs amorph with the reflex for real, for about $0.33. Swap `R` for `V` (Claude Code), `W` (Claude Code + reflex) or `A` (amorph without the reflex). With `BENCH_STANDIN=1` in place of `BENCH_GO=1`, every model call is answered with a reference solution, at $0.
4. Redraws every figure here from the committed results, in light and dark.

<br>

## Layout

| path | what |
|---|---|
| `body/` | the organism: kernel, term language, units |
| `lab/bench/` | the benchmark harness (`run.sh`, the arms, task generators, `trace.mjs`, `tokens.mjs`); curated runs in `runs/`, traces in `traces/` |
| `lab/pulse/`, `lab/life/` | concurrency measurements; the seasons world |
| `lab/JOURNAL.md` | the lab notebook, experiments E1-E20, negative results included |
| `doc/` | design specs, figures and the scripts that draw them |
| `organism/` | the previous generation, a Lean-checked world ([`doc/history.md`](doc/history.md)) |

<br>

<p align="center">
  <a href="lab/JOURNAL.md">Journal</a> ·
  <a href="doc/memory.md">Memory</a> ·
  <a href="doc/pulse.md">Pulse</a> ·
  <a href="doc/binding.md">Binding</a> ·
  <a href="doc/tools.md">Tools</a> ·
  <a href="doc/history.md">Full record</a> ·
  <a href="https://drksci.com/amorph">drksci.com/amorph</a>
</p>

## Support

amorph's whole twenty-morning florist run cost $0.327 in API calls, so a beer goes a long way here. The next goal is more seeds for Rosa's Flowers and the courier, and a race between the reflex and a thought on a real model. Shout one and it turns into tokens.

<p><a href="https://ko-fi.com/Z6F22BJVPR"><picture><source media="(prefers-color-scheme: dark)" srcset="https://drksci.com/badge/shout-a-beer-dark.svg"><img src="https://drksci.com/badge/shout-a-beer.svg" alt="Shout a beer on Ko-fi" height="20"></picture></a></p>
