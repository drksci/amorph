// kernel: the evaluator. It needs Node and the files beside it. Nothing here calls git.
import { AsyncLocalStorage } from 'node:async_hooks';
import { spawn } from 'node:child_process';
import { createHash } from 'node:crypto';
import { appendFile, mkdir, readdir, readFile, rm, writeFile } from 'node:fs/promises';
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
function exec(cmd: string, args: string[], input: string | Bytes = '', env = {}, sink?: Writable, ms?: number): Promise<string> {
  return new Promise((resolve, reject) => {
    const child = spawn(cmd, args, { env: { ...process.env, ...env }, stdio: ['pipe', 'pipe', 'pipe'] });
    const out: Buffer[] = [], err: Buffer[] = [];
    child.stdin.on('error', () => {});
    if (typeof input === 'string') child.stdin.end(input); else Readable.from(input).pipe(child.stdin);
    if (sink) child.stdout.pipe(sink, { end: false }); else child.stdout.on('data', d => out.push(d));
    child.stderr.on('data', d => err.push(d));
    const timer = ms ? setTimeout(() => {
      child.kill('SIGKILL');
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
  steps: 50000, deviceMs: 120000, neuralCalls: 8, toolCalls: 32, neuralPerDay: 100, replyBytes: 1000000,
  ...JSON.parse(await readFile(join(local, 'limits.json'), 'utf8').catch(() => '{}')),
};
// Evaluation is cut off by a count of function applications, not a timer, so the same term fails
// at the same point every time. Each flight, and each run by hand, has its own count.
const budget = new AsyncLocalStorage<{ left: number }>();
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
  if (entry.isFile() && !/(^|\/)(\.[^\/]*|node_modules)(\/|$)/.test(p)) world[p] = { mode: '100644', hash: await store(await readFile(join(root, p))) };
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
  am: { decode: (s, stack) => evaluate(s, stack), encode: v => show(v) + '\n' },
  ts: {
    decode: plain(async s => {
      const made = (await import('data:text/javascript,' + encodeURIComponent(stripTypeScriptTypes(s)))).default;
      return typeof made === 'function' ? (_: Ctx, ...a: Value[]) => made(...a) : made;
    }),
    encode: show,
  },
  '': text, md: text, txt: text, js: text, sh: text,
};
async function codecOf(p: string, ctx: Ctx): Promise<Codec | undefined> {
  const ext = /\.([^./]+)$/.exec(p)?.[1] ?? '', home = `codec/${ext}.ts`;
  if (builtin[ext]) return builtin[ext];
  ctx.trace[home] = now(home);
  if (!world[home]) return undefined;
  const c: any = await get(home, ctx);
  return { decode: plain(c.decode), encode: c.encode };
}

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
    const f = found?.endsWith('.am') ? compile(read(await blob(found))) : c[1];
    if (f[0] === 'fn' && f[1] !== c.length - 2) fail(`${c[1][0] === '@' ? c[1][1] : 'that fn'} takes ${f[1]}, was given ${c.length - 2}`);
  }
  for (const part of c[0] === 'fn' ? [c[2]] : c[0] === 'if' || c[0] === 'ap' ? c.slice(1) : []) await check(part, ctx);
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
    default: {
      const b = budget.getStore();
      if (b && --b.left < 0) fail('evaluation limit reached');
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
  list: P((...a: Value[]) => a), cons: P((a: Value, l: Value[]) => [a, ...l]), head: P((l: Value[]) => l[0] ?? false),
  len: P((l: Value[] | string) => l.length), slice: P((s: string, a: number, b?: number) => s.slice(a, b)),
  str: P((...a: Value[]) => a.map(x => typeof x === 'string' ? x : show(x)).join('')),
  split: P((s: string, by: string) => s.split(by)),
  // code as data
  show: P(show), read: P(read), code: P((x: Value) => JSON.stringify(compile(x))),
  eval: (ctx: Ctx, x: Value) => run(compile(x), [], ctx),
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
  // the world
  names: (ctx: Ctx) => { ctx.trace[''] = now(''); return Object.keys(world).sort(); },
  get: (ctx: Ctx, p: string) => get(p, ctx),
  text: (ctx: Ctx, p: string) => { ctx.trace[p] = now(p); return blob(p); },
  hash: (ctx: Ctx, p: string) => (ctx.trace[p] = now(p)) ?? false,
  put: P((p: string, c: Value) => [S('put'), p, c]),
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
// Any other device is a tool: a program whose source is kept at tool/<name>.<ext> and which
// runs outside, with what was put on stdin.
const isPut = (x: Value): x is Value[] => Array.isArray(x) && x.length === 3 && isSym(x[0]) && x[0].sym === 'put';
const calls = { neural: 0, tool: 0 };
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
async function device(name: string, sent: string | Bytes) {
  if (name === 'lean') return lean(sent);
  const wired = process.env['AMORPH_' + name.toUpperCase()] || ((await kept('dev', name)) ?? '').trim();
  const tool = name === 'neural' ? undefined : Object.keys(world).find(p => p === 'tool/' + name || p.startsWith(`tool/${name}.`));
  if (!wired && !tool) fail(`dev/${name} is not connected. Put the command that answers it in .amorph/dev/${name}`);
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
  if (++calls[neural ? 'neural' : 'tool'] > limits[neural ? 'neuralCalls' : 'toolCalls']) fail(`dev/${name}: call limit for this run reached`);
  let reply: string;
  if (wired) reply = await exec('sh', ['-c', wired], sent, shape ? { AMORPH_SCHEMA: shapeFile } : {}, undefined, limits.deviceMs).finally(() => rm(shapeFile, { force: true }));
  else {
    const file = join(tmpdir(), `amorph-${process.pid}-${tool!.replace(/\//g, '-')}`);
    await writeFile(file, await blob(tool!));
    reply = await exec(/\.(ts|js|mjs)$/.test(tool!) ? 'node' : 'sh', [file], sent, {}, undefined, limits.deviceMs).finally(() => rm(file, { force: true }));
  }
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
  }
  return changed.join(' ');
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
  const IO = new Set(['put', 'fibre', 'text', 'names', 'get', 'hash', 'decode', 'eval', 'trace', 'sound', 'fail']);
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
const source = () => home ? blob(home) : arg;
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
    for (let i = 0; i < 4 && !spoke; i++) console.error(await step((await evaluate(await blob('turn.am'))).value, 'step turn'));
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
  } else if (verb === 'ls') {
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
  } else console.log('amorph run <name|expr> | step <name|expr> | show <name|expr> | put <path> < bytes | send <words> | search <claim> | ls | pin');
  });
} catch (e: any) {
  console.error('error: ' + e.message);
  process.exitCode = 1;
}
