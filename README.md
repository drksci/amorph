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

## World at generation 1

| name | hash | what |
|---|---|---|
| `amorph` | `b0300fc` | seed: the only code read from disk. It finds the kernel in the git object store and becomes it. |
| `check.am` | `50d4558` | check: the properties that can be tested from inside the world. |
| `codec/json.ts` | `d21bfbb` | codec/json: JSON as data. An object becomes a list of (key value) pairs. |
| `fib.am` | `f5ee38c` | fib: the nth Fibonacci number. It refers to itself by name. |
| `fib20.am` | `940d387` | fib20: a value worth caching. |
| `gen.am` | `7e5acc2` | gen: how many times this world has ticked. |
| `golden.sh` | `0cda6e9` | golden: the properties that need a second copy of the world. Runs in a scratch clone. |
| `kernel.ts` | `24c7edd` | kernel: the evaluator. The seed loads this file from the git object store, never from disk. |
| `readme.am` | `6331f7f` | readme: draws README.md from the world as it stands. |
| `teach.am` | `4f808b2` | teach: add a primitive to the world, written in the host language. |
| `tick.am` | `98481dd` | tick: one self-mutation. Bump gen, then redraw the README in the world that made. |

This file is drawn by `readme.am`. `tick` redraws it.

## Limits

- `HEAD` is the truth. An edit in the working tree does nothing until it is committed.
- `step` can run arbitrary host code, since a term may write a `.ts` file or the kernel. Not for terms from strangers.
- Streaming stops at the store's edge. Inside the language a value is whole; only opaque blobs pass through as streams.
- A term may refer to itself. Two terms that wait on each other are reported and not resolved.
- The language is in the spirit of [Bend](https://github.com/bendlang/bend) but is not Bend, which is not used here.
