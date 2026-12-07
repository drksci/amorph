# Binding: how a stimulus stops costing thought

A design, not built. Read against `body/kernel.ts` `loop()`, `tick.am`, `view.am`, `etc/sys`, JOURNAL E12.
It reshapes what exists instead of adding to it. **Q** marks an open question, not a decision.

## The idea

A stimulus is a contract with a hole (a want). Whatever fills the hole so the contract holds has bound to it.
Today only inference binds, and the E12 reflex is a second, separate way in. The design removes the
difference: **a binder is anything that turns a stimulus into code, and inference is one of them.** The
model is already a device that answers `(think path model prompt)` with code. Let a body unit answer the
same step. Then a habit is a unit, thought is the binder that fits everything and costs the most, and which
one answers a stimulus is decided by tick from the record.

## Primitives

| Role | What it is |
|---|---|
| Site | The contract of an unpaid want. Coarse shape: the Lean type (text after ` : `). Fine shape: the cases. |
| Binder | A unit whose value is a function from a prompt to code, or a device model. Named in the `model` slot of `think`. |
| Attempt | One arrival on one path: the binder's code runs through `land()`. Lean verifies or it bounces. No other test of affinity exists. |
| Record | The tree (paid wants hold what bound), `var/log/<path>` (each attempt), the ledger (what each path earned and spent). |

A type match only nominates: `Nat → Nat` is the site of `square` and of `double`; the cases decide.

## One step, one loop

`(think path binder prompt)`: if `binder` names a body unit, the reply is `(show (binder prompt))`, at no
inference cost; otherwise it goes to `dev/think` as now. Everything after the reply is the same code:
read, eval, land, pay, log, touch, re-evaluate tick. The `reflex` branch in `launch` is deleted. Because
each attempt has its own path, binders are tested independently (today's joined `reflex` reply lands or
bounces as a whole, so one misfit blocks every fit), and `var/log/<path>` is that attempt's own history.

Path convention (body's, not the kernel's): `<binder>/<want>`, e.g. `reuse/r3/square`, `main`.

## Fitness without a score

Nothing is stored about a binder. Two readings of the record, both computed in tick:

- **What bound** is the tree: the yield of an impl is the number of paid wants that hold it. Among impls
  of one type, higher yield is offered first, latest pay first on a tie. A new impl from a thought enters at
  1 and overtakes only by binding more. Nothing decays or is deleted; a loser is just lower in the order.
- **What it cost** is the ledger: the net of a binder is the sum of ledger rows under its path prefix
  (pays minus thought and node charges). This needs every row to carry its path (kernel rule 2). A cheap
  route (`haiku/<want>`) and the wide thought (`main`) compete on this number like any other binder.
- **Refusal**: a binder is not offered a want it has bounced on; the bounce is in `var/log/<binder>/<want>`.

**Q** Is impl text the right identity? A recursive Lean impl may contain the want's own name. Either the
world posts name-free sites, or the binder substitutes the name.

## Failure resurfaces by itself

Tick is one rule: for each open want, launch the best binder it has not refused. Inference refuses
nothing, so it is last in every order and needs no fallback plumbing. A binder that starts failing bounces,
drops out for those wants, and they reach thought as ordinary open wants. A binder whose yield stops
arriving is overtaken the same way. For the thought to see why, the view must show the bounce: the view
becomes a function of a focus (`(view want)` shows that want and its attempt logs; `(view)` is today's),
so a thought launched for one site reads one site. Body code.

## Chains and routing

- By composition: an impl names another paid want (E12: `allReach` calling `reachable`). "Unknown
  identifier" is a missing site; when it is paid the first binder lands on a later tick.
- By steps: a landed reply may itself contain `think` steps (already true), so a binder can hand a site on:
  a thought before (nothing fits), between (a thought writes a helper, a binder fills the rest), or after.
- Routing is choosing the binder slot. Nothing in the kernel knows about routes, habits or reflexes.

## Kernel: three rules changed, none added

1. `think` accepts a body unit as binder (above). Replaces the reflex branch.
2. Every ledger row carries the path of the arrival that caused it (`pay`, `think`, `nodes`, `land`).
3. Calls count device arrivals only; hunger counts every arrival and a pay resets it. A body living on
   binders never hits the call limit; a binder that spins on bounces ends the run by hunger. That guard
   exists already and is the only one needed.

**Q** Should an attempt by a body binder cost energy beyond the node charge? Lean time is real. Start at
zero; add `proc/price/bind` only if the experiment shows shotgun attempts.
**Q** Pay is keyed by want name, so a recurring world must use new names. Keying pay by contract address
would make "same site again" and "new site" a fact of the contract, not of naming. Not needed for the test.

## Body code (the organism may rewrite all of it)

- `tick`: `(map (fn (w) (think (path b w) b (view w))) open)` with `b` the best unrefused binder of `w`.
- `bind/habit`: the one seeded binder. Given a want, returns a swap of it with the highest-yield impl among
  paid wants of its type. About three lines. Other binders (a general impl kept outside `want/`, a Haiku
  route) are the body's to write.
- `view` with a focus.

**Q** Seed `bind/habit` and the binding tick, or leave the seed tick as `(think "main" "sonnet" view)` and
see whether the body writes them? Seeding is an instinct in rewritable code; not seeding is the stronger
test of emergence. The experiment runs both.

## etc/sys (two lines shorter)

Delete the `sq/` loop line (a hand-made binder in the wrong place) and the `code/size` line. Change the
signature to `'((think path binder code) -> step)`. Nothing is added: `(at "tick")` and `(at "bind/")`
show the rest. Drop the words reflex, habit, routine from all text; there is one thing, a binder.

## Migration

1. `kernel.ts` `think()`: if `model` names a unit, evaluate it on the prompt; return `{reply, in:0, out:0, cost:0}`.
2. `kernel.ts` `launch`: delete the `reflex` filter and the `swap` skip; `turn` returns `think` steps only.
3. `kernel.ts` `record`/`enter`/ledger: add path to each row; `calls++` only when a device answered.
4. `body/view.am`: take an optional focus; show `var/log/*/<want>` for it.
5. `body/tick.am` and new `body/bind/habit.am` (arm A only).
6. `body/etc/sys`: the edits above; re-check the cached prefix still has one breakpoint.
7. `lab/life/seasons.sh`: the world below. `report.mjs`: the four measures.

## The experiment that would falsify it

World `recur`: 8 rounds of 6 wants, posted when the field is empty, under new names (`want/r3/square`).
Five repeat earlier types and functions with new cases; one is new. In round 6 one repeat keeps its type and
stem but its cases describe another function (the perturbation). Sonnet main, standard yolk, 3 seeds per
arm. Arm **A**: binding tick and `bind/habit` seeded. Arm **B**: seed tick unchanged.

Per round, from `arrivals.tsv` and the ledger: (1) thoughts and $ per want paid; (2) share of wants paid
on a non-device path; (3) attempts per want paid, bounces included; (4) for the perturbed want, arrivals
from first bounce to pay, and which binder paid it.

Expected, A: round 1 at 1 to 2 thoughts per want (E12: 15 for 13). From round 2 the repeats are paid by
`reuse` and the new want by one thought: about 0.2 thoughts per want, binder share about 5/6, $ per want
down roughly 5x and flat. Round 6: one bounce, one thought, then two impls of one type compete in rounds
7 and 8 and the cases pick. B: the same curve from the round where the body rewrites tick, if it does.

Falsified if, in A: thoughts per want has not fallen by round 3; binder share stays under half; attempts
per want grow with the number of paid wants (yield order fails, a price is needed); or the perturbed want
ends the run by hunger instead of reaching a thought. In B, no rewrite of tick in 8 rounds over 3 seeds
says the habit does not emerge unaided at this size, and the seeded form is the answer.

**Q** Sizes are guesses; the smallest version that still shows a curve is 4 rounds of 4.
