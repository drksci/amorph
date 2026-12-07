// kernel: the evaluator. It needs Node and the files beside it. Nothing here calls git.
// body: this is organism/kernel.ts grown by what doc/life.md and doc/primitives.md ask for, marked `body:` where it differs: units, swap, rule 2,
// the live loop and its devices, the ledger. The organism keeps its own kernel, so its experiments replay unchanged.
import { AsyncLocalStorage } from 'node:async_hooks';
import { spawn } from 'node:child_process';
import { createHash } from 'node:crypto';
import { appendFile, mkdir, mkdtemp, readdir, readFile, rename, rm, writeFile } from 'node:fs/promises';
import { stripTypeScriptTypes } from 'node:module';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { Readable, type Writable } from 'node:stream';

type Bytes = AsyncIterable<Uint8Array>;
type Sym = { sym: string };
type Blob = { blob: string };
type Closure = { n: number; body: Code; env: Value[] };
type Value = number | string | boolean | Sym | Blob | Closure | Function | Bytes | Value[];
type Code = any[];
type Trace = Record<string, string | null>;
type Ctx = { trace: Trace; stack: string[] };
type Result = { value: Value; deps: Trace; key?: string; text?: string; hit?: boolean };

const fail = (m: string): never => { throw new Error(m); };

// A device that has not answered within ms is killed, and the call fails.
// body: with a signal the device is cuttable: it runs as its own process group, and when the signal fires the group is told to end (TERM, then KILL)
// and the call fails with 'cut' (doc/pulse.md).
function exec(cmd: string, args: string[], input: string | Bytes = '', env = {}, sink?: Writable, ms?: number, signal?: AbortSignal): Promise<string> {
  return new Promise((resolve, reject) => {
    if (signal?.aborted) return reject(new Error('cut'));
    const child = spawn(cmd, args, { env: { ...process.env, ...env }, stdio: ['pipe', 'pipe', 'pipe'], detached: !!signal });
    const cut = () => {
      const group = (sig: NodeJS.Signals) => { try { process.kill(-child.pid!, sig); } catch {} };
      group('SIGTERM'); setTimeout(() => group('SIGKILL'), 200);
      child.stdout.destroy(); child.stderr.destroy();
      reject(new Error('cut'));
    };
    signal?.addEventListener('abort', cut, { once: true });
    child.on('close', () => signal?.removeEventListener('abort', cut));
    const out: Buffer[] = [], err: Buffer[] = [];
    child.stdin.on('error', () => {});
    if (typeof input === 'string') child.stdin.end(input); else Readable.from(input).pipe(child.stdin);
    if (sink) child.stdout.pipe(sink, { end: false }); else child.stdout.on('data', d => out.push(d));
    child.stderr.on('data', d => err.push(d));
    const timer = ms ? setTimeout(() => {
      child.kill('SIGKILL');
      if (signal) try { process.kill(-child.pid!, 'SIGKILL'); } catch {}
      child.stdout.destroy();
      child.stderr.destroy();
      reject(new Error(`timed out after ${ms} ms`));
    }, ms) : undefined;
    child.on('error', e => { clearTimeout(timer); reject(e); });
    child.on('close', code => {
      clearTimeout(timer);
      if (code) reject(new Error(Buffer.concat(err).toString().trim() || `${cmd} ${args[0]} failed`));
      else resolve(Buffer.concat(out).toString());
    });
  });
}

// ---- the store: files, named by path and addressed by content ----
// The world is the files beside the kernel: path -> the address of its content, the same
// address git would give that blob. Keeping the tree, sharing it and going back in time are
// git's job, as for any codebase. Running it is not. Whatever is derived or local, the caches
// and the wiring of devices, lives in .amorph, which is not part of the world. Nothing whose
// name starts with a dot is: hidden files and folders belong to tools, not to the tree.
const root = import.meta.dirname, local = join(root, '.amorph');
// Limits are defaults, overridden key by key by .amorph/limits.json. That file is outside the
// world, so no term can change it.
const limits = {
  steps: 50000, deviceMs: 120000, neuralCalls: 8, neuralPerDay: 100, replyBytes: 1000000,
  // body: the endowment, in micro-dollars, and when the live loop stops: think calls, calls with nothing paid, Opus calls, micro-dollars spent on calls
  energy: 15000, calls: 100, hungry: 15, opus: 4, spend: 50000, back: 1000, cut: 20000,
  ...JSON.parse(await readFile(join(local, 'limits.json'), 'utf8').catch(() => '{}')),
};
// Evaluation is cut off by a count of function applications, not a timer, so the same term fails
// at the same point every time. Each flight, and each run by hand, has its own count.
const budget = new AsyncLocalStorage<{ left: number }>();
// body: the signal that cuts what is being evaluated: a flight's, or a race branch's. A cut evaluation stops at its next application and its devices are killed.
const cutting = new AsyncLocalStorage<AbortSignal>();
const address = (b: Buffer) => createHash('sha1').update(`blob ${b.length}\0`).update(b).digest('hex');
const blobHash = (s: string) => address(Buffer.from(s));
const content: Record<string, Buffer> = {};
async function store(made: string | Buffer | Bytes) {
  const parts: Buffer[] = [];
  if (typeof made === 'string' || Buffer.isBuffer(made)) parts.push(Buffer.from(made));
  else for await (const part of made) parts.push(Buffer.from(part));
  const bytes = Buffer.concat(parts), hash = address(bytes);
  content[hash] = bytes;
  return hash;
}
const world: Record<string, { mode: string; hash: string }> = {};
for (const entry of await readdir(root, { recursive: true, withFileTypes: true })) {
  const p = join(entry.parentPath, entry.name).slice(root.length + 1);
  // body: the launcher and the kernel are the brain stem: they are not in the world, so no name, listing or read reaches them
  if (entry.isFile() && p !== 'amorph' && p !== 'kernel.ts' && !/(^|\/)(\.[^\/]*|node_modules)(\/|$)/.test(p)) world[p] = { mode: '100644', hash: await store(await readFile(join(root, p))) };
}
const blob = async (p: string) => world[p] ? content[world[p].hash].toString() : fail('no such path: ' + p);
const kept = (kind: string, key: string) => readFile(join(local, kind, key), 'utf8').catch(() => null);
const keep = async (kind: string, key: string, text: string) => {
  await mkdir(join(local, kind), { recursive: true });
  await writeFile(join(local, kind, key), text);
};
let digest: string | null = null;
const now = (p: string) => p === ''
  ? (digest ??= blobHash(Object.keys(world).sort().map(k => k + ' ' + world[k].hash).join('\n')))
  : world[p]?.hash ?? null;

// ---- source <-> data ----
const S = (sym: string): Sym => ({ sym });
const isObj = (x: any) => x !== null && typeof x === 'object';
const isSym = (x: any): x is Sym => isObj(x) && 'sym' in x;
const isBlob = (x: any): x is Blob => isObj(x) && 'blob' in x;
const isFn = (x: any) => typeof x === 'function' || (isObj(x) && 'body' in x);
const isBytes = (x: any): x is Bytes => isObj(x) && Symbol.asyncIterator in x;

function readAll(src: string): Value[] {
  const t = (src.match(/"(?:[^"\\]|\\.)*"|[()']|;[^\n]*|[^\s()';"]+/g) || []).filter(x => x[0] !== ';');
  let i = 0;
  const one = (): Value => {
    const x = t[i++];
    if (x === undefined) fail('unexpected end of source');
    if (x === ')') fail('unexpected )');
    if (x === "'") return [S('quote'), one()];
    if (x === '(') {
      const list: Value[] = [];
      while (t[i] !== ')') { if (i >= t.length) fail('missing )'); list.push(one()); }
      i++;
      return list;
    }
    if (x[0] === '"') return JSON.parse(x.replace(/\n/g, '\\n').replace(/\t/g, '\\t'));
    if (/^-?\d+(\.\d+)?$/.test(x)) return Number(x);
    if (/^#[0-9a-f]{40}$/.test(x)) return { blob: x.slice(1) };
    return x === 'true' ? true : x === 'false' ? false : S(x);
  };
  const all: Value[] = [];
  while (i < t.length) all.push(one());
  return all;
}
const read = (src: string): Value => { const all = readAll(src); return all.length === 1 ? all[0] : fail('expected one term, found ' + all.length); };
const show = (x: Value): string => typeof x === 'string' ? JSON.stringify(x)
  : Array.isArray(x) ? '(' + x.map(show).join(' ') + ')'
  : isSym(x) ? x.sym : isBlob(x) ? '#' + x.blob : isFn(x) ? '<fn>' : isBytes(x) ? '<bytes>' : String(x);

// ---- codecs: what a path's bytes mean, chosen by its extension ----
// Three are built in: text, .am (a term, decoded by evaluating it) and .ts (host code, decoded
// by importing it). Every other codec is a blob in the world at codec/<ext>.ts, loaded the first
// time that extension is met. A path with no codec is opaque: its value is a handle, and the
// bytes are never read. They stream through when the handle is printed and are reused on a put.
type Codec = { decode(text: string, stack: string[]): Result | Promise<Result>; encode(v: Value): string };
const plain = (f: (s: string) => any) => async (s: string) => ({ value: await f(s), deps: {} });
const text: Codec = { decode: plain(s => s), encode: show };
const builtin: Record<string, Codec> = {
  // body: a unit (u name contract impl) means its impl. There is no host code beyond this kernel: a .ts, or a codec/ in the
  // tree, would run outside it and could write the ledger, so it is refused.
  am: { decode: (s, stack) => evaluate(implOf(s), stack), encode: v => show(v) + '\n' },
  ts: { decode: () => fail('refused: host code'), encode: show },
  '': text, md: text, txt: text, js: text, sh: text,
};
async function codecOf(p: string, ctx: Ctx): Promise<Codec | undefined> {
  const ext = /\.([^./]+)$/.exec(p)?.[1] ?? '', home = `codec/${ext}.ts`;
  if (builtin[ext]) return builtin[ext];
  ctx.trace[home] = now(home);
  return world[home] ? fail('refused: host code ' + home) : undefined;
}
// body: a unit, if the source is one
const unitOf = (s: string) => {
  try { const x = read(s) as any[]; return Array.isArray(x) && x.length === 4 && isSym(x[0]) && x[0].sym === 'u' ? { name: show(x[1]), contract: x[2], impl: x[3] } : null; } catch { return null; }
};
const implOf = (s: string) => { const u = unitOf(s); return u ? show(u.impl) : s; };

// ---- source -> bytecode ----
// Names become positions, so two terms that differ only in variable names are one blob.
function compile(x: Value, scope: string[] = []): Code {
  if (isSym(x)) {
    const i = scope.lastIndexOf(x.sym);
    return i >= 0 ? ['v', scope.length - 1 - i] : x.sym in prims ? ['p', x.sym] : ['@', x.sym];
  }
  if (!Array.isArray(x) || !x.length) return ['k', x];
  const head = isSym(x[0]) && !scope.includes(x[0].sym) ? x[0].sym : null;
  const [, a, b] = x as any[];
  if (head === 'quote') return x.length === 2 ? ['k', a] : fail('quote takes one thing');
  if (head === 'fn' && !(x.length === 3 && Array.isArray(a) && a.every(isSym))) fail('fn is (fn (names) body)');
  if (head === 'let' && !(x.length === 3 && Array.isArray(a) && a.length === 2 && isSym(a[0]))) fail('let is (let (name value) body)');
  if (head === 'if' && x.length !== 3 && x.length !== 4) fail('if is (if test then else)');
  // body: (par e1 e2 ...) is a special form: its parts are compiled, not evaluated first, and run() starts them all at once
  if (head === 'par') return ['par', ...x.slice(1).map(e => compile(e, scope))];
  // body: (race e1 e2 ...) starts them all at once too, and is the first value that is not false; the rest are cut
  if (head === 'race') return ['race', ...x.slice(1).map(e => compile(e, scope))];
  if (head === 'fn') return ['fn', (x[1] as Sym[]).length, compile(x[2], [...scope, ...(x[1] as Sym[]).map(s => s.sym)])];
  if (head === 'let') return compile([[S('fn'), [(x[1] as Value[])[0]], x[2]], (x[1] as Value[])[1]], scope);
  if (head === 'if') return ['if', ...x.slice(1).map(e => compile(e, scope))];
  return ['ap', ...x.map(e => compile(e, scope))];
}

// ---- bytecode, before it runs ----
// Sound means it could be a thought at all: it compiled, every name exists, and every call of a
// function known by name or written in place has the right number of arguments. Not a type system.
async function check(c: Code, ctx: Ctx): Promise<void> {
  if (c[0] === '@') {
    for (const p of places(c[1])) ctx.trace[p] = now(p);
    if (!where(c[1])) fail('unknown name: ' + c[1]);
  }
  if (c[0] === 'ap') {
    const found = c[1][0] === '@' ? where(c[1][1]) : undefined;
    const f = found?.endsWith('.am') ? compile(read(implOf(await blob(found)))) : c[1];
    if (f[0] === 'fn' && f[1] !== c.length - 2) fail(`${c[1][0] === '@' ? c[1][1] : 'that fn'} takes ${f[1]}, was given ${c.length - 2}`);
  }
  for (const part of c[0] === 'fn' ? [c[2]] : c[0] === 'if' || c[0] === 'ap' || c[0] === 'par' || c[0] === 'race' ? c.slice(1) : []) await check(part, ctx);
}

// ---- bytecode -> value ----
// Everything awaits. The parts of a call are evaluated together, so the names it needs load in parallel.
async function run(c: Code, env: Value[], ctx: Ctx): Promise<Value> {
  switch (c[0]) {
    case 'k': return c[1];
    case 'v': return env[env.length - 1 - c[1]];
    case 'p': return prims[c[1]];
    case '@': return name(c[1], ctx);
    case 'fn': return { n: c[1], body: c[2], env };
    case 'if': return (await run(c[1], env, ctx)) !== false ? run(c[2], env, ctx) : c[3] ? run(c[3], env, ctx) : false;
    // body: par. The branches run concurrently, in order of result. What they share is safe because each touch is synchronous or idempotent:
    // the step budget (one store; `--left` is atomic between awaits, so the branches draw from one count, and the count a run ends at is the same
    // however they interleave), ctx.trace (keyed writes of the same tree's hashes), `live` and the memo (same key, same bytes), the ledger (enter() is
    // synchronous; only the order of rows from uncached sh runs follows which finishes first, so par is for work whose order the ledger need not keep).
    // A branch that fails rejects the whole par at once; the others run on and their results are dropped. Not safe, so not allowed: nothing found.
    case 'par': { const b = budget.getStore(); nodes++; if (b && --b.left < 0) fail('evaluation limit reached'); return Promise.all(c.slice(1).map((x: Code) => run(x, env, ctx))); }
    // body: race. The branches start together; the first value that is not false is the race's, and at that moment the others are cut: they stop
    // at their next application, their sh runs are killed and charged for the seconds they ran (a `cut` row), and nothing of them is kept. A branch
    // that is false, or fails, has lost; when all have lost the race is false. Branches only look (sh works in throwaway copies), so cutting one
    // leaves no mark. A race inside a race, or inside a flight, is cut with it. Which branch wins may depend on time: a race is for candidates
    // any of which will do, and what the winner claims is checked again where it lands.
    case 'race': {
      const b = budget.getStore(), outer = cutting.getStore(), ac = new AbortController(), stop = () => ac.abort();
      nodes++;
      if (b && --b.left < 0) fail('evaluation limit reached');
      if (outer?.aborted) fail('cut');
      outer?.addEventListener('abort', stop, { once: true });
      return new Promise<Value>(resolve => {
        let left = c.length - 1;
        const end = (v: Value) => { outer?.removeEventListener('abort', stop); resolve(v); stop(); };
        if (!left) end(false);
        for (const x of c.slice(1)) cutting.run(ac.signal, () => run(x, env, ctx)).then(v => v, () => false).then(v => { if (v !== false) end(v); else if (!--left) end(false); });
      });
    }
    default: {
      const b = budget.getStore();
      nodes++;
      if (b && --b.left < 0) fail('evaluation limit reached');
      if (cutting.getStore()?.aborted) fail('cut');
      const [f, ...a] = await Promise.all(c.slice(1).map(x => run(x, env, ctx)));
      return apply(f, a, ctx);
    }
  }
}
const apply = (f: Value, a: Value[], ctx: Ctx): Value | Promise<Value> => typeof f === 'function' ? f(ctx, ...a)
  : isFn(f) ? run((f as Closure).body, [...(f as Closure).env, ...a], ctx) : fail('not a function: ' + show(f));

// A free symbol is a name in the world: the term at name.am.
const places = (n: string) => [n + '.am'];
const where = (n: string) => places(n).find(p => world[p]);
function name(n: string, ctx: Ctx) {
  for (const p of places(n)) {
    if (world[p]) return get(p, ctx);
    ctx.trace[p] = null;
  }
  return fail('unknown name: ' + n);
}

// A path is loaded when evaluation reaches it, once per run, and lands in the caller's trace.
const live: Record<string, Promise<Result>> = {};
async function get(p: string, ctx: Ctx): Promise<Value> {
  if (!world[p]) fail('no such path: ' + p);
  if (ctx.stack.includes(p)) fail('cycle through ' + p);
  ctx.trace[p] = world[p].hash;
  const codec = await codecOf(p, ctx);
  if (!codec) return { blob: world[p].hash };
  const loaded = await (live[p] ??= blob(p).then(s => codec.decode(s, [...ctx.stack, p])));
  Object.assign(ctx.trace, loaded.deps);
  return loaded.value;
}

// Evaluation is pure, so a value is cached under its bytecode hash together with the trace
// that produced it. A later run checks the trace against the tree and loads nothing else.
const pure = (x: Value): boolean => Array.isArray(x) ? x.every(pure) : !isObj(x) ? typeof x !== 'function' : isSym(x) || isBlob(x);
async function evaluate(src: string, stack: string[] = []): Promise<Result> {
  const code = compile(read(src)), text = JSON.stringify(code);
  const key = blobHash(text);
  const memo = await kept('memo', key);
  if (memo) {
    const m = JSON.parse(memo);
    if (Object.entries(m.deps).every(([p, h]) => now(p) === h)) return { value: read(m.value), deps: m.deps, key, text, hit: true };
  }
  const ctx: Ctx = { trace: {}, stack };
  const value = await run(code, [], ctx);
  if (pure(value)) await keep('memo', key, JSON.stringify({ deps: ctx.trace, value: show(value) }));
  return { value, deps: ctx.trace, key, text, hit: false };
}

const P = (f: Function) => (_: Ctx, ...a: Value[]) => f(...a);
const fold = (f: (a: number, b: number) => number) => (_: Ctx, ...a: number[]) => a.reduce(f);
const prims: Record<string, Function> = {
  // numbers and comparison
  '+': fold((a, b) => a + b), '-': fold((a, b) => a - b), '*': fold((a, b) => a * b),
  '<': P((a: number, b: number) => a < b), '=': P((a: Value, b: Value) => show(a) === show(b)),
  // lists and strings: just enough to build the rest, which lives in the tree as terms
  list: P((...a: Value[]) => a), par: P((...a: Value[]) => a), race: P((...a: Value[]) => a.find(x => x !== false) ?? false), cons: P((a: Value, l: Value[]) => [a, ...l]), head: P((l: Value[]) => l[0] ?? false),
  len: P((l: Value[] | string) => l.length), slice: P((s: string, a: number, b?: number) => s.slice(a, b)),
  str: P((...a: Value[]) => a.map(x => typeof x === 'string' ? x : show(x)).join('')),
  split: P((s: string, by: string) => s.split(by)),
  // code as data
  show: P(show), read: P(read), code: P((x: Value) => JSON.stringify(compile(x))),
  // body: a node (u name contract impl) evaluates to the value of its impl
  eval: (ctx: Ctx, x: Value) => run(compile(Array.isArray(x) && x.length === 4 && isSym(x[0]) && x[0].sym === 'u' ? x[3] : x), [], ctx),
  // body: (lean "source") is the source: Lean is a foreign text, always a string leaf inside this form; its checking is rule 2's
  lean: P((src: Value) => src),
  // sound is true, or the reason this source cannot be a thought.
  sound: async (ctx: Ctx, src: string) => {
    try { await check(compile(read(src)), ctx); return true; } catch (e: any) { return e.message; }
  },
  // trace runs source that may be wrong and returns what it came to, (ok value) or (error message),
  // beside every path it read on the way.
  trace: async (ctx: Ctx, src: string) => {
    const f = await flight(src);
    Object.assign(ctx.trace, f.trace);
    return [f.error ? [S('error'), f.error] : [S('ok'), f.value!], Object.keys(f.trace).filter(p => p).sort()];
  },
  // terms is the terms of a reply, each as source. A reply that does not parse stays whole.
  terms: P((src: string) => { try { return readAll(src).map(show); } catch { return [src]; } }),
  address: P((s: string) => blobHash(s)),
  // decode reads text through a codec, as get does for a path.
  decode: async (ctx: Ctx, ext: string, text: string) => {
    const codec = await codecOf('.' + ext, ctx);
    return codec ? (await codec.decode(text, ctx.stack)).value : fail('no codec for ' + ext);
  },
  prims: () => Object.keys(prims).sort(),
  // body: (sh "command") runs in a throwaway copy of the work tree and is (code output); what it writes goes with the copy (doc/tools.md)
  sh: async (ctx: Ctx, cmd: string) => { ctx.trace[''] = now(''); const r = await shRun(typeof cmd === 'string' ? cmd : fail('sh takes a command string')); return [r.code, r.out]; },
  // the world
  // body: names, text and hash speak of units by name (name.am), and an address is a #literal. There is no put.
  names: (ctx: Ctx, under = '') => { ctx.trace[''] = now(''); return Object.keys(world).sort().map(p => p.replace(/\.am$/, '')).filter(n => n.startsWith(under)); },
  get: (ctx: Ctx, p: string) => get(p, ctx),
  text: (ctx: Ctx, n: string) => { const p = pathOf(n); ctx.trace[p] = now(p); return blob(p); },
  hash: (ctx: Ctx, n: string) => { const p = pathOf(n), h = (ctx.trace[p] = now(p)); return h ? { blob: h } : false; },
  // body: at reads, it does not run: a name gives the unit's term, a prefix ending in / (or "") the directory's ((child #address) ...),
  // an #address the term kept there (or its text, if it is not one term). Running is eval.
  at: async (ctx: Ctx, x: Value) => {
    const term = (t: string) => { try { return read(t); } catch { return t; } };
    if (isBlob(x)) return term(content[x.blob]?.toString() ?? await kept('blob', x.blob) ?? fail('no node at #' + x.blob));
    if (typeof x !== 'string') return fail('at takes a name, a directory or an #address');
    if (x === '' || x.endsWith('/')) { ctx.trace[''] = now(''); return (await listing(x)).list; }
    const p = world[x + '.am'] ? x + '.am' : world[x] ? x : fail('no such node: ' + x);
    ctx.trace[p] = now(p);
    return term(await blob(p));
  },
  swap: P((...a: Value[]) => a.length >= 2 && a.length <= 4 ? [S('swap'), ...a] : fail('swap is (swap name was contract impl), (swap name was impl) or (swap name was)')),
  think: P((path: string, model: string, code: Value) => [S('think'), path, model, typeof code === 'string' ? code : show(code)]),
  verify: (ctx: Ctx, n: string, c: Value, impl: Value) => { ctx.trace[''] = now(''); return verify(n, c, impl); },
  energy: async (ctx: Ctx) => (await mirror(ctx)).energy,
  clock: async (ctx: Ctx) => (await mirror(ctx)).clock,
  touched: async (ctx: Ctx) => (await mirror(ctx)).touched ?? [],  // (name tick): the call at which a reply last touched each unit
  price: async (ctx: Ctx, m: string) => (await priceOf(m, ctx)).slice(2),
  // fibre starts evaluating a term now and returns it in flight; see step for how it lands.
  fibre: (_: Ctx, src: string, landed: Value, bounced: Value) => [S('fibre'), src, landed, bounced, flight(src)],
  fail: P((why: string) => fail(why)),
};

// ---- value -> mutation ----
// A term cannot write. It returns (put path content) values and step applies them, in order,
// all or nothing, wherever they sit in the value. A function, as content or standing among the
// puts, is called in the world the earlier puts made. Content false removes the path.
// A string or a byte stream is stored as it is, a handle is reused, anything else goes through the codec.
// dev/stdin and dev/stdout are paths like any other, so what is heard and said is content-addressed
// and in history. They are also wired outward: send streams the outside into dev/stdin, and a put
// to dev/stdout is streamed to the process's stdout once its commit exists, and dev/stderr likewise.
// Every other dev/<name> goes out and comes back: what is put there is handed to whatever is
// connected, and the path then holds the reply. Evaluation itself never leaves the tree.
// dev/neural is connected by a file in .amorph, which is not part of the world, so nothing
// in the world can read what it is that answers. Its replies are cached under the
// address of what was put, for good: the same prompt is never sent twice.
// Any other device is a program wired in .amorph/dev/<name>, which runs outside with what was put on stdin.
const isPut = (x: Value): x is Value[] => Array.isArray(x) && x.length === 3 && isSym(x[0]) && x[0].sym === 'put';
const calls = { neural: 0 };
// dev/lean sends a Lean command to one long-running `lake exe repl`, started when first needed in
// lean/ (or $AMORPH_LEAN_DIR). Every command runs in the same base environment, which has
// `import Amorph` and a heartbeat cap, so commands do not leak into each other. Words that would
// escape totality or the sandbox are refused before the REPL sees them. Lean is deterministic for
// a fixed toolchain, so a reply is kept under the hash of the command and never computed twice.
// A call that outruns deviceMs kills the REPL; the next call starts a fresh one.
const leanBanned = /(?<![\w#])(partial|unsafe|sorry|axiom|IO)(?!\w)|#exit/;
let repl: { send: (cmd: object) => Promise<any>; stop: () => void; base: number } | null = null;
let leanQueue: Promise<unknown> = Promise.resolve();
async function leanStart() {
  const dir = process.env['AMORPH_LEAN_DIR'] || join(root, 'lean'), lake = join(process.env['HOME'] ?? '', '.elan/bin/lake');
  if (!(await readdir(dir).catch(() => null)) || !(await readFile(lake).catch(() => null))) fail(`dev/lean: no Lean toolchain (needs ${lake} and ${dir})`);
  const child = spawn(lake, ['exe', 'repl'], { cwd: dir, env: { ...process.env, PATH: `${dirname(lake)}:${process.env['PATH']}` }, stdio: ['pipe', 'pipe', 'pipe'] });
  // The REPL must not keep the kernel alive, and must not outlive it.
  child.unref();
  for (const pipe of [child.stdin, child.stdout, child.stderr]) (pipe as any).unref?.();
  process.once('exit', () => child.kill('SIGKILL'));
  let buf = '', wake: (() => void) | null = null;
  child.stdout.on('data', d => { buf += d; wake?.(); });
  child.stderr.on('data', () => {});
  child.on('error', () => {});
  const send = async (cmd: object) => {
    child.stdin.write(JSON.stringify(cmd) + '\n\n');
    let at: number;
    while ((at = buf.indexOf('\n\n')) < 0) {
      if (child.exitCode !== null) fail('dev/lean: the REPL exited');
      await new Promise<void>(r => { wake = r; child.once('exit', r); });
    }
    const text = buf.slice(0, at); buf = buf.slice(at + 2);
    return JSON.parse(text);
  };
  const stop = () => { child.kill('SIGKILL'); repl = null; };
  const first = await send({ cmd: 'import Amorph\nset_option maxHeartbeats 200000' });
  if (typeof first.env !== 'number') { stop(); fail('dev/lean: could not load Amorph: ' + JSON.stringify(first)); }
  return { send, stop, base: first.env as number };
}
async function lean(sent: string | Bytes) {
  let cmd = '';
  if (typeof sent === 'string') cmd = sent; else for await (const part of sent) cmd += Buffer.from(part).toString();
  const banned = cmd.match(leanBanned);
  if (banned) return JSON.stringify({ error: `refused: ${banned[1] ?? banned[0]} is not allowed in Lean words` });
  const key = blobHash(cmd), cached = await kept('lean', key);
  if (typeof cached === 'string') return cached;
  const run = async () => {
    let timer: NodeJS.Timeout | undefined;
    try {
      const work = (async () => { repl ??= await leanStart(); return repl.send({ cmd, env: repl.base }); })();
      work.catch(() => {});
      const reply = await Promise.race([work, new Promise<never>((_, no) => { timer = setTimeout(() => no(new Error(`dev/lean: timed out after ${limits.deviceMs} ms`)), limits.deviceMs); })]);
      return JSON.stringify(reply, null, 1);
    } catch (e) { repl?.stop(); throw e; } finally { clearTimeout(timer); }
  };
  const turn = leanQueue.then(run, run);
  leanQueue = turn.catch(() => {});
  const reply = await turn;
  await keep('lean', key, reply);
  return reply;
}
// body: dev/sh. The work tree is .amorph/tree, a git repo (tag base is the base commit) the world's author sets up; it is the base plus the impls of
// the filled sh contracts, applied as paid. .amorph/dev/sh is the sandbox: it gets the script on stdin and the directory of a copy in $AMORPH_TREE.
// A reply is kept under (tree commit, script); a run is priced by proc/price/sh per second and counts toward hunger, not calls.
// body: trials are speculative and shared (doc/pulse.md). Two runs of one script on one commit, asked for while the first is still going, are one run.
// A run inside a race or a flight that is cut is killed, charged for the seconds it ran and not kept. Copies are taken while the tree stands still:
// a landing that moves the tree forward waits for the copies being taken, and a copy waits for the move.
const shFlying = new Map<string, Promise<{ code: number; out: string }>>(), copying = new Set<Promise<void>>();
let moving: Promise<void> | null = null;
async function shRun(script: string, apply = false): Promise<{ code: number; out: string }> {
  const tree = join(local, 'tree'), wired = process.env['AMORPH_SH'] || ((await kept('dev', 'sh')) ?? '').trim(), signal = apply ? undefined : cutting.getStore();
  if (!wired) fail('dev/sh is not connected. Put the command that runs it in .amorph/dev/sh');
  if (signal?.aborted) fail('cut');
  while (moving) await moving;
  let still!: () => void;
  const held = new Promise<void>(r => { still = () => { copying.delete(held); r(); }; });
  copying.add(held);
  let key = '';
  try {
    const commit = (await exec('git', ['-C', tree, 'rev-parse', 'HEAD']).catch(() => fail('dev/sh: no work tree at .amorph/tree'))).trim();
    key = blobHash(commit + '\n' + script);
    const cached = apply ? null : await kept('sh', key);
    if (cached) { still(); return JSON.parse(cached); }
  } catch (e) { still(); throw e; }
  const twin = apply ? undefined : shFlying.get(key);
  // the twin may be cut by a race this caller is not in: then this caller runs it itself
  if (twin) { still(); return twin.catch((e: Error) => e.message === 'cut' && !signal?.aborted ? shRun(script) : Promise.reject(e)); }
  const job = (async () => {
    const copy = await mkdtemp(join(tmpdir(), 'amorph-sh-'));
    let t0 = Date.now(), moved = false;
    try {
      await exec('cp', ['-a', tree + '/.', copy]).finally(still);
      t0 = Date.now();
      const raw = await exec('sh', ['-c', `(${wired}) 2>&1; c=$?; printf '\n#exit %s' $c`], script, { AMORPH_TREE: copy }, undefined, limits.deviceMs, signal)
        .catch((e: Error) => e.message === 'cut' ? Promise.reject(e) : `${e.message}\n#exit 124`);
      const at = raw.lastIndexOf('\n#exit '), out = raw.slice(0, at).slice(-4000), r = { code: Number(raw.slice(at + 7)), out };
      if (apply) {
        if (r.code) return r;
        await exec('git', ['-C', copy, 'add', '-A']); await exec('git', ['-C', copy, '-c', 'user.name=amorph', '-c', 'user.email=amorph@localhost', 'commit', '-q', '--allow-empty', '-m', 'paid']);
        while (moving || copying.size) await (moving ?? Promise.all([...copying]));
        moving = (async () => { await rm(tree, { recursive: true, force: true }); await rename(copy, tree); moved = true; })().finally(() => { moving = null; });
        await moving;
        return r;
      }
      await keep('sh', key, JSON.stringify(r));
      await record('sh', -(Date.now() - t0) / 1000 * (await priceOf('sh'))[2], script.split('\n')[0].slice(0, 60));
      return r;
    } catch (e: any) {
      if (e.message === 'cut') await record('cut', -(Date.now() - t0) / 1000 * (await priceOf('sh'))[2], script.split('\n')[0].slice(0, 60));
      throw e;
    } finally { still(); if (!moved) await rm(copy, { recursive: true, force: true }); }
  })();
  if (!apply) { shFlying.set(key, job); job.then(() => shFlying.delete(key), () => shFlying.delete(key)); }
  return job;
}
async function device(name: string, sent: string | Bytes) {
  if (name === 'lean') return lean(sent);
  const wired = process.env['AMORPH_' + name.toUpperCase()] || ((await kept('dev', name)) ?? '').trim();
  if (!wired) fail(`dev/${name} is not connected. Put the command that answers it in .amorph/dev/${name}`);
  // dev/<name>.schema, if there is one, is handed over beside what was put, as the file $AMORPH_SCHEMA.
  const shape = world[`dev/${name}.schema`], shapeFile = join(tmpdir(), `amorph-${process.pid}-schema.json`);
  if (shape) await writeFile(shapeFile, content[shape.hash]);
  const key = name === 'neural' && typeof sent === 'string' ? blobHash(sent + (shape?.hash ?? '')) : null;
  const cached = key && await kept('neural', key);
  if (typeof cached === 'string') return cached;
  // Past here the call is real, and it is counted: per run, and for the model per day in .amorph/ledger.
  const neural = name === 'neural', ledger = join(local, 'ledger');
  if (neural) {
    const recent = (await readFile(ledger, 'utf8').catch(() => '')).split('\n').filter(l => Number(l.split(' ')[0]) > Date.now() - 864e5);
    if (recent.length >= limits.neuralPerDay) fail('dev/neural: daily call limit reached. See .amorph/limits.json');
  }
  if (neural && ++calls.neural > limits.neuralCalls) fail(`dev/${name}: call limit for this run reached`);
  let reply = await exec('sh', ['-c', wired], sent, shape ? { AMORPH_SCHEMA: shapeFile } : {}, undefined, limits.deviceMs).finally(() => rm(shapeFile, { force: true }));
  if (neural) {
    await mkdir(local, { recursive: true });
    await appendFile(ledger, `${Date.now()} ${typeof sent === 'string' ? Buffer.byteLength(sent) : 0} ${Buffer.byteLength(reply)}\n`);
  }
  if (Buffer.byteLength(reply) > limits.replyBytes) fail(`dev/${name}: reply too large`);
  reply = reply.trim().replace(/^```\w*\n|\n```$/g, '');
  if (key) await keep('neural', key, reply);
  return reply;
}
// Laws are terms at law/<name>.am that must evaluate to true. They gate every commit: a step whose
// result breaks one is refused whole, and a step may add a law but never change or remove one.
// A fibre is a term in flight. Fibres made together are evaluated together, each against the
// tree as it stood, and land one at a time. Landing uses the same trace that caching does: if
// anything the fibre read has since changed, it flies again. Then its effects, and (landed fired),
// are enacted as one, where fired is every name the flight read. If it is unsound, fails or breaks a law, nothing of it remains and
// (bounced why) is enacted in its place.
type Flight = { value?: Value; error?: string; trace: Trace };
const isFibre = (x: Value): x is any[] => Array.isArray(x) && x.length === 5 && isSym(x[0]) && x[0].sym === 'fibre';
const flight = (src: string): Promise<Flight> => budget.run({ left: limits.steps }, async () => {
  const ctx: Ctx = { trace: {}, stack: [] };
  try {
    const code = compile(read(src));
    await check(code, ctx);
    return { value: await run(code, [], ctx), trace: ctx.trace };
  } catch (e: any) { return { error: e.message, trace: ctx.trace }; }
});
const reset = (to: typeof world) => {
  for (const k in world) delete world[k];
  for (const k in to) if (to[k]) world[k] = to[k];
  digest = null;
  for (const k in live) delete live[k];
};
async function broken(base: typeof world): Promise<string[]> {
  const out: string[] = [], isLaw = (p: string) => p.startsWith('law/') && p.endsWith('.am');
  for (const p of Object.keys(base).filter(isLaw)) if (world[p]?.hash !== base[p].hash) out.push(p + ' is fixed');
  for (const p of Object.keys(world).filter(isLaw).sort()) {
    const held = await evaluate(await blob(p)).then(r => r.value === true, () => false);
    if (!held) out.push(p.slice(4, -3));
  }
  return out;
}
async function step(value: Value, message: string) {
  const base = { ...world }, said: string[] = [], erred: string[] = [], ctx: Ctx = { trace: {}, stack: [] };
  const enact = async (x: Value): Promise<void> => {
    if (isFn(x)) return typeof x === 'function' || (x as Closure).n ? undefined : enact(await apply(x, [], ctx));
    if (isFibre(x)) {
      let f: Flight = await x[4];
      if (Object.entries(f.trace).some(([p, h]) => now(p) !== h)) f = await flight(x[1]);
      const before = { ...world }, heard = said.length, errs = erred.length;
      // what fired: every term the flight read. The same trace that caches and lands also teaches.
      const fired = Object.keys(f.trace).filter(p => p.endsWith('.am') && !p.startsWith('tmp/') && world[p]).map(p => p.slice(0, -3));
      const why = f.error ? [f.error] : await enact(f.value!).then(() => apply(x[2], [fired], ctx)).then(enact)
        .then(() => broken(base), (e: Error) => [e.message]);
      if (!why.length) return;
      reset(before);
      said.length = heard;
      erred.length = errs;
      return enact(await apply(x[3], [why], ctx));
    }
    if (!isPut(x)) { if (Array.isArray(x)) for (const part of x) await enact(part); return; }
    const [, p, c] = x as [Sym, string, Value];
    let made = isFn(c) ? await apply(c, [], ctx) : c;
    if (made === false) return world[p] ? reset({ ...world, [p]: undefined as any }) : undefined;
    if (!isBlob(made) && typeof made !== 'string' && !isBytes(made)) made = ((await codecOf(p, ctx))?.encode ?? show)(made);
    const dev = /^dev\/(?!stdin$|stdout$|stderr$)([^.]+)$/.exec(p);
    if (dev) made = await device(dev[1], made as string | Bytes);
    const hash = isBlob(made) ? made.blob : await store(made as string | Bytes);
    if (p === 'dev/stdout') said.push(hash);
    if (p === 'dev/stderr') erred.push(hash);
    if (world[p]?.hash !== hash) reset({ ...world, [p]: { mode: world[p]?.mode || '100644', hash } });
  };
  await enact(value);
  const changed = [...new Set([...Object.keys(base), ...Object.keys(world)])].filter(p => base[p]?.hash !== world[p]?.hash);
  const why = changed.length ? await broken(base) : [];
  if (why.length) {
    reset(base);
    process.exitCode = 1;
    return 'refused: ' + why.join('; ');
  }
  const done = changed.length ? await commit(changed, message) : 'nothing changed';
  for (const hash of said) process.stdout.write(content[hash]);
  for (const hash of erred) process.stderr.write(content[hash]);
  spoke ||= said.length > 0;
  return done;
}
let spoke = false;
// A step that lands is written to the files in one go. Until then it exists only in memory.
async function commit(changed: string[], _message: string) {
  for (const p of changed) {
    if (!world[p]) { await rm(join(root, p), { force: true }); continue; }
    await mkdir(dirname(join(root, p)), { recursive: true });
    await writeFile(join(root, p), content[world[p].hash]);
    await keep('blob', world[p].hash, content[world[p].hash].toString());  // body: an address stays runnable after its path moves on
  }
  return changed.join(' ');
}

// ---- body: one struct, one rule, one loop, one cost (doc/life.md) ----
// A unit is the file name.am holding (u name contract impl). everything in the body world is one, but
// the system prompt, the hidden claims, the ledger's mirror, the prices, the laws, the Lean definitions and the record belong to the kernel (see `owned`).
let nodes = 0;
const pathOf = (n: string) => world[n] && !world[n + '.am'] ? n : n + '.am';
const tagged = (x: Value, tag: string, out: any[] = []): any[] => {
  if (Array.isArray(x)) { if (isSym(x[0]) && (x[0].sym === 'swap' || x[0].sym === 'think')) { if (x[0].sym === tag) out.push(x); } else x.forEach(y => tagged(y, tag, out)); }
  return out;
};
// body: the layout is a body's filesystem. dev/ (the devices), proc/ (what the kernel keeps: the ledger, the prices), etc/ (laws, the
// system prompt, the hidden claims), var/log/ (the record), lib/ (the Lean definitions) and want/ (holes to fill) belong to the kernel: no reply
// swaps them, except that a want's hole is filled by a swap that keeps its contract. Everything else is the body's own.
const owned = /^(dev|proc|etc|var\/log|lib|tool)\//;
const termOf = async (p: string, ctx?: Ctx) => { if (ctx) ctx.trace[p] = now(p); return (await evaluate(implOf(await blob(p)))).value as any[]; };
// a directory: its children as ((name #address) ...), a subdirectory (name ends in /) with the address of its own listing, so an address
// changes when anything under it does
async function listing(dir: string): Promise<{ list: Value[]; addr: string }> {
  const kids = new Map<string, string | null>();
  for (const p of Object.keys(world).sort()) {
    const n = p.replace(/\.am$/, '');
    if (!n.startsWith(dir) || n === dir) continue;
    const rest = n.slice(dir.length), i = rest.indexOf('/');
    if (i < 0) kids.set(n, world[p].hash); else if (!kids.has(dir + rest.slice(0, i + 1))) kids.set(dir + rest.slice(0, i + 1), null);
  }
  const list: Value[] = [];
  for (const [n, h] of kids) list.push([n, { blob: h ?? (await listing(n)).addr }]);
  const text = show(list), addr = await store(text);
  await keep('blob', addr, text);
  return { list, addr };
}
const quoteShow = (x: Value) => "'" + show(x);
const isHole = (x: Value) => Array.isArray(x) && x.length === 1 && isSym(x[0]) && x[0].sym === '_';
const leanSrc = (x: Value): string | null => typeof x === 'string' ? x : Array.isArray(x) && x.length === 2 && isSym(x[0]) && x[0].sym === 'lean' && typeof x[1] === 'string' ? x[1] : null;
const base = (n: string) => n.slice(n.lastIndexOf('/') + 1);
// want: a unit under want/ whose impl is a hole until paid; its price is in proc/price/want
const wants = async () => {
  const prices = await termOf('proc/price/want.am'), out: { name: string; price: number; contract: Value; filled: boolean; path: string }[] = [];
  for (const p of Object.keys(world).sort()) if (p.startsWith('want/') && p.endsWith('.am')) {
    const u = unitOf(await blob(p)), name = base(p.slice(0, -3));
    if (u) out.push({ name, price: prices.find(e => show(e[0]) === name)?.[1] ?? fail('no price for ' + name), contract: u.contract, filled: !isHole(u.impl), path: p });
  }
  return out;
};
const priceOf = async (m: string, ctx?: Ctx) => {
  for (const p of Object.keys(world).sort()) if (p.startsWith('proc/price/') && p !== 'proc/price/want.am') {
    const e = await termOf(p, ctx); if (show(e[0]) === m || e[1] === m) return e;
  }
  return fail('no such model: ' + m);
};
// The ledger is outside the world, .amorph/ledger.tsv, one line per debit or credit. proc/ledger.am is its mirror, written by the
// kernel after each reply; energy and clock read only the mirror, so what they return is traced like any path.
const book = { energy: 0, spent: 0, clock: 0, calls: 0, opus: 0, hungry: 0, paid: [] as string[], touched: {} as Record<string, number>, net: {} as Record<string, number> };
const ledgerFile = join(local, 'ledger.tsv');
const enter = (kind: string, n: number, what: string, path = '') => {
  book.energy += n; book.clock += +(kind === 'land'); if (path && n) book.net[path] = (book.net[path] ?? 0) + n;
  if (kind === 'bind' || kind === 'sh') book.hungry++;  // an arrival from a body binder, or an sh run: hunger counts it, calls do not
  if (kind === 'think') { book.spent -= n; book.calls++; book.hungry++; book.opus += +/opus/.test(what); }
  if (kind === 'pay') { book.paid.push(what); book.hungry = 0; }
  if (kind === 'cut' && path) book.spent -= n;  // a thought cut in flight: what it had cost by then is spent, but it is not a call and feeds no hunger
  if (kind === 'touch') book.touched[what] = book.calls;  // the tick of a touch is the count of calls
};
const record = async (kind: string, n: number, what: string, path = '') => { enter(kind, n, what, path); await mkdir(local, { recursive: true }); await appendFile(ledgerFile, `${kind}\t${n}\t${what}${path ? '\t' + path : ''}\n`); };
const mirror = async (ctx: Ctx) => Object.fromEntries((await termOf('proc/ledger.am', ctx)).map(([k, v]) => [k.sym, v]));
const mirrored = async () => reset({ ...world, 'proc/ledger.am': { mode: '100644', hash: await store(
  `(u proc/ledger true '((energy ${Math.round(book.energy * 100) / 100}) (spent ${Math.round(book.spent * 100) / 100}) (clock ${book.clock}) (calls ${book.calls}) (paid (${book.paid.join(' ')})) (touched (${Object.keys(book.touched).filter(n => world[n + '.am']).sort().map(n => `(${n} ${book.touched[n]})`).join(' ')})) (net (${Object.keys(book.net).sort().map(p => `(${p} ${Math.round(book.net[p] * 100) / 100})`).join(' ')}))))\n`) } });
// Rule 2: every contract standing in the tree verifies, or the first that does not, as (contract name why). A contract is a term
// that must be true, or (lean "name : type" case ...), checked by Lean. A want whose impl is still a hole stands under nothing.
// (sh "check" "text"): the impl is a shell script; the contract holds when the script and then the check, run in the work tree, exit 0
const isSh = (c: Value): c is any[] => Array.isArray(c) && isSym(c[0]) && c[0].sym === 'sh' && typeof c[1] === 'string';
const shHolds = async (u: { name: string; contract: Value; impl: Value }): Promise<string | null> => {
  if (typeof u.impl !== 'string') return 'an sh impl is a shell script, a string';
  const r = await shRun(u.impl + '\n' + (u.contract as any[])[1]);
  return r.code ? `exit ${r.code}\n${r.out}` : null;
};
const isLean = (c: Value): c is any[] => Array.isArray(c) && isSym(c[0]) && c[0].sym === 'lean';
// all: every unit; otherwise the body's own, which is what the run counts
async function units(all = false) {
  const out: { name: string; contract: Value; impl: Value; hash: string }[] = [];
  for (const p of Object.keys(world).sort()) if (p.endsWith('.am') && !(all ? /^(proc|var\/log|dev)\// : /^(proc|var\/log|dev|etc|lib|want)\//).test(p)) { const u = unitOf(await blob(p)); if (u) out.push({ ...u, hash: world[p].hash }); }
  return out;
}
// The laws (etc/law/<name>: the law is the contract, nothing under it) are checked on every landing and every verify; the body cannot amend them.
async function standing(only?: string): Promise<Value | null> {
  const us = await units(true), lu = new Map<string, { type: string; impl: string }>(), jobs: any[] = [];
  for (const u of us) if (u.name.startsWith('etc/law/') && u.contract !== true) {
    const f = await flight(show(u.contract));
    if (f.value !== true) return [S('contract'), u.name, f.error ?? `${show(u.contract)} is ${show(f.value!)}`];
  }
  for (const u of us) {
    const c = u.contract;
    if (u.name.startsWith('etc/law/') || u.name.startsWith('lib/') || isHole(u.impl) || c === true) continue;
    if (isSh(c)) {  // one already applied to the work tree was checked when it landed
      if ((!only || only === u.name) && !(await kept('applied', u.hash))) { const why = await shHolds(u); if (why) return [S('contract'), u.name, why]; }
      continue;
    }
    if (isLean(c)) {
      const src = leanSrc(u.impl);
      if (src === null) { if (!only || only === u.name) return [S('contract'), u.name, 'a Lean unit is a string, or (lean "source"), its type "name : type"']; continue; }
      lu.set(base(u.name), { type: c[1], impl: src }); if (!only || only === u.name) jobs.push([u, c]); continue;
    }
    const f = !only || only === u.name ? await flight(show(c)) : { value: true };
    if (f.value !== true) return [S('contract'), u.name, f.error ?? `${show(c)} is ${show(f.value!)}`];
  }
  const prelude = await leanPrelude(us);
  for (const [u, c] of jobs) { const why = await leanCheck(u.name, c, u.hash, lu, prelude); if (why) return [S('contract'), u.name, why]; }
  return null;
}
// One Lean command per contract: the prelude, the Lean units it mentions (and theirs) defined first, then its cases and, for want, the hidden
// claim on mazes drawn from the unit's address. The REPL caches by command, so a contract nothing touched is not checked twice. The prelude is
// assembled from lib/lean/: the maze definitions are already in the library the REPL imports, the others (See, open3, cut3) are defined in front.
const inLibrary = new Set(['Pos', 'Maze', 'fnv', 'step', 'carve', 'look', 'goal', 'ring', 'far', 'walks']);
async function leanPrelude(us: { name: string; impl: Value }[]) {
  const mine = us.filter(u => u.name.startsWith('lib/lean/') && !inLibrary.has(base(u.name)) && leanSrc(u.impl) !== null), out: string[] = [], seen = new Set<string>();
  const visit = (u: { name: string; impl: Value }) => {
    if (seen.has(u.name)) return; seen.add(u.name);
    for (const v of mine) if (v !== u && new RegExp(`(?<![\\w.'])${base(v.name)}(?![\\w'])`).test(leanSrc(u.impl)!)) visit(v);
    out.push(leanSrc(u.impl)! + '\n');
  };
  mine.forEach(visit);
  return 'namespace Amorph.Body\nopen Amorph.Maze Amorph.Tasks\n' + out.join('');
}
async function leanCheck(n: string, c: any[], addr: string, lu: Map<string, { type: string; impl: string }>, prelude: string): Promise<string | null> {
  const ln = base(n);
  if (typeof c[1] !== 'string' || c[1].split(' : ')[0].trim() !== ln) return `the type must start with ${ln} :`;
  const order: string[] = [], seen = new Set<string>(), visit = (m: string) => {
    if (seen.has(m)) return; seen.add(m);
    for (const k of lu.keys()) if (k !== m && new RegExp(`(?<![\\w.'])${k}(?![\\w'])`).test(lu.get(m)!.impl)) visit(k);
    order.push(m);
  };
  visit(ln);
  const claim = n.startsWith('want/') ? (await termOf('etc/claims.am')).find(e => show(e[0]) === ln)?.[1] : undefined;
  const evals = [...c.slice(2).map((k: string) => `#eval decide (${k})`), ...(claim ? [`#eval ${claim} "${addr}"`] : [])];
  const defs = order.map(m => `def ${lu.get(m)!.type} :=\n${lu.get(m)!.impl.split('\n').map(l => '  ' + l).join('\n')}\n`).join('');
  const r = JSON.parse(await lean(prelude + defs + evals.join('\n') + '\nend Amorph.Body\n'));
  if (r.error) return r.error;
  const ms: any[] = r.messages ?? [], bad = ms.find(m => m.severity === 'error'), infos = ms.filter(m => m.severity === 'info');
  if (bad) return `${bad.pos?.line}:${bad.pos?.column} ${String(bad.data).slice(0, 400)}`;
  const miss = evals.findIndex((_, i) => infos[i]?.data !== 'true');
  return miss < 0 ? null : `${evals[miss].slice(6)} is not true`;
}
// verify: whether a unit would verify, tried in the tree and taken back. Trials run one at a time (one inside another runs at once);
// what else a reply evaluates at the same moment may see the trial.
let trials: Promise<unknown> = Promise.resolve();
const inTrial = new AsyncLocalStorage<boolean>();
function verify(n: string, c: Value, impl: Value): Promise<Value> {
  const once = () => inTrial.run(true, async (): Promise<Value> => {
    const base = { ...world };
    if (!/^[A-Za-z][\w-]*(\/[\w-]+)*$/.test(n) || !pure(c) || !pure(impl)) return [S('error'), 'not a unit'];
    if (n.startsWith('want/') && world[n + '.am']) c = unitOf(await blob(n + '.am'))!.contract;  // a want stands under its own contract
    reset({ ...world, [n + '.am']: { mode: '100644', hash: await store(`(u ${n} ${show(c)} ${show(impl)})\n`) } });
    try {
      const why = await standing(n), f = why ? null : await flight(n);
      return why ? [S('error'), why] : f!.error ? [S('error'), f!.error] : [S('ok'), f!.value!];
    } finally { reset(base); }
  });
  if (inTrial.getStore()) return once();
  const turn = trials.then(once, once);
  trials = turn.catch(() => {});
  return turn;
}
// A reply lands whole or not at all. Each swap is compare-and-swap on the unit's address (false: no such unit yet), against the
// tree the earlier swaps of the reply made; a stale one bounces with the address that stands. Then rule 2. Changing or removing
// a contract other than true needs, in the same reply, a unit was/<name>/<old address> whose impl starts with the old contract;
// those are never changed or removed.
async function land(value: Value): Promise<Value | null> {
  const base = { ...world }, amend: [string, string, Value][] = [];
  const why = await (async () => {
    const swaps = tagged(value, 'swap');
    for (const [, n, was, ...rest] of swaps) {
      if (typeof n !== 'string' || !/^[A-Za-z][\w-]*(\/[\w-]+)*$/.test(n) || owned.test(n) || world[n]) return [S('refused'), n];
      const p = n + '.am', cur = world[p]?.hash ?? false, want = isBlob(was) ? was.blob : typeof was === 'string' ? was.replace(/^#/, '') : was;
      if (want !== cur) return [S('stale'), n, cur && { blob: cur }];
      if (cur && n.startsWith('was/')) return [S('refused'), n];
      // body: a want is never made or removed, only filled: its contract stays
      if (n.startsWith('want/') && (!cur || !rest.length || (rest.length === 2 && show(rest[0]) !== show(unitOf(await blob(p))!.contract)))) return [S('refused'), n];
      if (!rest.every(pure)) return [S('refused'), n, 'a unit is data'];
      const old = cur ? unitOf(await blob(p)) : null, contract = rest.length === 2 ? rest[0] : old ? old.contract : true;
      if (old && old.contract !== true && (!rest.length || show(contract) !== show(old.contract))) amend.push([n, cur as string, old.contract]);
      reset({ ...world, [p]: rest.length ? { mode: '100644', hash: await store(`(u ${n} ${show(contract)} ${show(rest.at(-1))})\n`) } : undefined as any });
    }
    for (const [n, a, c] of amend) {
      const w = world[`was/${n}/${a}.am`], u = w && unitOf(content[w.hash].toString());
      if (!(u && Array.isArray(u.impl) && show(u.impl[0]) === show(c))) return [S('amend'), n, `was/${n}/${a}`];
    }
    return swaps.length ? standing() : null;
  })();
  if (why) reset(base);
  return why;
}
// think: what a path is shown goes to the model wired at .amorph/dev/think (or $AMORPH_THINK), with etc/sys as the system
// prompt. A reply is kept under the model and the address of what was sent, with its tokens, so a replay is debited what it cost.
// body: a binder is anything that turns a stimulus into code, and inference is one of them. A body unit named in the model slot answers
// the step itself, (binder prompt) evaluated to the reply's source, at no inference cost; everything after the reply is the same (doc/binding.md).
const bound = async (model: string, prompt: string) => { const f = await flight(`(${model} ${quoteShow(prompt)})`); return { reply: f.error ? '' : typeof f.value === 'string' ? f.value : show(f.value!), error: f.error, trace: f.trace }; };
const isBinder = (m: unknown) => typeof m === 'string' && !!world[m + '.am'] && !/^(proc|dev|var\/log)\//.test(m);
async function think(path: string, model: string, prompt: string) {
  // body: a binder flies like a thought: it is evaluated from launch, beside whatever else is in flight, and its reply waits for its turn to land.
  // What it read is its trace; if that no longer stands when its turn comes it flies again, there, alone (see loop). Its verify trials and the
  // landings take turns (`trials`), so a trial never meets a landing half made.
  // trace: with AMORPH_TRACE_FILE set, every thought or binder run is appended there as a JSON line {path, model, system_len, prompt, reply, hit} (lab/bench/trace.mjs reads them)
  const tr = process.env['AMORPH_TRACE_FILE'], note = (o: object) => tr ? appendFile(tr, JSON.stringify({ path, model, ...o }) + '\n').catch(() => {}) : undefined;
  if (isBinder(model)) { await note({ bound: true, system_len: 0, prompt }); return { ...await bound(model, prompt), prompt, in: 0, out: 0, id: model, hit: false, bound: true, cost: 0 }; }
  const [, id, pin, pout] = await priceOf(model), sys = await blob('etc/sys'), key = blobHash(`${id}\n${sys}\n${prompt}`);
  let rec: any = JSON.parse(await kept('think/' + id, key) ?? 'null');
  const hit = !!rec;
  if (!rec) {
    const wired = process.env['AMORPH_THINK'] || ((await kept('dev', 'think')) ?? '').trim(), f = join(tmpdir(), `amorph-${process.pid}-${key}`);
    if (!wired) fail('dev/think is not connected. Put the command that answers it in .amorph/dev/think');
    await writeFile(f + '.sys', sys);
    const reply = (await exec('sh', ['-c', wired], prompt, { AMORPH_MODEL: id, AMORPH_SYSTEM_FILE: f + '.sys', AMORPH_USAGE_FILE: f + '.use', AMORPH_PATH: path, AMORPH_TRACE_FILE: '',
      // body: a thought cannot cost more than the energy left: the reply is bounded by the tokens energy can pay for, so a starving body thinks
      // shorter, and feels it only as replies that are cut off
      AMORPH_MAX_TOKENS: String(Math.max(16, Math.min(Number(process.env['AMORPH_MAX_TOKENS']) || 8000, Math.floor(book.energy / pout)))) }, undefined, limits.deviceMs, cutting.getStore())
      .finally(() => rm(f + '.sys', { force: true }))).trim().replace(/^```\w*\n|\n```$/g, '');
    const use = / in (\d+) out (\d+)/.exec(await readFile(f + '.use', 'utf8').catch(() => '')); await rm(f + '.use', { force: true });
    rec = { reply, in: use ? +use[1] : Math.ceil(Buffer.byteLength(sys + prompt) / 4), out: use ? +use[2] : Math.ceil(Buffer.byteLength(reply) / 4) };
    await keep('think/' + id, key, JSON.stringify(rec));
  }
  await note({ system_len: sys.length, prompt, reply: rec.reply, hit });
  return { ...rec, id, hit, cost: rec.in * pin + rec.out * pout };
}
// The live loop. turn names the paths to keep in flight; each runs async. Replies are run one at a time, in the order they
// arrive, which is logged to .amorph/arrivals.tsv; with AMORPH_REPLAY=<that log> the same order is kept, so a run replays exactly.
async function loop() {
  for (const l of (await readFile(ledgerFile, 'utf8').catch(() => '')).split('\n').filter(Boolean)) { const [k, n, w, pa] = l.split('\t'); enter(k, Number(n), w, pa); }
  if (!book.calls && !book.energy) await record('endow', limits.energy, 'seed');
  const calls0 = book.calls; book.hungry = 0;  // calls and hunger are counted per run, energy and spend for good
  await mirrored(); await commit(['proc/ledger.am'], '');
  const order = process.env['AMORPH_REPLAY'] ? (await readFile(process.env['AMORPH_REPLAY'], 'utf8')).split('\n').filter(Boolean).map(l => l.split('\t')[1]) : null;
  const flying = new Map<string, Promise<any>>(), models = new Map<string, string>();
  // body: what tick launched and the knife for each flight (doc/pulse.md)
  const born = new Map<string, string>(), knives = new Map<string, AbortController>();
  let seq = 0, stop = '', failing = 0;
  // one at a time with the verify trials: the landing of an arrival, and whatever else changes the tree
  const alone = <T>(f: () => Promise<T>): Promise<T> => { const turn = trials.then(() => inTrial.run(true, f), () => inTrial.run(true, f)); trials = turn.catch(() => {}); return turn; };
  // tick names the living. A flight tick launched and names no longer has lost its reason (its want was paid on another path, its binder is no longer
  // the one to try): it is cut. Its device is killed; a thought is charged what it had surely cost, its input, as a `cut` row under its path, so a race
  // that keeps losing shows in that path's net. A flight a reply launched is its reply's affair and lands. A tick that fails names nothing and cuts nothing.
  const prune = async (steps: any[] | null) => {
    const named = new Set((steps ?? []).map(s => s[1])), lost = steps ? [...born.keys()].filter(p => flying.has(p) && !named.has(p)) : [];
    if (lost.length) await alone(async () => {
      for (const p of lost) {
        const m = models.get(p)!, e = isBinder(m) ? null : await priceOf(m).catch(() => null);
        knives.get(p)!.abort();
        await record('cut', e ? -Math.ceil(Buffer.byteLength(await blob('etc/sys') + born.get(p)!) / 4) * e[2] : 0, e ? e[1] : m, p);
        flying.delete(p); models.delete(p); born.delete(p); knives.delete(p);
      }
      await mirrored(); await commit(['proc/ledger.am'], '');
    });
  };
  const launch = async (steps: any[], tick = false) => {
    for (const [, path, model, prompt] of steps) {
      if (typeof path !== 'string' || !/^[\w-]+(\/[\w-]+)*$/.test(path) || flying.has(path)) continue;
      const device = [...models.values()].filter(m => !isBinder(m)).length + +!isBinder(model);
      stop ||= book.energy <= 0 ? 'energy is 0' : book.calls - calls0 + device > limits.calls ? 'call limit' : book.hungry + flying.size >= limits.hungry ? `${limits.hungry} calls with nothing paid`
        : book.spent >= limits.spend ? 'spend limit' : (await wants()).every(f => book.paid.includes(f.name)) ? 'the field is empty' : '';
      if (stop) return;
      if (/opus/.test(String(model)) && book.opus + [...models.values()].filter(m => /opus/.test(m)).length >= limits.opus) continue;
      models.set(path, String(model)); knives.set(path, new AbortController());
      if (tick) born.set(path, String(prompt)); else born.delete(path);
      flying.set(path, cutting.run(knives.get(path)!.signal, () => think(path, model, prompt)).then(r => ({ path, model, ...r }), (e: Error) => ({ path, model, id: model, error: e.message, in: 0, out: 0, cost: 0 })));
    }
  };
  const turn = async () => { const f = await flight('tick'); return f.error ? null : tagged(f.value!, 'think'); };
  await launch(await turn() ?? [], true);
  while (flying.size) {
    const want = order?.[seq];
    const r = await (want !== undefined ? flying.get(want) ?? fail(`replay: ${want} is not in flight at arrival ${seq + 1}`) : Promise.race(flying.values()));
    flying.delete(r.path); models.delete(r.path); born.delete(r.path); knives.delete(r.path); seq++;
    const thinks: any[] = await alone(async () => {
    // a binder's reply was made against the tree as it stood in flight. If anything it read has changed since, it flies again here, alone, against
    // the tree that stands; the sh trials it repeats are kept under (commit, script), so the second flight is free unless the work tree moved.
    if (r.bound && Object.entries(r.trace as Trace).some(([p, h]) => now(p) !== h)) Object.assign(r, await bound(r.model, r.prompt));
    const base = { ...world }, n0 = nodes;
    let why: Value | null = r.error ? [S('error'), r.error] : null, thinks: any[] = [], value: Value = [], got: Value | null = null;
    // body: a call that failed still counts against the call and hunger limits (at no cost), and three failures in a row stop the run, so a broken wiring cannot spin
    if (r.bound || isBinder(r.model)) await record('bind', 0, r.id, r.path); else { await record('think', -r.cost, r.id, r.path); failing = r.error ? failing + 1 : 0; }
    if (failing >= 3) stop ||= `dev/think failed 3 times in a row: ${r.error}`;
    if (!why) { try { readAll(r.reply); } catch (e: any) { why = [S('read'), e.message]; } }
    if (!why) {
      const f = await flight(`(list ${r.reply}\n)`);
      why = f.error ? [S('error'), f.error] : await land(got = f.value!);
      if (!why) { value = f.value!; thinks = tagged(value, 'think'); }
    }
    await record('nodes', -(nodes - n0) * (await priceOf('node'))[2], r.path, r.path);
    if (!why) { await record('land', 0, r.path, r.path); for (const f of await wants()) if (f.filled && !book.paid.includes(f.name)) await record('pay', f.price, f.name, r.path);
      // body: a landed sh impl moves the work tree forward, once
      for (const u of await units(true)) if (isSh(u.contract) && !isHole(u.impl) && typeof u.impl === 'string' && !(await kept('applied', u.hash)) && !(await shRun(u.impl, true)).code) await keep('applied', u.hash, u.name); }
    // a reply touches each unit it names, or whose #address (old or new, 6 digits or more) it cites, landed or not; the tick is a
    // raw fact, so the body may build on it (what it rehearses, what fades); the kernel orders nothing by it
    const cites = [...(r.reply ?? '').matchAll(/#([0-9a-f]{6,40})/g)].map(m => m[1]);
    if (!r.error) for (const p of [...new Set([...Object.keys(base), ...Object.keys(world)])].sort()) { const n = p.slice(0, -3);
      if (p.endsWith('.am') && !/^(dev|proc|var\/log)\//.test(p) && (new RegExp(`(?<![\\w/-])${n}(?![\\w/-])`).test(r.reply) || [base[p]?.hash, world[p]?.hash].some(h => h && cites.some(a => h.startsWith(a))))) await record('touch', 0, n); }
    // the raw record of the last turn on this path, as data the seed's view shows and the body's own code may read: what was said,
    // what it came to, what it evaluated to (cut at 2000 characters), the units it swapped with their new addresses, the paths then in flight
    const swapped: string[] = why ? [] : [...new Set(tagged(value, 'swap').map(s => s[1] as string))];
    const came = why ? show([S('bounced'), why]) : show([S('landed'), ...swapped.map(S)]);
    // body: var/log/<path> is the raw log of every turn on the path, oldest first, one record to a line, appended by the brain stem and never
    // interpreted (bounded only by limits.back records and limits.cut characters of value). How much of it the body perceives, and how, is
    // the body's own code (the seed view shows the last few, cut short). With only the last record shown the body cycles (JOURNAL E9).
    // body: habituation. A value the log already holds, in full or by address, is recorded as its address, not its content: a perception
    // repeated is dim. To see it again in full the body must bind it somewhere it looks (a sense, its view, a unit of its own).
    const valueHash = got === null ? '' : await store(show(got));
    const logText = world[`var/log/${r.path}.am`] ? await blob(`var/log/${r.path}.am`) : '';
    const seenBefore = got !== null && show(got).length > 40 && (logText.includes(show(got).slice(0, limits.cut)) || logText.includes(valueHash.slice(0, 12)));
    const before = world[`var/log/${r.path}.am`] ? (await blob(`var/log/${r.path}.am`)).split('\n').filter(l => l.startsWith('((said')) : [];
    reset({ ...world, [`var/log/${r.path}.am`]: { mode: '100644', hash: await store(before.slice(-(limits.back - 1)).map(l => l + '\n').join('') + show([[S('said'), r.reply ?? ''], [S('took'), why ? [S('bounced'), why] : S('landed')],
      [S('value'), got === null ? [] : seenBefore ? { blob: valueHash } : show(got).length <= limits.cut ? got : [S('cut'), show(got).slice(0, limits.cut), show(got).length, { blob: valueHash }]],
      [S('effect'), ...swapped.map(n => [S(n), world[n + '.am'] ? { blob: world[n + '.am'].hash } : S('removed')])], [S('paths'), ...[...models].map(([p, m]) => [S(p), m])], [S('energy'), Math.round(book.energy)]]) + '\n') } });
    await mirrored();
    await commit([...new Set([...Object.keys(base), ...Object.keys(world)])].filter(p => base[p]?.hash !== world[p]?.hash), '');
    const us = await units();
    await appendFile(join(local, 'arrivals.tsv'), [seq, r.path, r.id, r.in, r.out, Math.round(r.cost * 1000) / 1000, r.bound ? 'bound' : r.hit ? 'cached' : 'real', came.slice(0, 300).replace(/\s+/g, ' '),
      Math.round(book.energy * 100) / 100, us.length, us.filter(u => u.contract !== true).length, book.paid.length, r.reply ? blobHash(r.reply) : '-'].join('\t') + '\n');
    return thinks;
    });
    await launch(thinks);
    const next = await turn();
    await prune(next); await launch(next ?? [], true);
  }
  console.error(`live: ${seq} replies, ${stop || 'nothing in flight'}; energy ${Math.round(book.energy * 100) / 100}, paid ${book.paid.length}, clock ${book.clock}`);
}

// ---- search: inference is the last operator tried ----
// A task claim shaped (all (fn (c) (= (w args..) expected)) 'cases), where w is a name the tree lacks, is a
// synthesis problem: find a body for w. Terms are built bottom-up, smallest first, over the parameters, the
// constants 0 1 (list), the data primitives, and every function-valued word that does no I/O. Two terms that
// give the same values across the cases are one term, and only the smaller is kept. An error is a value
// like any other. Every bound is a fixed constant, so the search is deterministic and ends. A claim that
// does not fit, or a search that fails, costs nothing but the search, and a failure is recorded under
// .amorph/failed against the vocabulary it failed with, so it is not repeated until the vocabulary grows.
const SEARCH = { candidates: 40000, size: 8, steps: 3000 };
const ERR: Sym = S('error!');
type Leaf = { name: string; arity: number; fnPos: Set<number>; fv: Value };
type Term = { src: string; vec: Value[]; kinds: string };
async function search(claimPath: string) {
  const out = (status: string, extra: object = {}) => ({ status, size: 0, tried: 0, word: '', source: '', ...extra });
  const claim = read(await blob(claimPath)) as any, is = (x: any, s: string) => isSym(x) && x.sym === s;
  if (!(Array.isArray(claim) && claim.length === 3 && is(claim[0], 'all') && Array.isArray(claim[1]) && is(claim[1][0], 'fn') && claim[1][1].length === 1
    && Array.isArray(claim[2]) && is(claim[2][0], 'quote') && Array.isArray(claim[2][1]))) return out('skip');
  const cv = claim[1][1][0].sym, body = claim[1][2], unknown = new Set<string>(), bound = new Set<string>([cv]);
  const walk = (x: any): void => {
    if (isSym(x)) { if (!(x.sym in prims) && !['fn', 'let', 'if', 'quote'].includes(x.sym)) unknown.add(x.sym); return; }
    if (!Array.isArray(x) || is(x[0], 'quote')) return;
    if (is(x[0], 'fn') && Array.isArray(x[1])) x[1].forEach((p: any) => bound.add(p.sym));
    if (is(x[0], 'let') && Array.isArray(x[1]) && isSym(x[1][0])) bound.add(x[1][0].sym);
    x.forEach(walk);
  };
  walk(body);
  const missing = [...unknown].filter(n => !bound.has(n) && !where(n));
  if (missing.length !== 1 || !Array.isArray(body) || body.length !== 3 || !is(body[0], '=')) return out('skip');
  const W = missing[0], mentions = (x: any): boolean => isSym(x) ? x.sym === W : Array.isArray(x) && x.some(mentions);
  const [call, want] = Array.isArray(body[1]) && is(body[1][0], W) ? [body[1], body[2]] : [body[2], body[1]];
  if (!Array.isArray(call) || !is(call[0], W) || mentions(want) || call.slice(1).some(mentions)) return out('skip');
  const cases = claim[2][1] as Value[], at = async (e: Value, q: Value) => {
    const f = await flight(show([[S('fn'), [S(cv)], e], [S('quote'), q]]));
    return f.error ? fail(f.error) : f.value!;
  };
  let args: Value[][], target: Value[];
  try {
    args = await Promise.all(call.slice(1).map((a: Value) => Promise.all(cases.map(q => at(a, q)))));
    target = await Promise.all(cases.map(q => at(want as Value, q)));
  } catch { return out('skip'); }
  // the vocabulary: data primitives, and each word that is a function and reaches no I/O, even through other words
  const reach = (c: any, to: Set<string>): void => {
    if (Array.isArray(c) && c[0] !== 'k') { if ((c[0] === 'p' || c[0] === '@') && typeof c[1] === 'string') to.add(c[1]); c.forEach(x => reach(x, to)); }
  };
  const calledParams = (c: any, depth: number, n: number, to: Set<number>): void => {
    if (!Array.isArray(c) || c[0] === 'k') return;
    if (c[0] === 'fn') return calledParams(c[2], depth + c[1], n, to);
    if (c[0] === 'ap' && c[1][0] === 'v' && c[1][1] - depth < n && c[1][1] >= depth) to.add(n - 1 - (c[1][1] - depth));
    c.forEach(x => calledParams(x, depth, n, to));
  };
  const IO = new Set(['sh', 'put', 'fibre', 'text', 'names', 'get', 'hash', 'decode', 'eval', 'trace', 'sound', 'fail']);
  const codes: Record<string, Code> = {}, uses: Record<string, Set<string>> = {};
  for (const p of Object.keys(world).sort().filter(p => /^[^/]+\.am$/.test(p))) {
    const c = compile(read(await blob(p))), w = p.slice(0, -3);
    if (c[0] === 'fn' && c[1] > 0 && w !== W) { codes[w] = c; reach(c, uses[w] = new Set()); }
  }
  for (let again = true; again;) {
    again = false;
    for (const w in codes) if ([...uses[w]].some(u => IO.has(u) || (u in uses && !codes[u]))) { delete codes[w]; again = true; }
  }
  const data: [string, number][] = [['+', 2], ['-', 2], ['*', 2], ['<', 2], ['=', 2], ['cons', 2], ['head', 1], ['len', 1], ['list', 1], ['slice', 2], ['slice', 3], ['str', 2], ['split', 2], ['if', 3]];
  const leaves: Leaf[] = [...data.map(([name, arity]) => ({ name, arity, fnPos: new Set<number>(), fv: prims[name] ?? false })),
    ...Object.keys(codes).map(name => {
      const fnPos = new Set<number>();
      calledParams(codes[name][2], 0, codes[name][1], fnPos);
      return { name, arity: codes[name][1] as number, fnPos, fv: { n: codes[name][1], body: codes[name][2], env: [] } as Closure };
    })];
  const fnLeaves = leaves.filter((l, i) => l.name !== 'if' && leaves.findIndex(m => m.name === l.name) === i);
  const sig = blobHash(JSON.stringify([SEARCH, leaves.map(l => l.name + l.arity + (world[l.name + '.am']?.hash ?? ''))]));
  const failed = blobHash(blobHash(await blob(claimPath)) + ' ' + sig);
  if (await kept('failed', failed) !== null) return out('cached');
  const key = (vec: Value[]) => vec.map(show).join('\u0001'), goal = key(target), seen = new Set<string>();
  const vals: Term[][] = [[], []], ctx: Ctx = { trace: {}, stack: [] };
  let tried = 0, win: { src: string; size: number } | undefined;
  // what a value is, by kind, per case. A function applied to a kind of argument that has failed three times and never worked is not tried again.
  const kinds = (vec: Value[]) => vec.map(v => v === ERR ? 'e' : Array.isArray(v) ? 'l' : typeof v === 'number' ? 'n' : typeof v === 'string' ? 's' : typeof v === 'boolean' ? 'b' : 'f').join('');
  const misses: Record<string, [number, number]> = {};
  const add = (size: number, src: string, vec: Value[]) => {
    const k = key(vec);
    if (seen.has(k) || vec.every(v => v === ERR)) return;
    seen.add(k);
    vals[size].push({ src, vec, kinds: kinds(vec) });
    if (k === goal && !win) win = { src, size };
  };
  const params = args.map((_, i) => 'p' + i);
  args.forEach((vec, i) => add(1, params[i], vec));
  for (const [src, v] of [['0', 0], ['1', 1], ['(list)', []]] as [string, Value][]) add(1, src, cases.map(() => v));
  const apply1 = async (leaf: Leaf, a: Value[]): Promise<Value> => {
    if (leaf.name === 'if') return a[0] === ERR ? ERR : a[0] !== false ? a[1] : a[2];
    if (a.some(v => v === ERR)) return ERR;
    try {
      const v = await apply(leaf.fv, a, ctx);
      return v === undefined || isFn(v) || (typeof v === 'number' && !Number.isFinite(v)) ? ERR : v;
    } catch { return ERR; }
  };
  for (let s = 2; s <= SEARCH.size && !win; s++) {
    vals[s] = [];
    for (const f of leaves) {
      const pick = async (i: number, left: number, chosen: Term[]): Promise<void> => {
        if (win || tried >= SEARCH.candidates) return;
        if (i === f.arity) {
          if (left) return;
          const shape = misses[f.name + f.arity + chosen.map(t => t.kinds).join('|')] ??= [0, 0];
          if (shape[0] >= 3 && !shape[1]) return;
          tried++;
          const vec: Value[] = [];
          // one count for the candidate, so one that never ends fails at the same point every time
          await budget.run({ left: SEARCH.steps }, async () => { for (let k = 0; k < cases.length; k++) vec.push(await apply1(f, chosen.map(t => t.vec[k]))); });
          vec.every(v => v === ERR) ? shape[0]++ : shape[1]++;
          return add(s, `(${f.name} ${chosen.map(t => t.src).join(' ')})`, vec);
        }
        if (f.fnPos.has(i)) { if (left > f.arity - i - 1) for (const g of fnLeaves) await pick(i + 1, left - 1, [...chosen, { src: g.name, vec: cases.map(() => g.fv), kinds: 'f' }]); return; }
        for (let z = 1; z <= left - (f.arity - i - 1); z++) for (const t of vals[z]) await pick(i + 1, left - z, [...chosen, t]);
      };
      await pick(0, s - 1, []);
    }
  }
  if (!win) { await keep('failed', failed, `${claimPath} ${tried}\n`); return out('none', { tried, word: W }); }
  const source = `(fn (${params.join(' ')}) ${win.src})`;
  return out('found', { size: win.size, tried, word: W, source });
}

// ---- the verbs ----
const [verb, ...rest] = process.argv.slice(2);
const arg = rest.join(' ');
const home = where(arg)?.endsWith('.am') ? where(arg)! : undefined;
const source = () => home ? blob(home).then(implOf) : arg;
process.on('exit', code => { if (code === 13) console.error('error: names that wait on each other'); });
try {
  // nothing a human runs can hang either: the whole verb has a count, ten times a flight's
  await budget.run({ left: limits.steps * 10 }, async () => {
  if (verb === 'run') {
    const { value } = await evaluate(await source());
    if (isBlob(value)) process.stdout.write(content[value.blob]);
    else console.log(typeof value === 'string' ? value : show(value));
  } else if (verb === 'step') console.error(await step((await evaluate(await source())).value, 'step ' + arg));
  else if (verb === 'send') {
    // input, then turns until something is written to dev/stdout, at most four
    console.error(await step([S('put'), 'dev/stdin', arg ? arg + '\n' : process.stdin], 'input'));
    for (let i = 0; i < 4 && !spoke; i++) console.error(await step((await evaluate(await blob('tick.am'))).value, 'step tick'));
  } else if (verb === 'put') console.error(await step([S('put'), arg, process.stdin], 'put ' + arg));
  else if (verb === 'show') {
    const e = await evaluate(await source());
    if (home) console.log('source ' + world[home].hash + ' ' + home);
    console.log('code   ' + e.key + '\n       ' + e.text);
    console.log('value  ' + blobHash(show(e.value)) + (e.hit ? '  (cached)' : '  (computed)'));
    for (const [p, h] of Object.entries(e.deps)) console.log('read   ' + (h || 'absent').slice(0, 7) + ' ' + (p || '(every name)'));
  } else if (verb === 'search') {
    // search <claim path>: try to solve a task with no model. A solution lands as a model's reply would, through act.
    const r = await search(arg);
    if (r.status === 'found') console.error(await step((await evaluate(`(act ${show(`(learn ${show(r.word)} ${show(r.source)})`)})`)).value, 'search ' + r.word));
    console.log([r.status, r.size, r.tried, r.word, r.source].join('\t'));
  } else if (verb === 'live') await loop();
  else if (verb === 'ls') {
    for (const p of Object.keys(world).sort()) console.log(world[p].hash.slice(0, 7) + ' ' + p);
    console.log(now('').slice(0, 7) + ' (fingerprint)');
  } else if (verb === 'pin') {
    // Run by a human. It states the address of the host code as a law, and writes the file itself,
    // because a step may not change a law. A reply has no way to run a verb.
    const paths = Object.keys(world).filter(p => p === 'amorph' || p === 'kernel.ts' || p.startsWith('codec/')).sort();
    const pinned = paths.map(p => `("${p}" "${world[p].hash}")`).join(' ');
    await writeFile(join(root, 'law/host-is-pinned.am'), `; law: host code is pinned. The kernel, the seed and the codecs are exactly these addresses, and there is no other codec. Changed only from outside, with ./amorph pin.
(let (pinned '(${pinned}))
  (if (all (fn (e) (= (hash (head e)) (nth e 1))) pinned)
    (all (fn (p) (has (map head pinned) p)) (filter (fn (p) (= (slice p 0 6) "codec/")) (names)))
    false))
`);
    console.log(`pinned ${paths.length} paths`);
  } else console.log('amorph run <name|expr> | live | step <name|expr> | show <name|expr> | put <path> < bytes | send <words> | search <claim> | ls | pin');
  });
} catch (e: any) {
  console.error('error: ' + e.message);
  process.exitCode = 1;
}
