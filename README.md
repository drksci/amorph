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
| learning | a term landed, and its trace says which words it fired | nothing is strengthened |
| expectation | a claim is true in the tree a reply makes | the reply does not land |
| law | a claim is true in every tree | the step does not land |

## Terms

A term (`*.am`) is a small lambda language in s-expressions. Compiling replaces variable names with positions, so `(fn (x) x)` and `(fn (y) y)` are the same bytecode at the same address. Evaluation is pure and async, and a free symbol is a name in the world. A term cannot write: it returns `(put path content)` values, and `step` applies them all or nothing. Terms can quote, print and read code, so a term can emit other terms or a new version of itself.

The kernel holds 28 primitives: arithmetic and comparison, the least that builds lists and strings, code as data, and the world. Everything else, `map`, `filter`, `fold`, `join` and the rest, is a term in the tree, read and replaced like any other. A `map` runs in parallel because the parts of a call are evaluated together, with no help from the kernel.

A value is cached under the address of its bytecode, with its trace, in `.amorph/memo`. There is no invalidation step.

## A model in the loop

One turn is `./amorph step turn`.

1. `prompt.am` draws the prompt, and all of it is code: the names a reply can act on, the source of every term, the laws, the buffer, and whatever did not land last turn. There is no prose system prompt. What the loop is and how to use it are read from the terms that implement it.
2. The prompt is put to `dev/neural`. Whatever is wired to that path replies with one or more terms.
3. Each term of the reply is a fibre. They are evaluated together, each against the tree as it stood, and land one at a time. A fibre whose reads were changed by one that landed before it is evaluated again, so the result is what running them in order would give.
4. A fibre that lands becomes code: its puts reach the files and the term itself joins the buffer. One that is only a constant, is unsound, fails, breaks a law or misses its own expectation leaves nothing, and is written to `dev/stderr` with the reason. The next prompt shows it. There is no retry and no other error channel.

Working memory is `tmp/`, a ring of the last `window` terms. A term binds at `tmp/<address of its bytecode>.am`, so two that differ only in variable names share a site, and `tmp/<address>` evaluates it. Nothing stores results: the prompt shows each term with what it evaluates to now. The one exception is a term whose trace reaches `dev/stdin`, which is shown without a value, so an old `absorb` in the buffer cannot show the next input.

Input is not put in front of the model. The prompt carries the address of `dev/stdin` and how much is waiting. To take it in a reply has to say `(absorb "dev/stdin")`, which decomposes it into chunks, pushes each to the buffer and empties the path. A chunk that is a sound term is kept as that term; any other becomes a string, which is also a term. Output is `(out "hello")`, a put to `dev/stdout`. `send` runs turns until something is written there, at most four.

`(expect '(= (double 2) 4) (learn "double" "(fn (x) (* x 2))"))` says what will be true once the effects have landed. The claim is evaluated in the tree they make.

Evaluation never leaves the tree. A tool is something built outside it: `(tool "clock.sh" "date -u")` keeps a program at `tool/clock.sh`, and a put to `dev/clock` runs it outside and leaves what it wrote at that path.

What answers is not in the tree either. `dev/neural` is wired by a file, `.amorph/dev/neural`, holding a command that reads a prompt on stdin and writes terms on stdout. `.amorph` is not part of the world, so a term can read every path, the kernel included, and find only that one path leads out. The wiring is also the one place prose may sit: a smaller model read the code-only prompt as a dump to describe, and needed a sentence there saying that a reply is terms that act on the tree. Replies are cached under the address of the prompt, with no expiry, in `.amorph/neural`. That one folder is committed, so a run that has happened once can be replayed in any checkout without calling anything. The prompt is drawn only from what a reply acts on, and leaves out host code, this file and the addresses of files, so editing the kernel or a script does not invalidate what is cached.

## Learned language

Knowing a word and being able to act with it are kept apart. Every term in the tree is known: it can be read, and it can be said by name. A word is procedural once it has fired `threshold` times, and only procedural words can be said as an op. The primitives and the four forms are procedural from the start.

Nothing in a reply does the learning. When a term lands, the trace of its flight already lists every word it read, and `strengthen` adds one to each in `use.am`. It is wiring, in the same place a cache entry would be written.

A reply is structured. `schema.am` draws a JSON schema from procedural memory, with the procedural words as the only values `op` may take, and `turn` hands it to `dev/neural` beside the prompt, as the file `$AMORPH_SCHEMA`. A harness that can enforce a schema then cannot emit an op the tree has not learned. `codec/reply.ts` decodes the JSON back to terms, and `act` checks the same rule itself, so an early op bounces whatever the harness does. As words fire, the schema grows.

## Tasks

A task is a law that is not true yet: a claim at `task/<name>.claim`. The prompt shows the open ones. When a term lands and a claim has become true, `solve` turns the claim into a law, so what was achieved cannot be undone, and every word that term fired gains `bonus` on top of ordinary use. That is the whole of reinforcement here: the trace of the term that got the result says which words to pay.

`sh experiment.sh <dir>` gives a copy of the tree a short run of tasks, one at a time, and records how many turns each takes.

## Laws

A law is a term at `law/<name>.am` that must evaluate to true. A step whose resulting tree breaks one is refused whole, whoever asked for it. A step may add a law and may not change or remove one. The laws here say that every term is sound and that the buffer fits its window and points only at terms that exist.

## Guards

Host code is pinned by a law. `law/host-is-pinned.am` states the address of the kernel, the seed and each codec, and that there is no other codec. A step that would change any of them breaks the law and is refused, so a reply cannot rewrite what evaluates it. After a change made by hand, `./amorph pin` restates the addresses.

A flight has a fixed number of evaluation steps. It is a count, not a timer, so the same term fails at the same point every time, and a reply that never ends bounces like any other that fails.

Every call to a device has a time limit, a run has a cap on calls to the model and to tools, a reply has a size limit, and calls to the model are counted in `.amorph/ledger` against a daily cap. The limits are in `.amorph/limits.json`, outside the world, where no term can reach them.

## Content types

A codec says what a path's content means, chosen by extension. Text and `.am` are built in. Any other is a file at `codec/<ext>.ts`, loaded the first time that extension is met. A path with no codec is opaque: its value is a handle, written out as it is when printed, and copying one is a new name for the same address.

## World

| name | address | what |
|---|---|---|
| `.gitignore` | `2df64a8` | local to this checkout: wiring, limits, the ledger and the evaluation cache |
| `absorb.am` | `f853303` | absorb: pipe a path into the buffer, chunk by chunk. Input is not in the prompt until a reply does (absorb "dev/stdin"), and reading dev/stdin empties it. |
| `act.am` | `d9b026a` | act: a reply is one or more terms, as JSON in the shape of schema or as plain source, and each is a fibre. They are evaluated together and land one at a time. One that lands becomes code: its puts reach the files, the term joins the buffer, and every word it fired is strengthened. One that is only a constant, uses a word as an op before it is procedural, is unsound, fails, breaks a law or misses its own expectation changes nothing, and is written to dev/stderr with the reason, where the next prompt shows it. The first line of dev/stderr counts the turns in a row in which something bounced, so a reply that bounces never leaves the prompt as it was. |
| `all.am` | `3901750` | all: whether f holds for every item of a list. |
| `amorph` | `f9f613f` | seed: starts the kernel that sits beside it. |
| `bonus.am` | `aa793dd` | bonus: the extra strength every word gains when the term that fired it makes a task true. |
| `buffer.am` | `6669dbe` | buffer: the ring, oldest first, as addresses of terms under tmp/. |
| `chunks.am` | `7ba773b` | chunks: text decomposed into terms, one per non-empty line. A line that is a sound term is kept as that term, any other becomes a string. |
| `codec/json.ts` | `d21bfbb` | codec/json: JSON as data. An object becomes a list of (key value) pairs. |
| `codec/reply.ts` | `9b31db6` | codec/reply: a reply from dev/neural, as a list of (term source, ops it used). JSON in the shape schema.am draws, or false when it is not that. |
| `concat.am` | `ff293b5` | concat: two lists as one. |
| `dev/neural` | `e69de29` | dev/neural |
| `dev/neural.schema` | `e69de29` | dev/neural.schema |
| `dev/stderr` | `e69de29` | dev/stderr |
| `dev/stdin` | `e69de29` | dev/stdin |
| `dev/stdout` | `e69de29` | dev/stdout |
| `doc.am` | `18b1507` | doc: the line a path describes itself with, looked for in its first two lines. |
| `expect.am` | `91a2f1e` | expect: say what will be true once something has landed. (expect '(= (double 2) 4) (learn "double" "(fn (x) (* x 2))")) The claim is evaluated in the tree the effects make. If it is not true, nothing lands and the reply comes back dirty. |
| `experiment.sh` | `2d38d5f` | experiment: gives a copy of the tree tasks one at a time and records how many turns each takes. |
| `fib.am` | `f5ee38c` | fib: the nth Fibonacci number. It refers to itself by name. |
| `fib20.am` | `940d387` | fib20: a value worth caching. |
| `filter.am` | `dde0a2b` | filter: the items f holds for. |
| `fold.am` | `57ace5b` | fold: a list reduced from the left: (fold f start list). |
| `golden.sh` | `8985d16` | golden: every property worth keeping, checked in a scratch copy. Needs node and nothing else. |
| `has.am` | `9349168` | has: whether a list holds an item. |
| `inert.am` | `b7a4935` | inert: whether a term is only a constant. A number, a string or quoted data fires nothing and puts nothing, so as a reply it does nothing. |
| `join.am` | `6c6128b` | join: strings as one, with a separator between. |
| `kernel.ts` | `92d4b45` | kernel: the evaluator. It needs Node and the files beside it. Nothing here calls git. |
| `law/buffer-fits-window.am` | `2d155c5` | law: the buffer never holds more than window items. |
| `law/buffer-items-exist.am` | `374a56f` | law: every address in the buffer is a term in the tree. |
| `law/host-is-pinned.am` | `5661034` | law: host code is pinned. The kernel, the seed and the codecs are exactly these addresses, and there is no other codec. Changed only from outside, with ./amorph pin. |
| `law/terms-are-sound.am` | `1f237a7` | law: every term in the tree is sound. |
| `learn.am` | `66d9e62` | learn: add a word. (learn "double" "(fn (x) (* x 2))") makes double a name from the next term on. |
| `lines.am` | `edb07d0` | lines: text as a list of lines. |
| `map.am` | `f105057` | map: f of every item. The call to f and the rest of the list are evaluated together, so a map runs in parallel. |
| `not.am` | `7947adf` | not: whether something is false. |
| `nth.am` | `7f66d56` | nth: the item at a position, counting from 0, or false past the end. |
| `out.am` | `1d5e584` | out: write a line to the outside. dev/stdout is a path, and a put to it is streamed out once committed. |
| `procedural.am` | `d60e8ef` | procedural: the words that can be said as an op, without spelling them out. The primitives and forms are innateany other word gets here by firing `threshold` times. Every word in the tree is known and can be said by name, which is how it fires. |
| `prompt.am` | `d7b9a27` | prompt: what is put to dev/neural each turn. It holds only what a reply acts on: terms, laws, devices, tasks and the buffer. Host code, the README and addresses of files are left out, so a change to those does not change the prompt, and a reply already cached for it still answers. A buffer term that reads dev/stdin is shown without its value, so input reaches a reply only by being absorbed. The tree, the source of every term, what is waiting on dev/stdin, the buffer, and whatever bounced last turn. All of it is code, and the reply is one or more terms of the same. |
| `push.am` | `3c89f24` | push: add terms to the buffer. Each binds at tmp/<address of its bytecode>.am, so terms that differ only in variable names share a site, and an item is a name: tmp/<address> evaluates it. The ring keeps the last `window` and the rest leave the tree. |
| `readme.am` | `6beb1fe` | readme: draws README.md from the world as it stands. |
| `replace.am` | `63d2a21` | replace: text with every a turned into b. |
| `schema.am` | `b4d5e8e` | schema: the JSON a reply must be, drawn from procedural memory. A reply is {terms: [...]}. A term is a number, a boolean, {s: text}, {ref: symbol}, a bare list, {op: word, args} for a procedural word, or {name: word, args} for any other word in the tree. |
| `solve.am` | `ac45745` | solve: the reflex that pays for results. A task is a claim at task/<name>.claim that is not yet true. If a term that just landed has made one true, the claim becomes a law, so it stays true, and every word the term fired gains `bonus`. |
| `strengthen.am` | `7ae8a3b` | strengthen: every word a landed term fired gains n. It runs by reflex when a term lands, never from a reply. |
| `tail.am` | `39a6569` | tail: a list without its first item. |
| `threshold.am` | `3d23140` | threshold: how many firings make a word procedural. |
| `tool.am` | `c351e6e` | tool: make a tool. Its source is kept at tool/<file> and it runs outside: (put "dev/<name>" input) hands it the input, and dev/<name> then holds what it wrote. Read that with (text "dev/<name>") in a later function or turn. |
| `try.am` | `f023567` | try: what source comes to, (ok value) or (error message), whether or not it is right. |
| `turn.am` | `f851ad5` | turn: one turn of the loop. The schema and the prompt go to dev/neural, and act handles what comes back. |
| `use.am` | `449bbdb` | use: how many landed terms have fired each word. Written by reflex, never by a reply. |
| `window.am` | `16302de` | window: how many items the buffer holds. |

This file is drawn by `readme.am`, and redrawn every turn.

## Limits

- None of this is proof. Soundness, laws and expectations are checked against the tree as it is, every time. Nothing is proven about inputs that have not occurred. [Bend](https://github.com/bendlang/bend) would give that and is not used.
- Fibres overlap in evaluation only. They land one at a time, and a tool or the model is waited on in turn.
- A turn runs whatever came back from `dev/neural`. It cannot change host code, but a reply may write a tool, and a tool is a program that runs outside with the permissions of whoever ran it. Nothing is committed for you, so `git diff` shows what a turn did.
- A law added by a turn binds every later turn. One that cannot stay true stops the loop until it is removed by hand.
- Only the reply is structured. The prompt is still source text.
- A word fires when a flight reads it, including through other words. One call to `absorb` strengthens everything `absorb` is built from.
- Content is read whole, and every file in the tree is read and hashed at start.
