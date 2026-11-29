# amorph

An experiment. A git repository that keeps everything about itself as content-addressed code, and changes itself by committing.

Git is already a content-addressed store, so amorph adds none of its own. The tree at a commit is the world: a path is a name, a blob is a thing, the tree hash is the fingerprint, and a mutation is a commit. The evaluator is a blob in that tree like any other. Only the seed (seven lines) is read from disk; it pulls `boot/kernel.ts` out of the object store and becomes it.

```
./amorph run check                              # the properties testable from inside
./amorph show fib20                             # source hash, bytecode, value hash, what it read
./amorph step tick                              # one self-mutation, as one commit
./amorph step '(teach "sq" "(x) => x * x")'     # a term adds a primitive
./amorph send what is fib 10?                   # input, then turns until there is output
AMORPH_AT=HEAD~1 ./amorph run '(sq 7)'          # the world before that, under the kernel it had then
sh golden.sh                                    # the rest of the properties, in a scratch clone
```

Needs git and Node 22.13 or later. Nothing to install.

## Layout

Paths follow POSIX where there is an analogue. A bare name is found the way a shell finds a command: in `bin`, then `var`, then `etc`.

| path | holds |
|---|---|
| `boot/` | the kernel |
| `bin/` | words: terms, and host functions as `.ts` |
| `etc/` | settings and `etc/law/` |
| `var/` | state that changes every turn |
| `tmp/` | working memory |
| `dev/` | `stdin`, `stdout`, `stderr`, `neural`, and one device per tool |
| `lib/` | codecs |
| `opt/` | programs that run outside |

## How a thought moves

1. Source becomes bytecode. A term (`*.am`) is a small lambda language in s-expressions. Compiling replaces variable names with positions, so `(fn (x) x)` and `(fn (y) y)` are the same bytes and the same hash.
2. Bytecode becomes a value. Evaluation is pure, async throughout, and lazy: a free symbol is a name in the world, fetched from git when evaluation reaches it. The parts of a call are evaluated together, so the names it needs load in parallel.
3. A value becomes a mutation. A term cannot write. It returns `(put path content)` values, and `step` applies them in order as one commit. Terms can quote, print and read code, so a term can emit other terms, a new version of itself, or a new kernel.

## Cached by trace

Each evaluation records every name it read and the hash it saw. The value is stored under the bytecode hash with that trace. On the next run the trace is checked against the tree, which reads no blob, and the value comes back without loading anything it depends on. There is no invalidation step: a changed dependency fails the check. The cache lives in `refs/amorph/memo`, is never pushed, and can be deleted at any time.

## Content types

A codec says what a path's bytes mean, chosen by extension. Three are built in: text, `.am` (decoded by evaluating it) and `.ts` (decoded by importing it, which is how a host function gets a name). Any other codec is a blob at `lib/codec/<ext>.ts`, loaded the first time that extension is met, so a new content type is a file and not a kernel change.

A path with no codec is opaque. Its value is a handle to the blob and the bytes are never read: they stream to stdout when the handle is printed, `put` streams stdin straight into the store, and copying one is a new name for the same hash.

## Lazy from the network

Because the kernel reads objects and not files, a bare clone with no blobs is enough:

```
git clone --bare --filter=blob:none https://github.com/drksci/amorph && cd amorph.git
git show HEAD:amorph | node - run fib20
```

Git fetches each blob the run touches and no others.

## A model in the loop

The tree is the program and the language is the interface. One turn is `./amorph step turn`:

1. `prompt.am` draws the prompt, and all of it is code: the tree as addresses and names, the source of every term, the address of the input, and the buffer. There is no prose system prompt. What the loop is and how to use it are read from the terms that implement it.
2. The prompt is put to `dev/neural`. Whatever is wired to that path replies with one term, and the path then holds the reply.
3. `act` lets the reply land or loops it back. To land it must be sound (it parses, every name exists, every call of a known function has the right number of arguments), evaluate without failing, leave every law true, and meet its own expectation if it declared one.
4. A reply that lands becomes code: its puts are committed and the term itself joins the buffer, live. One that does not changes nothing: it stays in `dev/neural`, the reason is written to `dev/stderr`, and the next prompt shows both beside working memory. Coming back is what marks it out; everything else has morphed into the tree. There is no other error channel and no retry: the next prompt shows the dirty term, and working out what went wrong costs a turn like anything else.

Nothing is kept in any other form. Working memory is `tmp/`, a ring of the last `window` items, and every item is a term. It binds at `tmp/<address of its bytecode>.am`, so two terms that differ only in variable names share a site, and `tmp/<address>` evaluates it. The buffer holds no stored results: the prompt shows each term with what it evaluates to now, so recalling a thought re-runs it in the present tree. An item that leaves the ring leaves the tree and stays in history, where `AMORPH_AT` can run any earlier state.

## Input and output

`dev/stdin` and `dev/stdout` are paths like any other, wired outward. `./amorph send what is fib 10?` (or `./amorph send < notes.md`) streams the outside into `dev/stdin`. A term writes output by returning `(out "hello")`, which is a put to `dev/stdout`, and the kernel streams that blob to stdout once its commit exists. Both directions are content-addressed and in history.

Input is not put in front of the model. The prompt carries only the address of `dev/stdin` and whether it is new. To take it in, the model has to emit a term that does so: `(absorb "dev/stdin")` decomposes the input into chunks and pushes each to the buffer under its own address. A chunk that is a sound term is kept as that term and can be run by name; any other becomes a string, which is also a term. So a reply to a question takes at least two turns, one to read and one to answer. `send` runs turns until something is written to `dev/stdout`, at most four; commit summaries go to stderr and stdout carries only what was written.

Evaluation never leaves the tree, so a term cannot call out. A tool is something built outside it: `(tool "clock.sh" "date -u")` keeps a program's source at `opt/clock.sh`, and from then on `dev/clock` is a device. A put to it runs the program outside with the content on stdin, and the path then holds what it wrote. The tool is used and observed only through paths, like everything else.

The language grows the same way. `(learn "double" "(fn (x) (* x 2))")` puts a sound term at `bin/double.am`, and `double` is a word from the next turn on. The primitives are still a fixed table in the kernel; starting from a smaller one and learning the rest is not done.

A turn costs one unit of `budget` and new input adds five. At zero the loop stops until there is new input, so it cannot run on unattended.

## Laws

A law is a term at `etc/law/<name>.am` that must evaluate to true. Laws gate every commit made through the kernel: a step whose resulting tree breaks one is refused whole, whoever asked for it. A step may add a law and may not change or remove one, so what is established stays established.

The laws in the tree say that every term is sound, that the buffer fits its window and points only at terms that exist, that the budget is not negative, and that the inside checks hold. So an unsound term cannot be committed by a turn, by `put`, or by anyone else going through `step`.

In a turn the reply's puts are wrapped in `attempt`. If they would break a law they are rolled back and the laws are named on `dev/stderr`.

A reply can also state its own expectation. `(expect '(= (double 2) 4) (learn "double" "(fn (x) (* x 2))"))` says what will be true once the effects have landed. The claim is evaluated in the tree they make; if it is not true they are rolled back and the failed claim goes to `dev/stderr`.

A law is checked against the tree as it is, at every commit. It is an enforced invariant, not a theorem about all inputs. Laws can be changed only from outside, with git.

## Blind spot

What answers is not in the tree. `dev/neural` is wired with `git config amorph.neural '<command>'`, where the command reads a prompt on stdin and writes one term on stdout. Git config is not content: it is not in the tree, has no address and is never pushed. A term can read every path, the kernel included, and find only that one path leads out.

Replies are cached under the address of the prompt, in `refs/amorph/neural`, with no expiry. The same prompt is never sent twice, in the same turn or a year later, so replaying history costs nothing.

## World at generation 13

| name | hash | what |
|---|---|---|
| `amorph` | `410c305` | seed: the only code read from disk. It finds the kernel in the git object store and becomes it. |
| `bin/absorb.am` | `92d3ab3` | absorb: pipe a path into the buffer, chunk by chunk. Input is not in the prompt until a reply does (absorb "dev/stdin"). |
| `bin/act.am` | `11b237a` | act: let a reply land, or loop it back. One that lands becomes code: its puts are committed, the term itself joins the buffer, and dev/stderr is emptied. One that is unsound, fails, breaks a law or misses its own expectation changes nothing: it stays in dev/neural, why is written to dev/stderr, and the next prompt shows both. |
| `bin/all.am` | `3901750` | all: whether f holds for every item of a list. |
| `bin/check.am` | `3e97126` | check: the properties that can be tested from inside the world. |
| `bin/chunks.am` | `7ba773b` | chunks: text decomposed into terms, one per non-empty line. A line that is a sound term is kept as that term, any other becomes a string. |
| `bin/credit.am` | `95e76e6` | credit: budget for this turn. New input adds five. |
| `bin/doc.am` | `18b1507` | doc: the line a path describes itself with, looked for in its first two lines. |
| `bin/expect.am` | `91a2f1e` | expect: say what will be true once something has landed. (expect '(= (double 2) 4) (learn "double" "(fn (x) (* x 2))")) The claim is evaluated in the tree the effects make. If it is not true, nothing lands and the reply comes back dirty. |
| `bin/fib.am` | `f5ee38c` | fib: the nth Fibonacci number. It refers to itself by name. |
| `bin/fib20.am` | `940d387` | fib20: a value worth caching. |
| `bin/learn.am` | `bfd566c` | learn: add a word to the language. (learn "double" "(fn (x) (* x 2))") makes double a name from the next term on. Source that is not sound is refused. |
| `bin/out.am` | `1d5e584` | out: write a line to the outside. dev/stdout is a path, and a put to it is streamed out once committed. |
| `bin/prompt.am` | `d8438ab` | prompt: what is put to dev/neural each turn. The tree, the source of every term, the address of the input, the buffer, and the last reply if it did not land. All of it is code, and the reply is one term of the same. |
| `bin/push.am` | `1abfbc4` | push: add terms to the buffer. Each binds at tmp/<address of its bytecode>.am, so terms that differ only in variable names share a site, and an item is a name: tmp/<address> evaluates it. The ring keeps the last `window` and the rest leave the tree. |
| `bin/readme.am` | `f19f0de` | readme: draws README.md from the world as it stands. |
| `bin/teach.am` | `27a0b9b` | teach: add a primitive to the world, written in the host language. |
| `bin/tick.am` | `eb5db22` | tick: one self-mutation. Bump gen, then redraw the README in the world that made. |
| `bin/tool.am` | `ddb69e4` | tool: make a tool. Its source is kept at opt/<file> and it runs outside: (put "dev/<name>" input) hands it the input, and dev/<name> then holds what it wrote. Read that with (text "dev/<name>") in a later function or turn. |
| `bin/turn.am` | `31df6a9` | turn: one turn of the loop. The prompt goes to dev/neural and act handles what comes back. It costs 1 budget, and at 0 nothing happens until there is new input. |
| `boot/kernel.ts` | `ccf0edf` | kernel: the evaluator. The seed loads this file from the git object store, never from disk. |
| `dev/neural` | `e69de29` | dev/neural |
| `dev/stderr` | `e69de29` | dev/stderr |
| `dev/stdin` | `e69de29` | dev/stdin |
| `dev/stdout` | `e69de29` | dev/stdout |
| `etc/law/budget-not-negative.am` | `92645c4` | law: the budget never goes below zero. |
| `etc/law/buffer-fits-window.am` | `2d155c5` | law: the buffer never holds more than window items. |
| `etc/law/buffer-items-exist.am` | `374a56f` | law: every address in the buffer is a term in the tree. |
| `etc/law/checks-hold.am` | `b6e4833` | law: every inside check is true. |
| `etc/law/terms-are-sound.am` | `1f237a7` | law: every term in the tree is sound. |
| `etc/window.am` | `16302de` | window: how many items the buffer holds. |
| `golden.sh` | `4920d45` | golden: the properties that need a second copy of the world. Runs in a scratch clone. |
| `lib/codec/json.ts` | `d21bfbb` | codec/json: JSON as data. An object becomes a list of (key value) pairs. |
| `var/budget.am` | `3641fad` | budget: turns left. New input adds five. |
| `var/buffer.am` | `6669dbe` | buffer: the ring, oldest first, as addresses of terms under tmp/. |
| `var/gen.am` | `62e3a91` | gen: how many times this world has ticked. |
| `var/heard.am` | `fb9bc2d` | heard: the address of the last input that was credited. |

This file is drawn by `readme.am`. `tick` redraws it.

## Limits

- `HEAD` is the truth. An edit in the working tree does nothing until it is committed.
- `step` can run arbitrary host code, since a term may write a tool, a `.ts` file or the kernel. A turn runs whatever came back from `dev/neural`, with the permissions of whoever ran it. Each turn is one commit, there to be read before the next.
- The blind spot holds for terms. A tool is a program running outside with the user's permissions, so one added by a turn could go looking.
- A law added by a turn binds every later turn. One that cannot stay true stops the loop until it is removed with git.
- None of this is proof. `sound`, laws and expectations are checked against the tree as it is, every time, and a failure lands nothing. Nothing is proven about inputs that have not occurred. Bend 2 would give that and is not used.
- Streaming stops at the store's edge. Inside the language a value is whole; only opaque blobs pass through as streams.
- A term may refer to itself. Two terms that wait on each other are reported and not resolved.
- The language is in the spirit of [Bend](https://github.com/bendlang/bend) but is not Bend, which is not used here.
