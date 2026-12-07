# Pulse: how the body does several things at once

Built in part (marked **built** / **not built**). Read against `body/kernel.ts` (`run`, `shRun`, `think`, `loop`), `doc/binding.md`,
`doc/tools.md`, JOURNAL E17 and E18. **Q** marks an open question, not a decision.

## The idea

There is one concurrent act, and it is the one the body already had: **several things fly, one lands.** A flight looks and never
writes; a landing is compare-and-swap, checked, whole or not at all, one at a time. Whatever flew beside the winner has lost its
reason, and is **cut**. This happens at two scales with the same three words, and nothing else is added:

| | inside a term | between paths |
|---|---|---|
| fly | `(race e1 e2 ...)`: the branches start together | `tick` names several `think` steps; each is a flight |
| land | the first value that is not `false` is the race's | the first reply whose swap still fits lands and is paid |
| cut | the other branches stop; their `sh` runs are killed | a flight `tick` no longer names is killed |

`par` (all, in order) is the other form: use it when every value is wanted. `race` is for candidates any of which will do.

## The three rules (kernel)

1. **race** (**built**). `(race e ...)` is a special form. A branch that is `false`, or fails, has lost; when all have lost the
   race is `false`. At the first winner the rest are cut: evaluation stops at its next application, a running `sh` gets TERM
   then KILL as a process group, and nothing of it is kept. Branches only look (`sh` works in a throwaway copy), so a cut leaves
   no mark. A race over a list needs no second form: `(fn (self ps) (if (= (len ps) 0) false (race (try (head ps)) (self self (slice ps 1)))))`
   starts every `try` at once, because the recursion is itself a branch. A cut reaches into nested races.
2. **A trial is a rumour, a landing is the proof** (**built**). `sh` results are kept under (work-tree commit, script), and two
   requests for one script on one commit while the first is running are one run. So trials may be speculative, repeated and
   shared at no cost. A binder now flies from launch, beside thoughts and other binders, instead of being evaluated when its
   arrival is taken. When its turn to land comes, the kernel compares its trace (every path it read, with the address it saw)
   with the tree that stands: if it holds, the reply lands as it is; if not, the binder flies again there, alone, and its trials
   are warm unless the work tree itself moved. Landing re-checks the contract as always; if the binder's trial script is exactly
   the contract's (`impl "\n" check`), that check is the kept trial and costs nothing. `verify` trials and landings take turns
   on one queue, so no trial meets a landing half made. Atomicity is unchanged: nothing lands except through `land()`.
3. **Tick names the living** (**built**). `tick` was already the function from the body's state to the paths to keep in flight.
   Now it is read both ways: a flight that tick launched and no longer names is cut. A flight a reply launched is the reply's
   affair and lands. A tick that fails cuts nothing. So racing, hedging and giving up are not kernel notions: the body races a
   reflex against a thought by naming both, and the loser is cut because, once the want is paid, tick names neither.
   Consolidation off the critical path is the same rule: `dream` is a path tick keeps naming whatever else lands (E16).

## What it costs (ledger)

- A cut `sh` is a `cut` row: the seconds it ran at `proc/price/sh`. It is not hunger: a loser beside a winner is not a failure.
  A trial that ran to its end and failed is an `sh` row and is hunger, as before; so the width of a race is bounded by hunger
  when nothing fits, and by nothing when something does. How many candidates to race is the body's choice.
- A cut thought is a `cut` row under its path: its input (system prompt and prompt, in tokens, at the model's price), which is
  what it had surely cost when it was killed. It counts toward `spent`, not toward calls or hunger. It is not kept, so it is
  never replayed. **Q** The real bill of a killed call is input plus the output produced so far; the device could report it.
- Every row carries its path, so `net` in `proc/ledger` already says what racing earned and wasted: a reflex path's net rises
  by the pays it won, `main`'s falls by the thoughts that were cut. Perception needs nothing new: the mirror is in view of any
  unit that reads it. **Q** A cut flight leaves no record in `var/log/<path>`; one line `(took cut)` would let a thought see that
  it was beaten, and by whom.

## What the body decides

- **Whether to race a thought against a reflex.** `lab/pulse/arm/tick.am` hedges: it names `main` beside the binder only when
  the last pay was not earned by a binder (read from `net`). After a thought paid, the next morning is a race; if the reflex
  wins it, the thought is cut and the mornings after run on the reflex alone. A regime change therefore costs one serial wait
  (the reflex fails, then the thought) and at most one cut thought (the first morning the reflex works again). This is a rule
  of thumb the body can rewrite; the facts it needs are in the ledger.
- **How wide a race is**, and in what order candidates are listed (the first listed wins a tie on replay, see below).
- **What flies off the critical path** (dream, a cheap model on a read-only path), and when a path is no longer worth naming.

**Q** *Time has no price.* A race buys seconds with energy, and today seconds are free, so in pure energy a race never pays and
the hedge above is an instinct, not a calculation. The missing price is a metabolic one: `proc/price/pulse`, energy per second
while a want is open, entered as a `pulse` row at each arrival. Then the body can compute the hedge: race when
(pulse × seconds the reflex is expected to waste) exceeds (chance the reflex wins × the thought's input cost). At 0 nothing
changes. Not built: it makes every run's ledger depend on the clock, which replay must then carry.

## Not built, and how it would fit

- **A reply as a stream.** A thought's reply is acted on when complete. With the device streaming, each top-level form that
  closes would be an arrival of its own on the same path: the first swap lands while the model is still writing the next, and
  if it pays the want, tick stops naming the path and the rest of the reply is cut unpaid-for. A reply that must land whole is
  written as one `(list ...)`, which is already what "whole or not at all" means.
- **One run per pay.** A fill is run by the trial, by the landing's check (free when the scripts match) and again to move the
  work tree. Keeping the passing trial's tree under (commit, script) would make the last one free; the impl-then-check script
  would have to be split so the check's droppings are not committed. In `lab/pulse` this is the floor that remains (d1: 3 s of
  thought, then 4 s + 4 s for one 4 s method).
- **Parallel wants.** Tick may name one path per open want and they now truly fly together. But `sh` wants on one work tree are
  a chain: each landing moves the commit, which voids the trials of the others (rule 2 flies them again, correctly and
  serially). Independent wants need independent trees, or a contract that says which files it reads. **Q**
- **Replay.** `AMORPH_REPLAY` keeps the order of arrivals. A race whose branches can both win is decided by time when live and
  by listing order when the trials are warm; a cut thought has no kept reply. Keeping each binder reply under its arrival, and
  cut rows in the arrival log, would close both. **Q**

## Measured (`lab/pulse/run.sh`, no model; JOURNAL E18)

Five mornings, one want each; a thought is a 3 s stand-in; methods take 1 to 4 s and fit some mornings only. Seconds per morning:

| arm | d1 | d2 | d3 | d4 | d5 | total | thoughts | cut |
|---|---|---|---|---|---|---|---|---|
| `again`, E17 kernel (two latest, in turn) | 11.5 | 9.5 | 14.5 | 6.4 | 3.3 | 45.2 | 3 | 0 |
| `par`, par kernel (two latest, all awaited) | 11.5 | 9.5 | 13.4 | 5.4 | 5.3 | 45.1 | 3 | 0 |
| `race` (every method, first to pass) | 11.5 | 9.5 | 13.4 | 2.3 | 2.3 | 39.0 | 3 | 0 |
| `hedge` (race, and tick races the thought) | 11.4 | 5.4 | 9.4 | 2.5 | 2.3 | 31.0 | 3 | 1 |

On d4 the right method is neither the newest nor the fastest to fail: 6.4 s in turn, 5.4 s with `par`, 2.3 s raced (1 s trial,
the landing's check free, 1 s to move the tree), with the two slower methods cut after 1 s each. On d2 and d3 the reflex cannot
fit; the hedge saves its whole wait. The price of the hedge is one cut thought on d4 (1610 micro-dollars of input against
4408 for the three thoughts that landed).
