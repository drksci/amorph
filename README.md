# amorph

An experiment. A git repository that keeps everything about itself as content-addressed code, and changes itself by committing.

Git is already a content-addressed store, so amorph adds none of its own. The tree at a commit is the world: a path is a name, a blob is a thing, the tree hash is the fingerprint, and a mutation is a commit. The evaluator is a blob in that tree like any other. Only the seed (seven lines) is read from disk; it pulls `kernel.ts` out of the object store and becomes it.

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

## How a thought moves

1. Source becomes bytecode. A term (`*.am`) is a small lambda language in s-expressions. Compiling replaces variable names with positions, so `(fn (x) x)` and `(fn (y) y)` are the same bytes and the same hash.
2. Bytecode becomes a value. Evaluation is pure, async throughout, and lazy: a free symbol is a name in the world, fetched from git when evaluation reaches it. The parts of a call are evaluated together, so the names it needs load in parallel.
3. A value becomes a mutation. A term cannot write. It returns `(put path content)` values, and `step` applies them in order as one commit. Terms can quote, print and read code, so a term can emit other terms, a new version of itself, or a new kernel.

## Cached by trace

Each evaluation records every name it read and the hash it saw. The value is stored under the bytecode hash with that trace. On the next run the trace is checked against the tree, which reads no blob, and the value comes back without loading anything it depends on. There is no invalidation step: a changed dependency fails the check. The cache lives in `refs/amorph/memo`, is never pushed, and can be deleted at any time.

## Content types

A codec says what a path's bytes mean, chosen by extension. Three are built in: text, `.am` (decoded by evaluating it) and `.ts` (decoded by importing it, which is how a host function gets a name). Any other codec is a blob at `codec/<ext>.ts`, loaded the first time that extension is met, so a new content type is a file and not a kernel change.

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

1. `prompt.am` draws the prompt as terms: `system.md`, the tree as addresses and names, the budget, the address of the input, and the buffer.
2. The prompt is put to `dev/neural`. Whatever is wired to that path replies with one term, and the path then holds the reply.
3. `sound` checks the reply before it runs: it must parse, every name must exist, and every call of a known function must have the right number of arguments. An unsound reply is sent back with the reason, up to three times, and is never evaluated. If none is sound, `dev/neural` has changed and nothing else has.
4. The term is evaluated. Its puts, the turn pushed to the buffer and the redrawn README go in as one commit.

The buffer is a ring of the last `window` items. Each item is a chunk stored at `buffer/<its address>`, so the same content is the same path. An item that leaves the ring leaves the tree and stays in history, where `AMORPH_AT` can run any earlier state.

## Input and output

`dev/stdin` and `dev/stdout` are paths like any other, wired outward. `./amorph send what is fib 10?` (or `./amorph send < notes.md`) streams the outside into `dev/stdin`. A term writes output by returning `(put "dev/stdout" "hello")`, and the kernel streams that blob to stdout once its commit exists. Both directions are content-addressed and in history.

Input is not put in front of the model. The prompt carries only the address of `dev/stdin` and whether it is new. To take it in, the model has to emit a term that does so: `(absorb "dev/stdin")` decomposes the input into chunks and pushes each to the buffer under its own address. A chunk that is itself a sound term is marked as one and can be run from the buffer. So a reply to a question takes at least two turns, one to read and one to answer. `send` runs turns until something is written to `dev/stdout`, at most four; commit summaries go to stderr and stdout carries only what was written.

A tool is host code at `tool/<name>.ts`, called with `(use "clock")`. A value that used one is never cached. A put can add a tool, and a later turn can use it.

A turn costs one unit of `budget` and new input adds five. At zero the loop stops until there is new input, so it cannot run on unattended.

## Blind spot

What answers is not in the tree. `dev/neural` is wired with `git config amorph.neural '<command>'`, where the command reads a prompt on stdin and writes one term on stdout. Git config is not content: it is not in the tree, has no address and is never pushed. A term can read every path, the kernel included, and find only that one path leads out.

## World at generation 6

| name | hash | what |
|---|---|---|
| `absorb.am` | `f067779` | absorb: pipe a path into the buffer, chunk by chunk. (absorb "dev/stdin") is how input is taken in. |
| `act.am` | `4f01b0e` | act: evaluate a sound reply. Its puts, the spent budget and the turn pushed to the buffer are one commit. |
| `amorph` | `b0300fc` | seed: the only code read from disk. It finds the kernel in the git object store and becomes it. |
| `budget.am` | `3641fad` | budget: turns left. New input adds five. |
| `buffer.am` | `de536d9` | buffer: the ring, oldest first, as addresses of items under buffer/. |
| `check.am` | `50d4558` | check: the properties that can be tested from inside the world. |
| `chunks.am` | `6407e9e` | chunks: text decomposed into items, one per non-empty line. |
| `codec/json.ts` | `d21bfbb` | codec/json: JSON as data. An object becomes a list of (key value) pairs. |
| `credit.am` | `95e76e6` | credit: budget for this turn. New input adds five. |
| `dev/neural` | `e69de29` | dev/neural |
| `dev/stdin` | `e69de29` | dev/stdin |
| `dev/stdout` | `e69de29` | dev/stdout |
| `doc.am` | `18b1507` | doc: the line a path describes itself with, looked for in its first two lines. |
| `fib.am` | `f5ee38c` | fib: the nth Fibonacci number. It refers to itself by name. |
| `fib20.am` | `940d387` | fib20: a value worth caching. |
| `gen.am` | `e0aadd6` | gen: how many times this world has ticked. |
| `golden.sh` | `cdfae4d` | golden: the properties that need a second copy of the world. Runs in a scratch clone. |
| `heard.am` | `fb9bc2d` | heard: the address of the last input that was credited. |
| `infer.am` | `456ad3c` | infer: put the prompt to dev/neural and act on the reply if it is sound. Unsound replies are sent back, at most `tries` times. |
| `kernel.ts` | `d54ceb4` | kernel: the evaluator. The seed loads this file from the git object store, never from disk. |
| `prompt.am` | `1b19051` | prompt: what is put to dev/neural each turn, one term per line. Input appears only as an address. |
| `push.am` | `6b4c712` | push: add items to the buffer, each at buffer/<its address>. The ring keeps the last `window` and the rest leave the tree. |
| `readme.am` | `ad21ea4` | readme: draws README.md from the world as it stands. |
| `system.md` | `15de462` | amorph: a git tree that is a program. Every path is content-addressed. (text path) reads one, (put path content) replaces one, (put path false) removes one. The puts a term returns are committed together. |
| `teach.am` | `4f808b2` | teach: add a primitive to the world, written in the host language. |
| `tick.am` | `98481dd` | tick: one self-mutation. Bump gen, then redraw the README in the world that made. |
| `turn.am` | `4f97811` | turn: one turn of the loop, if there is budget for it. |
| `window.am` | `16302de` | window: how many items the buffer holds. |

This file is drawn by `readme.am`. `tick` redraws it.

## Limits

- `HEAD` is the truth. An edit in the working tree does nothing until it is committed.
- `step` can run arbitrary host code, since a term may write a `.ts` file or the kernel. A turn runs whatever came back from `dev/neural`, with the permissions of whoever ran it. Each turn is one commit, there to be read before the next.
- The blind spot holds for terms. A tool is host code, so one added by a turn could go looking.
- `sound` is a gate and not a proof. A sound term can still fail when it runs (a tool throws, a list is shorter than expected), and that failure is what the turn records. Types on terms would close most of that gap and are not built.
- Streaming stops at the store's edge. Inside the language a value is whole; only opaque blobs pass through as streams.
- A term may refer to itself. Two terms that wait on each other are reported and not resolved.
- The language is in the spirit of [Bend](https://github.com/bendlang/bend) but is not Bend, which is not used here.
