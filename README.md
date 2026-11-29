# amorph

An experiment. A git repository that keeps everything about itself as content-addressed code, and changes itself by committing.

Git is already a content-addressed store, so amorph adds none of its own. The tree at a commit is the world: a path is a name, a blob is a thing, the tree hash is the fingerprint, and a mutation is a commit. The evaluator is a blob in that tree like any other. Only the seed (seven lines) is read from disk; it pulls `kernel.ts` out of the object store and becomes it.

```
./amorph run check                              # the properties testable from inside
./amorph show fib20                             # source hash, bytecode, value hash, what it read
./amorph step tick                              # one self-mutation, as one commit
./amorph step '(teach "sq" "(x) => x * x")'     # a term adds a primitive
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

## An organism on top

The repository is the body and the language is how it thinks. One heartbeat is `./amorph step beat`:

1. `prompt.am` draws what the cortex is shown: `self.md`, the body as a list of names, what was heard, and working memory.
2. The cortex, a language model behind `organ/cortex.ts`, speaks one term.
3. `sound` checks it before it runs: it must parse, every name must exist, and every call of a known function must have the right number of arguments. Unsound speech is handed back with the reason, up to three times, and never becomes a thought. If none is sound the beat does not happen.
4. The term is evaluated.
5. Its puts, the new memory and the regenerated README go in as one commit.

Working memory is `memory.am`, a ring of the last `span` beats. A beat that falls off the ring is forgotten by the organism and kept by git: `AMORPH_AT` runs any earlier self.

Speech and hearing are two paths, `dev/stdin` and `dev/stdout`, wired outward. `say` streams the outside into `dev/stdin`. A term speaks by returning `(put "dev/stdout" "hello")`, and the kernel streams that blob to stdout once its commit exists. Both sides of a conversation are therefore content-addressed and in history, and speaking stays a value.

An organ is host code at `organ/<name>.ts` and `(use "clock")` reaches one. Organs are the only other way across the edge, and a value that used one is never cached. The cortex is an organ. The organism can write a new organ with a put and use it on a later beat.

Talking to it is `./amorph say what is fib 10?` (or pipe anything in: `./amorph say < notes.md`), which fills `dev/stdin` and beats once. What it says back is the only thing on stdout; commit summaries go to stderr. Thinking costs one unit of `energy` and being spoken to adds five. At zero it sleeps until it hears something, so it cannot run on unattended.

`AMORPH_CORTEX` names any command that reads the prompt on stdin and writes a term on stdout. The default is `claude -p`.

## World at generation 4

| name | hash | what |
|---|---|---|
| `amorph` | `b0300fc` | seed: the only code read from disk. It finds the kernel in the git object store and becomes it. |
| `beat.am` | `52db284` | beat: one heartbeat. Hear, think a sound thought, act, remember. Thinking costs energy and being heard restores it. |
| `check.am` | `50d4558` | check: the properties that can be tested from inside the world. |
| `codec/json.ts` | `d21bfbb` | codec/json: JSON as data. An object becomes a list of (key value) pairs. |
| `dev/stdin` | `e69de29` | dev/stdin |
| `dev/stdout` | `e69de29` | dev/stdout |
| `doc.am` | `18b1507` | doc: the line a path describes itself with, looked for in its first two lines. |
| `energy.am` | `ddedbf4` | energy: beats left before sleep. Being spoken to adds five. |
| `fib.am` | `f5ee38c` | fib: the nth Fibonacci number. It refers to itself by name. |
| `fib20.am` | `940d387` | fib20: a value worth caching. |
| `gen.am` | `5bfa299` | gen: how many times this world has ticked. |
| `golden.sh` | `a7253ba` | golden: the properties that need a second copy of the world. Runs in a scratch clone. |
| `kernel.ts` | `6096f81` | kernel: the evaluator. The seed loads this file from the git object store, never from disk. |
| `memory.am` | `1afd51e` | memory: working memory, a ring of the last few beats. Older ones live on in git history. |
| `organ/cortex.ts` | `ad222e8` | organ/cortex: where thinking happens. Shows the prompt to a language model and returns the term it speaks. |
| `prompt.am` | `7b982b8` | prompt: what the cortex is shown each beat. Self, body, energy, what was heard, working memory. |
| `readme.am` | `f379503` | readme: draws README.md from the world as it stands. |
| `self.md` | `3d8b3ff` | self.md |
| `span.am` | `eeb0f77` | span: how many beats working memory holds. |
| `teach.am` | `4f808b2` | teach: add a primitive to the world, written in the host language. |
| `think.am` | `a105d06` | think: ask the cortex until what it says is sound, at most `tries` times. Unsound speech is never a thought. |
| `tick.am` | `98481dd` | tick: one self-mutation. Bump gen, then redraw the README in the world that made. |

This file is drawn by `readme.am`. `tick` redraws it.

## Limits

- `HEAD` is the truth. An edit in the working tree does nothing until it is committed.
- `step` can run arbitrary host code, since a term may write a `.ts` file or the kernel. A beat runs what a language model wrote, with the permissions of whoever ran it. Each beat is one commit, there to be read before the next.
- `sound` is a gate and not a proof. A sound term can still fail when it runs (an organ throws, a list is shorter than expected), and that failure is what the beat remembers. Types on terms would close most of that gap and are not built.
- Streaming stops at the store's edge. Inside the language a value is whole; only opaque blobs pass through as streams.
- A term may refer to itself. Two terms that wait on each other are reported and not resolved.
- The language is in the spirit of [Bend](https://github.com/bendlang/bend) but is not Bend, which is not used here.
