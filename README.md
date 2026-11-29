# amorph

An experiment. A codebase that keeps everything about itself as content-addressed code, and changes itself by speaking that code.

The world is the files in this directory. A path is a name, the hash of its content is its address, and the hash of all of them is the fingerprint. The evaluator is one of those files, so it can be read and rewritten like the rest. Git keeps the tree, as for any codebase, and nothing here needs git to run.

```
./amorph run '(fib 20)'           # evaluate a term
./amorph show fib20               # its bytecode, its value, what it read, whether it was cached
./amorph send what is fib 10?     # input, then turns until there is output
sh golden.sh                      # every property, in a scratch copy
```

Needs Node 22.18 or later. Nothing to install.

## Two tests

Every evaluation records what it read and the address it saw there. That record is its trace, and it either still matches the tree or it does not. A claim is a term that is either true in a tree or not. Everything below is one of those two tests.

| | test | when it fails |
|---|---|---|
| cache | the trace of a stored value still matches | the value is computed again |
| fibre | the trace of a term in flight still matches | it flies again |
| expectation | a claim is true in the tree a reply makes | the reply does not land |
| law | a claim is true in every tree | the step does not land |

## Terms

A term (`*.am`) is a small lambda language in s-expressions. Compiling replaces variable names with positions, so `(fn (x) x)` and `(fn (y) y)` are the same bytecode at the same address. Evaluation is pure and async, and a free symbol is a name in the world. A term cannot write: it returns `(put path content)` values, and `step` applies them all or nothing. Terms can quote, print and read code, so a term can emit other terms, a new version of itself, or a new kernel.

The kernel holds 28 primitives: arithmetic and comparison, the least that builds lists and strings, code as data, and the world. Everything else, `map`, `filter`, `fold`, `join` and the rest, is a term in the tree, read and replaced like any other. A `map` runs in parallel because the parts of a call are evaluated together, with no help from the kernel.

A value is cached under the address of its bytecode, with its trace, in `.amorph/memo`. There is no invalidation step.

## A model in the loop

One turn is `./amorph step turn`.

1. `prompt.am` draws the prompt, and all of it is code: the tree as addresses and names, the source of every term, the buffer, and whatever did not land last turn. There is no prose system prompt. What the loop is and how to use it are read from the terms that implement it.
2. The prompt is put to `dev/neural`. Whatever is wired to that path replies with one or more terms.
3. Each term of the reply is a fibre. They are evaluated together, each against the tree as it stood, and land one at a time. A fibre whose reads were changed by one that landed before it is evaluated again, so the result is what running them in order would give.
4. A fibre that lands becomes code: its puts reach the files and the term itself joins the buffer. One that is unsound, fails, breaks a law or misses its own expectation leaves nothing, and is written to `dev/stderr` with the reason. The next prompt shows it. There is no retry and no other error channel.

Working memory is `tmp/`, a ring of the last `window` terms. A term binds at `tmp/<address of its bytecode>.am`, so two that differ only in variable names share a site, and `tmp/<address>` evaluates it. Nothing stores results: the prompt shows each term with what it evaluates to now.

Input is not put in front of the model. The prompt carries the address of `dev/stdin` and how much is waiting. To take it in a reply has to say `(absorb "dev/stdin")`, which decomposes it into chunks, pushes each to the buffer and empties the path. A chunk that is a sound term is kept as that term; any other becomes a string, which is also a term. Output is `(out "hello")`, a put to `dev/stdout`. `send` runs turns until something is written there, at most four.

`(expect '(= (double 2) 4) (learn "double" "(fn (x) (* x 2))"))` says what will be true once the effects have landed. The claim is evaluated in the tree they make.

Evaluation never leaves the tree. A tool is something built outside it: `(tool "clock.sh" "date -u")` keeps a program at `tool/clock.sh`, and a put to `dev/clock` runs it outside and leaves what it wrote at that path.

What answers is not in the tree either. `dev/neural` is wired by a file, `.amorph/dev/neural`, holding a command that reads a prompt on stdin and writes terms on stdout. `.amorph` is not part of the world, so a term can read every path, the kernel included, and find only that one path leads out. Replies are cached under the address of the prompt, with no expiry.

## Laws

A law is a term at `law/<name>.am` that must evaluate to true. A step whose resulting tree breaks one is refused whole, whoever asked for it. A step may add a law and may not change or remove one. The laws here say that every term is sound and that the buffer fits its window and points only at terms that exist.

## Content types

A codec says what a path's content means, chosen by extension. Text and `.am` are built in. Any other is a file at `codec/<ext>.ts`, loaded the first time that extension is met. A path with no codec is opaque: its value is a handle, written out as it is when printed, and copying one is a new name for the same address.

## World

| name | address | what |
|---|---|---|
| `.gitignore` | `b1dd49f` | .gitignore |
| `absorb.am` | `f853303` | absorb: pipe a path into the buffer, chunk by chunk. Input is not in the prompt until a reply does (absorb "dev/stdin"), and reading dev/stdin empties it. |
| `act.am` | `007864f` | act: a reply is one or more terms, and each is a fibre. They are evaluated together and land one at a time. One that lands becomes code: its puts reach the files and the term joins the buffer. One that is unsound, fails, breaks a law or misses its own expectation changes nothing, and is written to dev/stderr with the reason, where the next prompt shows it. |
| `all.am` | `3901750` | all: whether f holds for every item of a list. |
| `amorph` | `f9f613f` | seed: starts the kernel that sits beside it. |
| `buffer.am` | `6669dbe` | buffer: the ring, oldest first, as addresses of terms under tmp/. |
| `chunks.am` | `7ba773b` | chunks: text decomposed into terms, one per non-empty line. A line that is a sound term is kept as that term, any other becomes a string. |
| `codec/json.ts` | `d21bfbb` | codec/json: JSON as data. An object becomes a list of (key value) pairs. |
| `concat.am` | `ff293b5` | concat: two lists as one. |
| `dev/neural` | `e69de29` | dev/neural |
| `dev/stderr` | `e69de29` | dev/stderr |
| `dev/stdin` | `e69de29` | dev/stdin |
| `dev/stdout` | `e69de29` | dev/stdout |
| `doc.am` | `18b1507` | doc: the line a path describes itself with, looked for in its first two lines. |
| `expect.am` | `91a2f1e` | expect: say what will be true once something has landed. (expect '(= (double 2) 4) (learn "double" "(fn (x) (* x 2))")) The claim is evaluated in the tree the effects make. If it is not true, nothing lands and the reply comes back dirty. |
| `fib.am` | `f5ee38c` | fib: the nth Fibonacci number. It refers to itself by name. |
| `fib20.am` | `940d387` | fib20: a value worth caching. |
| `filter.am` | `dde0a2b` | filter: the items f holds for. |
| `fold.am` | `57ace5b` | fold: a list reduced from the left: (fold f start list). |
| `golden.sh` | `5607e33` | golden: every property worth keeping, checked in a scratch copy. Needs node and nothing else. |
| `has.am` | `9349168` | has: whether a list holds an item. |
| `join.am` | `6c6128b` | join: strings as one, with a separator between. |
| `kernel.ts` | `e67a551` | kernel: the evaluator. It needs Node and the files beside it. Nothing here calls git. |
| `law/buffer-fits-window.am` | `2d155c5` | law: the buffer never holds more than window items. |
| `law/buffer-items-exist.am` | `374a56f` | law: every address in the buffer is a term in the tree. |
| `law/terms-are-sound.am` | `1f237a7` | law: every term in the tree is sound. |
| `learn.am` | `66d9e62` | learn: add a word. (learn "double" "(fn (x) (* x 2))") makes double a name from the next term on. |
| `lines.am` | `edb07d0` | lines: text as a list of lines. |
| `map.am` | `f105057` | map: f of every item. The call to f and the rest of the list are evaluated together, so a map runs in parallel. |
| `not.am` | `7947adf` | not: whether something is false. |
| `nth.am` | `7f66d56` | nth: the item at a position, counting from 0, or false past the end. |
| `out.am` | `1d5e584` | out: write a line to the outside. dev/stdout is a path, and a put to it is streamed out once committed. |
| `prompt.am` | `9ef43c9` | prompt: what is put to dev/neural each turn. The tree, the source of every term, what is waiting on dev/stdin, the buffer, and whatever bounced last turn. All of it is code, and the reply is one or more terms of the same. |
| `push.am` | `3c89f24` | push: add terms to the buffer. Each binds at tmp/<address of its bytecode>.am, so terms that differ only in variable names share a site, and an item is a name: tmp/<address> evaluates it. The ring keeps the last `window` and the rest leave the tree. |
| `readme.am` | `34ed867` | readme: draws README.md from the world as it stands. |
| `replace.am` | `63d2a21` | replace: text with every a turned into b. |
| `tail.am` | `39a6569` | tail: a list without its first item. |
| `tool.am` | `c351e6e` | tool: make a tool. Its source is kept at tool/<file> and it runs outside: (put "dev/<name>" input) hands it the input, and dev/<name> then holds what it wrote. Read that with (text "dev/<name>") in a later function or turn. |
| `turn.am` | `ec47559` | turn: one turn of the loop. The prompt goes to dev/neural and act handles what comes back. |
| `window.am` | `16302de` | window: how many items the buffer holds. |

This file is drawn by `readme.am`, and redrawn every turn.

## Limits

- None of this is proof. Soundness, laws and expectations are checked against the tree as it is, every time. Nothing is proven about inputs that have not occurred. [Bend](https://github.com/bendlang/bend) would give that and is not used.
- Fibres overlap in evaluation only. They land one at a time, and a tool or the model is waited on in turn.
- A turn runs whatever came back from `dev/neural`, with the permissions of whoever ran it. A reply may write a tool or the kernel. Nothing is committed for you, so `git diff` shows what a turn did.
- A law added by a turn binds every later turn. One that cannot stay true stops the loop until it is removed by hand.
- Content is read whole, and every file in the tree is read and hashed at start.
