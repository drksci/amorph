# amorph

An experiment. A codebase that keeps everything about itself as content-addressed code, and changes itself by speaking that code.

The world is the files in this directory. A path is a name, the hash of its content is its address, and the hash of all of them is the fingerprint. The evaluator is one of those files, so it can be read and rewritten like the rest. Git keeps the tree, as for any codebase, and nothing here needs git to run.

```
./amorph run check                              # the properties testable from inside
./amorph show fib20                             # source hash, bytecode, value hash, what it read
./amorph step tick                              # one self-mutation, all or nothing
./amorph step '(teach "sq" "(x) => x * x")'     # a term adds a primitive
./amorph send what is fib 10?                   # input, then turns until there is output
sh golden.sh                                    # every property, in a scratch copy
```

Needs Node 22.18 or later. Nothing to install.

## How a thought moves

1. Source becomes bytecode. A term (`*.am`) is a small lambda language in s-expressions. Compiling replaces variable names with positions, so `(fn (x) x)` and `(fn (y) y)` are the same bytes and the same hash.
2. Bytecode becomes a value. Evaluation is pure, async throughout, and lazy: a free symbol is a name in the world, looked up when evaluation reaches it. The parts of a call are evaluated together, so the names it needs load in parallel.
3. A value becomes a mutation. A term cannot write. It returns `(put path content)` values, and `step` applies them in order, all or nothing: they reach the files only if the whole step lands. Terms can quote, print and read code, so a term can emit other terms, a new version of itself, or a new kernel.

## Cached by trace

Each evaluation records every name it read and the hash it saw. The value is stored under the bytecode hash with that trace. On the next run the trace is checked against the tree and the value comes back without evaluating anything it depends on. There is no invalidation step: a changed dependency fails the check. The cache lives in `.amorph/memo`, which is not part of the world, and can be deleted at any time.

## Content types

A codec says what a path's bytes mean, chosen by extension. Three are built in: text, `.am` (decoded by evaluating it) and `.ts` (decoded by importing it, which is how a host function gets a name). Any other codec is a blob at `codec/<ext>.ts`, loaded the first time that extension is met, so a new content type is a file and not a kernel change.

A path with no codec is opaque. Its value is a handle to the content, which is never decoded: it is written out as it is when the handle is printed, and copying one is a new name for the same address.

## A model in the loop

The tree is the program and the language is the interface. One turn is `./amorph step turn`:

1. `prompt.am` draws the prompt, and all of it is code: the tree as addresses and names, the source of every term, the address of the input, and the buffer. There is no prose system prompt. What the loop is and how to use it are read from the terms that implement it.
2. The prompt is put to `dev/neural`. Whatever is wired to that path replies with one term, and the path then holds the reply.
3. `act` lets the reply land or loops it back. To land it must be sound (it parses, every name exists, every call of a known function has the right number of arguments), evaluate without failing, leave every law true, and meet its own expectation if it declared one.
4. A reply that lands becomes code: its puts reach the files and the term itself joins the buffer, live. One that does not changes nothing: it stays in `dev/neural`, the reason is written to `dev/stderr`, and the next prompt shows both beside working memory. Coming back is what marks it out; everything else has morphed into the tree. There is no other error channel and no retry: the next prompt shows the dirty term, and working out what went wrong costs a turn like anything else.

Nothing is kept in any other form. Working memory is `tmp/`, a ring of the last `window` items, and every item is a term. It binds at `tmp/<address of its bytecode>.am`, so two terms that differ only in variable names share a site, and `tmp/<address>` evaluates it. The buffer holds no stored results: the prompt shows each term with what it evaluates to now, so recalling a thought re-runs it in the present tree. An item that leaves the ring leaves the tree.

## Input and output

The world is flat: names bound to content addresses. The few that face outward carry POSIX names. `dev/stdin` and `dev/stdout` are names like any other, wired outward, `dev/stderr` holds why the last reply did not land, and `tmp/` is working memory. `./amorph send what is fib 10?` (or `./amorph send < notes.md`) writes the outside into `dev/stdin`. A term writes output by returning `(out "hello")`, which is a put to `dev/stdout`, and the kernel writes that content to stdout once the step has landed. Both directions are content-addressed files, so a conversation is in the tree like everything else.

Input is not put in front of the model. The prompt carries only the address of `dev/stdin` and whether it is new. To take it in, the model has to emit a term that does so: `(absorb "dev/stdin")` decomposes the input into chunks and pushes each to the buffer under its own address. A chunk that is a sound term is kept as that term and can be run by name; any other becomes a string, which is also a term. So a reply to a question takes at least two turns, one to read and one to answer. `send` runs turns until something is written to `dev/stdout`, at most four; the list of changed paths goes to stderr and stdout carries only what was written.

Evaluation never leaves the tree, so a term cannot call out. A tool is something built outside it: `(tool "clock.sh" "date -u")` keeps a program's source at `tool/clock.sh`, and from then on `dev/clock` is a device. A put to it runs the program outside with the content on stdin, and the path then holds what it wrote. The tool is used and observed only through paths, like everything else.

The language grows the same way. `(learn "double" "(fn (x) (* x 2))")` puts a sound term at `double.am`, and `double` is a word from the next turn on. The primitives are still a fixed table in the kernel; starting from a smaller one and learning the rest is not done.

A turn costs one unit of `budget` and new input adds five. At zero the loop stops until there is new input, so it cannot run on unattended.

## Laws

A law is a term at `law/<name>.am` that must evaluate to true. Laws gate every change made through the kernel: a step whose resulting tree breaks one is refused whole, whoever asked for it. A step may add a law and may not change or remove one, so what is established stays established.

The laws in the tree say that every term is sound, that the buffer fits its window and points only at terms that exist, that the budget is not negative, and that the inside checks hold. So an unsound term cannot be written by a turn, by `put`, or by anyone else going through `step`.

In a turn the reply's puts are wrapped in `attempt`. If they would break a law they are rolled back and the laws are named on `dev/stderr`.

A reply can also state its own expectation. `(expect '(= (double 2) 4) (learn "double" "(fn (x) (* x 2))"))` says what will be true once the effects have landed. The claim is evaluated in the tree they make; if it is not true they are rolled back and the failed claim goes to `dev/stderr`.

A law is checked against the tree as it is, at every step. It is an enforced invariant, not a theorem about all inputs. Laws can be changed only from outside, by editing the files.

## Blind spot

What answers is not in the tree. `dev/neural` is wired by a file, `.amorph/dev/neural`, holding a command that reads a prompt on stdin and writes one term on stdout. `.amorph` is not part of the world: nothing in it has a name or an address, and it is not committed. A term can read every path, the kernel included, and find only that one path leads out.

Replies are cached under the address of the prompt, in `.amorph/neural`, with no expiry. The same prompt is never sent twice, in the same turn or a year later.

## World at generation 18

| name | hash | what |
|---|---|---|
| `.gitignore` | `b1dd49f` | .gitignore |
| `absorb.am` | `92d3ab3` | absorb: pipe a path into the buffer, chunk by chunk. Input is not in the prompt until a reply does (absorb "dev/stdin"). |
| `act.am` | `8f78e38` | act: let a reply land, or loop it back. One that lands becomes code: its puts are committed, the term itself joins the buffer, and dev/stderr is emptied. One that is unsound, fails, breaks a law or misses its own expectation changes nothing: it stays in dev/neural, why is written to dev/stderr, and the next prompt shows both. |
| `all.am` | `3901750` | all: whether f holds for every item of a list. |
| `amorph` | `f9f613f` | seed: starts the kernel that sits beside it. |
| `budget.am` | `3641fad` | budget: turns left. New input adds five. |
| `buffer.am` | `6669dbe` | buffer: the ring, oldest first, as addresses of terms under tmp/. |
| `check.am` | `50d4558` | check: the properties that can be tested from inside the world. |
| `chunks.am` | `7ba773b` | chunks: text decomposed into terms, one per non-empty line. A line that is a sound term is kept as that term, any other becomes a string. |
| `codec/json.ts` | `d21bfbb` | codec/json: JSON as data. An object becomes a list of (key value) pairs. |
| `credit.am` | `95e76e6` | credit: budget for this turn. New input adds five. |
| `dev/neural` | `e69de29` | dev/neural |
| `dev/stderr` | `e69de29` | dev/stderr |
| `dev/stdin` | `e69de29` | dev/stdin |
| `dev/stdout` | `e69de29` | dev/stdout |
| `doc.am` | `18b1507` | doc: the line a path describes itself with, looked for in its first two lines. |
| `expect.am` | `91a2f1e` | expect: say what will be true once something has landed. (expect '(= (double 2) 4) (learn "double" "(fn (x) (* x 2))")) The claim is evaluated in the tree the effects make. If it is not true, nothing lands and the reply comes back dirty. |
| `fib.am` | `f5ee38c` | fib: the nth Fibonacci number. It refers to itself by name. |
| `fib20.am` | `940d387` | fib20: a value worth caching. |
| `gen.am` | `080edfb` | gen: how many times this world has ticked. |
| `golden.sh` | `590f37e` | golden: every property worth keeping, checked in a scratch copy. Needs node and nothing else. |
| `heard.am` | `fb9bc2d` | heard: the address of the last input that was credited. |
| `kernel.ts` | `5e1b6c3` | kernel: the evaluator. It needs Node and the files beside it. Nothing here calls git. |
| `law/budget-not-negative.am` | `92645c4` | law: the budget never goes below zero. |
| `law/buffer-fits-window.am` | `2d155c5` | law: the buffer never holds more than window items. |
| `law/buffer-items-exist.am` | `374a56f` | law: every address in the buffer is a term in the tree. |
| `law/checks-hold.am` | `b6e4833` | law: every inside check is true. |
| `law/terms-are-sound.am` | `1f237a7` | law: every term in the tree is sound. |
| `learn.am` | `9a75641` | learn: add a word to the language. (learn "double" "(fn (x) (* x 2))") makes double a name from the next term on. Source that is not sound is refused. |
| `out.am` | `1d5e584` | out: write a line to the outside. dev/stdout is a path, and a put to it is streamed out once committed. |
| `prompt.am` | `fccbdc2` | prompt: what is put to dev/neural each turn. The tree, the source of every term, the address of the input, the buffer, and the last reply if it did not land. All of it is code, and the reply is one term of the same. |
| `push.am` | `3c89f24` | push: add terms to the buffer. Each binds at tmp/<address of its bytecode>.am, so terms that differ only in variable names share a site, and an item is a name: tmp/<address> evaluates it. The ring keeps the last `window` and the rest leave the tree. |
| `readme.am` | `9162db9` | readme: draws README.md from the world as it stands. |
| `teach.am` | `4f808b2` | teach: add a primitive to the world, written in the host language. |
| `tick.am` | `98481dd` | tick: one self-mutation. Bump gen, then redraw the README in the world that made. |
| `tool.am` | `c351e6e` | tool: make a tool. Its source is kept at tool/<file> and it runs outside: (put "dev/<name>" input) hands it the input, and dev/<name> then holds what it wrote. Read that with (text "dev/<name>") in a later function or turn. |
| `turn.am` | `31df6a9` | turn: one turn of the loop. The prompt goes to dev/neural and act handles what comes back. It costs 1 budget, and at 0 nothing happens until there is new input. |
| `window.am` | `16302de` | window: how many items the buffer holds. |

This file is drawn by `readme.am`. `tick` redraws it.

## Limits

- `step` can run arbitrary host code, since a term may write a tool, a `.ts` file or the kernel. A turn runs whatever came back from `dev/neural`, with the permissions of whoever ran it. Nothing is committed for you, so `git diff` shows what a turn did before it is kept.
- The blind spot holds for terms. A tool is a program running outside with the user's permissions, so one added by a turn could go looking.
- A law added by a turn binds every later turn. One that cannot stay true stops the loop until it is removed by hand.
- None of this is proof. `sound`, laws and expectations are checked against the tree as it is, every time, and a failure lands nothing. Nothing is proven about inputs that have not occurred. Bend 2 would give that and is not used.
- Nothing streams. Content is read whole, and every file in the tree is read and hashed at start.
- A term may refer to itself. Two terms that wait on each other are reported and not resolved.
- The language is in the spirit of [Bend](https://github.com/bendlang/bend) but is not Bend, which is not used here.
