# Concepts of the organism, as the source has them

Every path is under `organism/` unless it says otherwise. Line numbers are of the files as they stand now. The one idea behind the rest: in amorph working memory, drives and memory are not a side mechanism. Each is a file in the tree (a term, a number, a list), written by a `put` that a term returns and read by another term with `text`, a free name, or `trace`. The prompt is built from those same files, so what the tree remembers and feels is what the model is shown, in the same language it must answer in. Nothing here is stored in the kernel (`kernel.ts` has no special case for `tmp/`, `greptide/`, `use.am` or the buffer; a free symbol is just the term at `name.am`, `kernel.ts:212-221`).

## 1. The turn

| step | file | what happens |
|---|---|---|
| gate | `turn.am:2` | Does nothing unless `greptide/energy` is above 0. Otherwise puts `schema` to `dev/neural.schema`, puts `prompt` to `dev/neural`, then calls `act` on what came back. |
| prompt | `prompt.am` | Concatenates the names a reply can act on, the source of the terms `attend` lets through, the laws (first line only, `:11-12`), the stdin address and size, the buffer with each term's current value (`:14-19`), open tasks, and `dev/stderr`. While a Lean task is open the prompt is `leanprompt` instead (`:2`). |
| reply | `act.am` | Decodes the reply (JSON by `schema`, or source), makes each term a fibre (`:24`). A term that lands: pushed to the buffer, its fired words strengthened, energy spent, greptides faded, learned words it called paid, tasks checked. One that bounces writes its reason to `dev/stderr` and raises frustration (`:5-8`). After the fibres: `forget` (`:28`), then `stages.txt` and `README.md` are redrawn (`:29-30`). While a Lean task is open the whole reply goes to `leanact` (`:3`). |
| landing | `kernel.ts:406-436` | A fibre is evaluated against the tree as it stood, lands one at a time, and is re-flown if something it read changed. Its trace lists every word it read (`fired`). A step that breaks a law is refused whole. |

## 2. Memory

| concept | what it is | files that are it | written by | read by, and what it shapes |
|---|---|---|---|---|
| Working memory (buffer, window) | A ring of the last `window` landed terms. Each sits at `tmp/<address of its bytecode>.am`, so terms differing only in variable names share a site. | `window.am` (7), `buffer.am` (the ring, as addresses), `tmp/*.am` | `push.am:2-9` (called from `act.am:24` on landing, and from `absorb`): puts each item, puts `false` over items pushed out, rewrites `buffer.am`. | `prompt.am:14-19` shows each buffered term with what it evaluates to now (300 chars), except a term reading `dev/stdin`, shown as `(reads dev/stdin)`. `forget` keeps any word named in the ring (`forget.am:7-8`). Laws `law/buffer-fits-window.am` and `law/buffer-items-exist.am` bound it. |
| Input (absorb) | Stdin is not shown; a reply must take it in. | `absorb.am`, `chunks.am`, `dev/stdin` | `(absorb "dev/stdin")` in a reply: pushes one term per non-empty line and empties the path (`absorb.am:2`). | Only the buffer afterwards. The prompt shows the stdin address and its length (`prompt.am:13`). |
| Learned words (long-term) | A word a reply made with `learn`: a file whose first line is `; name: learned.` | `learn.am`, `learned.am` (the list: files with that first line, `:2`), `<name>.am` | `learn.am:14` puts the file. It fails on unsound source, and refuses to grow a word that a law reads (`:8-13`). | Everything: they are ordinary terms, so they are callable by name, shown by `prompt`, read by `forget`, and drawn by `view/*`. |
| Strength | How many landed terms have fired a word. | `use.am` (a quoted list of `(word count)`), `view/strength.am` | `strengthen.am:2-9`: `act` adds 1 to every fired word (`act.am:24`), adds the nodes saved for each learned word the term called (`:25`), and `solve` adds `bonus` (3) to the words the claim read (`solve.am:10`). Never from a reply. | `attend` ranks by it. `forget` removes at 0 (`forget.am:3`). `feel` counts words at 0 for curiosity (`feel.am:8`). `view/genes` colours by it. |
| Procedural memory | The words a reply may say as an op. | `procedural.am:2-3`, `threshold.am` (3), `schema.am` | Derived: the four forms and the primitives, plus every word in `use.am` with count at least `threshold`. | `schema.am` draws the JSON schema from it, so the model cannot emit an unlearned op. `act.am:19-21` bounces an early op: "is not procedural yet: say it by name". Any word can still fire by name, which is how it first gains strength. |
| Forgetting | Removal of learned words nothing holds. | `forget.am` | `act.am:28` runs it once per reply. It puts `false` over each word that passes every test (`forget.am:16`). | See below. |

`forget.am` removes a learned word only when all hold: strength under 1 (under 2 when `greptide/fatigue` is at least 400, `:2-3`); no law of a solved task reads it (`:5-6`, found by the first line `; law: a task that was` that `solve` writes); it is not named in any buffered term (`:7-8`); it is not innate, meaning reachable from `turn.am` by `innate`/`reach` (`:10-11`); and no other word refers to it (`refs`, `:13-15`). Only `.am` learned words are touched. The structural laws read every word, so they deliberately do not count as holding one (header, `:1`).

`innate.am` is the exception list for forgetting: it follows `turn.am` through the names it uses, so the host's own reflexes can never be forgotten.

## 3. Drives

| drive | file | what it measures | written by | decay |
|---|---|---|---|---|
| energy | `greptide/energy.am` (starts 1000, cap 1000) | The only clock. A reply term costs its node count. | `spend.am:2` (floor 0) from `act.am:7,24`; `solve.am:9` and `leanact.am:49` add 100. | None; `turn.am:2` stops at 0. |
| frustration | `greptide/frustration.am` | Bounces. | `act.am:7`, `leanact.am:15` add 1 per bounce. | `feel.am:5` multiplies by `d`. |
| satisfaction | `greptide/satisfaction.am` | Tasks solved lately. | `solve.am:8`, `leanact.am:48` add 2. | `feel.am:6`. |
| fatigue | `greptide/fatigue.am` | Bytes of learned words. | `feel.am:7` draws it toward half the learned bytes. | Same pull. |
| curiosity | `greptide/curiosity.am` | Learned words with strength 0. | `feel.am:8` draws it toward that count. | Same pull. |

`felt.am:2` is the single writer: `(felt "name" (fn () level))` puts `greptide/name.am`. The level is a function run in the world earlier puts made, so several writers in one turn add up. Greptides are bounced if a reply tries to put them (`act.am:23`). The decay factor `d` is 0.875, 0.75 or 0.5 by the cost of the landed term under 20, under 100, or more (`feel.am:3`); `feel` runs once per landing (`act.am:24`). The header comments say "decays by half each turn", which is only the dearest case.

`mood.am` is the five levels as one list, in the order frustration, satisfaction, energy, fatigue, curiosity. Its only reader is `attend.am:5`. The greptides themselves are shown to the model as ordinary terms in the prompt.

**Attention** (`attend.am`) filters which terms `prompt.am:5` shows. With no task open it passes everything. With one open (`:3`) it keeps: the words the claim reads and their refs; the `k` strongest words, where `k` is 10, plus 4 if satisfaction is above 0.99, minus 4 if frustration is above 0.99, minus 4 if energy is under 500 (`:6`); `learn.am`; the greptides; and, when curiosity is above 3 and satisfaction above 0.99, the learned words at strength 0 (`:11`). `goal.am`, `look.am`, `maze.am`, `carve.am` and the others are the Lisp-era maze task's environment, not drives.

## 4. Constraints

| concept | files | how it works |
|---|---|---|
| Laws | `law/*.am` (5 files), `kernel.ts:429-437` | A term that must evaluate to true. Every step is checked and refused whole if one breaks; a step may add a law but not change or remove one (`"is fixed"`). `law/host-is-pinned.am` pins the kernel, seed and codecs by hash. `prompt.am:11-12` lists laws by first line only. |
| Tasks | `task/<name>.claim` (absent now), `solve.am`, `bonus.am` | A claim not yet true. After each landing, `solve.am:4-10` evaluates each; a true one becomes `law/<name>.am`, the task file is removed, satisfaction and energy are paid, and the words the claim read gain `bonus`. This is the whole of reinforcement. Lean claims (`.lean.claim`) are skipped (`:12`), as `leantasks.am` says. |
| Expectation | `expect.am:2` | `(expect claim effects)` runs `effects`, then evaluates `claim` in the tree they make; a false claim fails the term and nothing lands. It is a per-reply claim, where a law is a claim for every tree (README, "Two tests"). |
| Search | `kernel.ts:494-` | The `search` verb tries to solve a synthesis-shaped task without a model, and lands the result through `act` (`kernel.ts:643`). |

## 5. The Lean side

| concept | files | role |
|---|---|---|
| Lean task | `leantasks.am`, `task/<name>.lean.claim` | The claim is a Lean `#eval`, not a term. When any is open, `prompt` becomes `leanprompt` and `act` becomes `leanact`. |
| Prompt | `leanprompt.am`, `leansigs.am` | The task text, the few Lean lines a walker needs, one `def` signature per learned word with its one-line description (`leansigs.am:2-9`), and `dev/stderr`. No buffer, no terms, no greptides. |
| Check | `leanact.am`, `leancmd.am`, `leanjudge.am`, `leantop.am` | One command to `dev/lean`: learned words, the new `def`, an `#eval` of every older claim (`leanact.am:11-13`), and the task's claim. All must print true. |
| Landing | `leanact.am:43-49` | Writes `lean/Amorph/Words/<Name>.lean` (header: index and reply address), `law/<name>.lean.claim`, `lean/checked`, deletes the task, pays satisfaction and energy. |
| Words and claims | `leanwords.am`, `leanfiles.am`, `leanword.am`, `leanordered.am` | The learned library, carried ahead of every command. `dev/library` set to `off` empties `leanwords` and `leansigs`, so words land but are neither carried nor shown. |
| Seal | `leansealed.am`, `law/lean-words-checked.am` | `lean/checked` must equal the address of every word and Lean claim together; only `leanact` writes it. |
| `dev/cap` | `leanact.am:16-26`, `leanprompt.am:17-18` | When the file exists (set by `lab/maze/run.sh:25` from `MAZE_REPLY_CAP`): a reply over the cap bounces. A reply starting `def ` is a claimless word, checked alone and written with no claim, the task left open (`:28-37`). It bounces if the name is taken, equals a task name, or has a second `def`. Without the file everything is as before. |
| Claimless words | `doc/organism.md` section 1, `lab/organism/run.sh:46-51` | Removal is not in the tree: `lab/organism/run.sh` deletes claimless words that no claim-holding word reaches after two passes. It is the Lean-side analogue of `forget.am`, as an external script. |

## 6. Unused or dormant

The Lean experiments all go through `leanact`. `lab/maze/run.sh:44` calls `./amorph step turn`, which reaches `act.am:3`, and `act` hands a reply to `leanact` whenever a Lean task is open (`lab/maze/run.sh:36` copies the task in). `lab/study/run.sh` and `lab/organism/run.sh` call `lab/maze/run.sh`. `lab/session/run.sh` does not use `turn` at all; it puts `sessionprompt` to `dev/neural` and runs `sessionact` (`lab/session/run.sh:287-290`). The following is therefore not exercised by them:

| mechanism | how I know |
|---|---|
| Buffer, window, `tmp/`, `push`, `absorb`, `expect` | `leanact.am` never calls `push`; `leanprompt.am` does not show the buffer. The `act.am` landing list that calls `push` (`:24`) is skipped by `act.am:3`. `grep` finds no use of any of them in `lean*.am` or `session*.am`. |
| Strength, `use.am`, procedural memory, `schema.am` gating | `strengthen` is called only from `act.am` and `solve.am`. `leanact` calls neither. `use.am` stays `(quote ())`. Lean replies are Lean source, so `procedural` and the op gate (`act.am:19-21`) do not apply, although `turn.am:2` still writes `schema` to `dev/neural.schema` each turn. |
| `feel`: fading, fatigue, curiosity | `feel` is called only by `act.am:24`. `leanact` writes frustration and satisfaction directly with `felt` but never calls `feel`, so nothing decays and fatigue and curiosity stay 0 in Lean runs. |
| `attend`, `mood` | Both are read only through `prompt.am`, which `leanprompt` replaces. `leanprompt.am` has no mention of either. Frustration, satisfaction and mood therefore influence nothing in a Lean run, though they are written. |
| `forget.am` | Run only from `act.am:28`. `leanact` never runs it, and the Lean words are `.lean` files outside `learned.am`'s filter. Lean forgetting exists only as the shell function in `lab/organism/run.sh:46-51`, outside the tree. |
| `solve.am` and its `bonus` | `solve.am:12` explicitly skips `.lean.claim` tasks. `leanact.am:43-49` reimplements the law, the satisfaction and the energy payment, but there is no bonus and no words to pay. |
| `stages.txt`, `README.md` redraw, `view/*` | Written by `act.am:29-30`. `leanact` does not write them. |

What is still live in the Lean path: energy (the loop's only clock: `lab/maze/run.sh:28,41`, `leanact.am:15,36,47`), `dev/stderr` with its bounce streak (`leanact.am:3,14`), laws, and the `lean/checked` seal. `doc/organism.md` section 2 says the same of the drives: "Greptides, mood and strength have never been ablated, and energy never bound in the study. None of them is used". The README ("Not yet shown") lists the same gap.

Uncertain: I did not run a turn. I did not check whether `tests/golden.sh` still exercises the Lisp-era paths (strength, forget, attend) in its dry runs, so I cannot say they are currently tested. The shipped tree's own state is also empty (`use.am` empty, buffer empty, greptides at their defaults, no `lean/Amorph/Words/`), so nothing in the checked-in files shows these mechanisms having run.
