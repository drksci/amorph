// kernel: the evaluator. The seed loads this file from the git object store, never from disk.
import { spawn } from 'node:child_process';
import { createHash } from 'node:crypto';
import { rm, writeFile } from 'node:fs/promises';
import { stripTypeScriptTypes } from 'node:module';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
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

// ---- git is the store: bytes stream in and out, nothing is read until asked for ----
function exec(cmd: string, args: string[], input: string | Bytes = '', env = {}, sink?: Writable): Promise<string> {
  return new Promise((resolve, reject) => {
    const child = spawn(cmd, args, { env: { ...process.env, ...env }, stdio: ['pipe', 'pipe', 'pipe'] });
    const out: Buffer[] = [], err: Buffer[] = [];
    child.stdin.on('error', () => {});
    if (typeof input === 'string') child.stdin.end(input); else Readable.from(input).pipe(child.stdin);
    if (sink) child.stdout.pipe(sink, { end: false }); else child.stdout.on('data', d => out.push(d));
    child.stderr.on('data', d => err.push(d));
    child.on('error', reject);
    child.on('close', code => code
      ? reject(new Error(Buffer.concat(err).toString().trim() || `${cmd} ${args[0]} failed`))
      : resolve(Buffer.concat(out).toString()));
  });
}
const git = (args: string[], input: string | Bytes = '', env = {}, sink?: Writable) => exec('git', args, input, env, sink);
const blobHash = (s: string) => createHash('sha1').update(`blob ${Buffer.byteLength(s)}\0${s}`).digest('hex');
const store = async (content: string | Bytes) => (await git(['hash-object', '-w', '--stdin'], content)).trim();

// The world is the tree at a commit: path -> { mode, hash }. Listing it reads no blob.
// AMORPH_AT names any past commit, and that world runs under the kernel it had then.
const at = process.env.AMORPH_AT || 'HEAD';
const world: Record<string, { mode: string; hash: string }> = {};
for (const line of (await git(['ls-tree', '-r', at])).split('\n')) {
  const m = /^(\d+) blob (\w+)\t(.+)$/.exec(line);
  if (m) world[m[3]] = { mode: m[1], hash: m[2] };
}
const blobs: Record<string, Promise<string>> = {};
const blob = (p: string) => world[p] ? (blobs[world[p].hash] ??= git(['cat-file', 'blob', world[p].hash])) : fail('no such path: ' + p);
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

function read(src: string): Value {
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
  const first = one();
  return i < t.length ? fail('expected one expression') : first;
}
const show = (x: Value): string => typeof x === 'string' ? JSON.stringify(x)
  : Array.isArray(x) ? '(' + x.map(show).join(' ') + ')'
  : isSym(x) ? x.sym : isBlob(x) ? '#' + x.blob : isFn(x) ? '<fn>' : isBytes(x) ? '<bytes>' : String(x);

// ---- codecs: what a path's bytes mean, chosen by its extension ----
// Three are built in: text, .am (a term, decoded by evaluating it) and .ts (host code, decoded
// by importing it). Every other codec is a blob in the world at lib/codec/<ext>.ts, loaded the first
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
  const ext = /\.([^./]+)$/.exec(p)?.[1] ?? '', home = `lib/codec/${ext}.ts`;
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
      const [f, ...a] = await Promise.all(c.slice(1).map(x => run(x, env, ctx)));
      return apply(f, a, ctx);
    }
  }
}
const apply = (f: Value, a: Value[], ctx: Ctx): Value | Promise<Value> => typeof f === 'function' ? f(ctx, ...a)
  : isFn(f) ? run((f as Closure).body, [...(f as Closure).env, ...a], ctx) : fail('not a function: ' + show(f));

// A free symbol is a name, found the way a shell finds a command: a name with a slash is a
// path, and any other is looked for in bin, then var, then etc. A term (.am) or host code (.ts).
const places = (n: string) => n.includes('/') ? [n + '.am', n + '.ts'] : ['bin', 'var', 'etc'].flatMap(d => [`${d}/${n}.am`, `${d}/${n}.ts`]);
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
  const key = blobHash(text), ref = 'refs/amorph/memo/' + key;
  const memo = await git(['cat-file', 'blob', ref]).catch(() => null);
  if (memo) {
    const m = JSON.parse(memo);
    if (Object.entries(m.deps).every(([p, h]) => now(p) === h)) return { value: read(m.value), deps: m.deps, key, text, hit: true };
  }
  const ctx: Ctx = { trace: {}, stack };
  const value = await run(code, [], ctx);
  if (pure(value)) await git(['update-ref', ref, await store(JSON.stringify({ deps: ctx.trace, value: show(value) }))]);
  return { value, deps: ctx.trace, key, text, hit: false };
}

const P = (f: Function) => (_: Ctx, ...a: Value[]) => f(...a);
const fold = (f: (a: number, b: number) => number) => (_: Ctx, ...a: number[]) => a.reduce(f);
const prims: Record<string, Function> = {
  '+': fold((a, b) => a + b), '-': fold((a, b) => a - b), '*': fold((a, b) => a * b),
  '/': fold((a, b) => a / b), '%': fold((a, b) => a % b),
  '<': P((a: number, b: number) => a < b), '=': P((a: Value, b: Value) => show(a) === show(b)), not: P((a: Value) => a === false),
  list: P((...a: Value[]) => a), cons: P((a: Value, l: Value[]) => [a, ...l]),
  head: P((l: Value[]) => l[0]), tail: P((l: Value[]) => l.slice(1)), len: P((l: Value[]) => l.length),
  nth: P((l: Value[], i: number) => l[i] ?? false),
  map: (ctx: Ctx, f: Value, l: Value[]) => Promise.all(l.map(x => apply(f, [x], ctx))),
  filter: async (ctx: Ctx, f: Value, l: Value[]) => {
    const keep = await Promise.all(l.map(x => apply(f, [x], ctx)));
    return l.filter((_, i) => keep[i] !== false);
  },
  fold: async (ctx: Ctx, f: Value, z: Value, l: Value[]) => { for (const x of l) z = await apply(f, [z, x], ctx); return z; },
  str: P((...a: Value[]) => a.map(x => typeof x === 'string' ? x : show(x)).join('')),
  join: P((l: string[], s: string) => l.join(s)), lines: P((s: string) => s.split('\n')),
  slice: P((s: string, a: number, b?: number) => s.slice(a, b)),
  replace: P((s: string, a: string, b: string) => s.split(a).join(b)),
  show: P(show), read: P(read), code: P((x: Value) => JSON.stringify(compile(x))),
  eval: (ctx: Ctx, x: Value) => run(compile(x), [], ctx),
  // sound is true, or the reason this source cannot be a thought.
  sound: async (ctx: Ctx, src: string) => {
    try { await check(compile(read(src)), ctx); return true; } catch (e: any) { return e.message; }
  },
  // try runs source that may be wrong, and returns (ok value) or (error message) either way.
  try: async (ctx: Ctx, src: string) => {
    try { return [S('ok'), await run(compile(read(src)), [], ctx)]; } catch (e: any) { return [S('error'), e.message]; }
  },
  prims: () => Object.keys(prims).sort(),
  address: P((s: string) => blobHash(s)),
  has: P((l: Value[], x: Value) => l.some(y => show(y) === show(x))),
  concat: P((...l: Value[][]) => l.flat()),
  names: (ctx: Ctx) => { ctx.trace[''] = now(''); return Object.keys(world).sort(); },
  get: (ctx: Ctx, p: string) => get(p, ctx),
  text: (ctx: Ctx, p: string) => { ctx.trace[p] = now(p); return blob(p); },
  hash: (ctx: Ctx, p: string) => (ctx.trace[p] = now(p)) ?? false,
  put: P((p: string, c: Value) => [S('put'), p, c]),
  attempt: P((effects: Value, otherwise: Value) => [S('attempt'), effects, otherwise]),
  fail: P((why: string) => fail(why)),
};

// ---- value -> mutation ----
// A term cannot write. It returns (put path content) values and step applies them, in order,
// as one commit, wherever they sit in the value. A function, as content or standing among the
// puts, is called in the world the earlier puts made. Content false removes the path.
// A string or a byte stream is stored as it is, a handle is reused, anything else goes through the codec.
// dev/stdin and dev/stdout are paths like any other, so what is heard and said is content-addressed
// and in history. They are also wired outward: send streams the outside into dev/stdin, and a put
// to dev/stdout is streamed to the process's stdout once its commit exists, and dev/stderr likewise.
// Every other dev/<name> goes out and comes back: what is put there is handed to whatever is
// connected, and the path then holds the reply. Evaluation itself never leaves the tree.
// dev/neural is connected by a line of git config, which is not content and not in the tree,
// so nothing in the world can read what it is that answers. Its replies are cached under the
// address of what was put, for good: the same prompt is never sent twice.
// Any other device is a tool: a program whose source is kept at opt/<name>.<ext> and which
// runs outside, with what was put on stdin.
const isPut = (x: Value): x is Value[] => Array.isArray(x) && x.length === 3 && isSym(x[0]) && x[0].sym === 'put';
async function device(name: string, sent: string | Bytes) {
  const wired = process.env['AMORPH_' + name.toUpperCase()] || (await git(['config', 'amorph.' + name]).catch(() => '')).trim();
  const tool = name === 'neural' ? undefined : Object.keys(world).find(p => p === 'opt/' + name || p.startsWith(`opt/${name}.`));
  if (!wired && !tool) fail(`dev/${name} is not connected. Connect it with: git config amorph.${name} '<command>'`);
  const key = name === 'neural' && typeof sent === 'string' ? 'refs/amorph/neural/' + blobHash(sent) : null;
  const cached = key && await git(['cat-file', 'blob', key]).catch(() => null);
  if (typeof cached === 'string') return cached;
  let reply: string;
  if (wired) reply = await exec('sh', ['-c', wired], sent);
  else {
    const file = join(tmpdir(), `amorph-${process.pid}-${tool!.replace(/\//g, '-')}`);
    await writeFile(file, await blob(tool!));
    reply = await exec(/\.(ts|js|mjs)$/.test(tool!) ? 'node' : 'sh', [file], sent).finally(() => rm(file, { force: true }));
  }
  reply = reply.trim().replace(/^```\w*\n|\n```$/g, '');
  if (key) await git(['update-ref', key, await store(reply)]);
  return reply;
}
// Laws are terms at etc/law/<name>.am that must evaluate to true. They gate every commit: a step whose
// result breaks one is refused whole, and a step may add a law but never change or remove one.
// (attempt effects otherwise) tries effects on their own: if the world they make breaks a law, or
// they fail, it is rolled back and (otherwise broken) is enacted in their place.
const isAttempt = (x: Value): x is Value[] => Array.isArray(x) && x.length === 3 && isSym(x[0]) && x[0].sym === 'attempt';
const reset = (to: typeof world) => {
  for (const k in world) delete world[k];
  for (const k in to) if (to[k]) world[k] = to[k];
  digest = null;
  for (const k in live) delete live[k];
};
async function broken(base: typeof world): Promise<string[]> {
  const out: string[] = [], isLaw = (p: string) => p.startsWith('etc/law/') && p.endsWith('.am');
  for (const p of Object.keys(base).filter(isLaw)) if (world[p]?.hash !== base[p].hash) out.push(p + ' is fixed');
  for (const p of Object.keys(world).filter(isLaw).sort()) {
    const held = await evaluate(await blob(p)).then(r => r.value === true, () => false);
    if (!held) out.push(p.slice(8, -3));
  }
  return out;
}
async function step(value: Value, message: string) {
  if (at !== 'HEAD') fail('the past is read-only');
  const base = { ...world }, said: string[] = [], erred: string[] = [], ctx: Ctx = { trace: {}, stack: [] };
  const enact = async (x: Value): Promise<void> => {
    if (isFn(x)) return typeof x === 'function' || (x as Closure).n ? undefined : enact(await apply(x, [], ctx));
    if (isAttempt(x)) {
      const before = { ...world }, heard = said.length, errs = erred.length;
      const why = await enact(x[1]).then(() => broken(base), (e: Error) => [e.message]);
      if (!why.length) return;
      reset(before);
      said.length = heard;
      erred.length = errs;
      return enact(await apply(x[2], [why], ctx));
    }
    if (!isPut(x)) { if (Array.isArray(x)) for (const part of x) await enact(part); return; }
    const [, p, c] = x as [Sym, string, Value];
    let made = isFn(c) ? await apply(c, [], ctx) : c;
    if (made === false) return world[p] ? reset({ ...world, [p]: undefined as any }) : undefined;
    if (!isBlob(made) && typeof made !== 'string' && !isBytes(made)) made = ((await codecOf(p, ctx))?.encode ?? show)(made);
    const dev = /^dev\/(?!stdin$|stdout$|stderr$)(.+)$/.exec(p);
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
  for (const hash of said) await git(['cat-file', 'blob', hash], '', {}, process.stdout);
  for (const hash of erred) await git(['cat-file', 'blob', hash], '', {}, process.stderr);
  spoke ||= said.length > 0;
  return done;
}
let spoke = false;
async function commit(changed: string[], message: string) {
  const env = { GIT_INDEX_FILE: join(tmpdir(), 'amorph-index-' + process.pid) };
  await git(['read-tree', 'HEAD'], '', env);
  for (const p of changed) await git(world[p]
    ? ['update-index', '--add', '--cacheinfo', `${world[p].mode},${world[p].hash},${p}`]
    : ['update-index', '--force-remove', p], '', env);
  const tree = (await git(['write-tree', '--missing-ok'], '', env)).trim();
  await rm(env.GIT_INDEX_FILE, { force: true });
  const made = (await git(['commit-tree', tree, '-p', 'HEAD', '-m', message])).trim();
  await git(['update-ref', 'HEAD', made]);
  if ((await git(['rev-parse', '--is-bare-repository'])).trim() === 'false') {
    const top = (await git(['rev-parse', '--show-toplevel'])).trim(), kept = changed.filter(p => world[p]);
    await git(['-C', top, 'reset', '-q', 'HEAD', '--', ...changed]);
    if (kept.length) await git(['-C', top, 'checkout', 'HEAD', '--', ...kept]);
    for (const p of changed) if (!world[p]) await rm(join(top, p), { force: true });
  }
  return made.slice(0, 7) + ' ' + changed.join(' ');
}

// ---- the verbs ----
const [verb, ...rest] = process.argv.slice(2);
const arg = rest.join(' ');
const home = where(arg)?.endsWith('.am') ? where(arg)! : undefined;
const source = () => home ? blob(home) : arg;
process.on('exit', code => { if (code === 13) console.error('error: names that wait on each other'); });
try {
  if (verb === 'run') {
    const { value } = await evaluate(await source());
    if (isBlob(value)) await git(['cat-file', 'blob', value.blob], '', {}, process.stdout);
    else console.log(typeof value === 'string' ? value : show(value));
  } else if (verb === 'step') console.error(await step((await evaluate(await source())).value, 'step ' + arg));
  else if (verb === 'send') {
    // input, then turns until something is written to dev/stdout, at most four
    console.error(await step([S('put'), 'dev/stdin', arg ? arg + '\n' : process.stdin], 'input'));
    for (let i = 0; i < 4 && !spoke; i++) console.error(await step((await evaluate(await blob('bin/turn.am'))).value, 'step turn'));
  } else if (verb === 'put') console.error(await step([S('put'), arg, process.stdin], 'put ' + arg));
  else if (verb === 'show') {
    const e = await evaluate(await source());
    if (home) console.log('source ' + world[home].hash + ' ' + home);
    console.log('code   ' + e.key + '\n       ' + e.text);
    console.log('value  ' + blobHash(show(e.value)) + (e.hit ? '  (cached)' : '  (computed)'));
    for (const [p, h] of Object.entries(e.deps)) console.log('read   ' + (h || 'absent').slice(0, 7) + ' ' + (p || '(every name)'));
  } else if (verb === 'ls') {
    for (const p of Object.keys(world).sort()) console.log(world[p].hash.slice(0, 7) + ' ' + p);
    console.log((await git(['rev-parse', at + '^{tree}'])).trim().slice(0, 7) + ' (fingerprint)');
  } else console.log('amorph run <name|expr> | step <name|expr> | show <name|expr> | put <path> < bytes | send <words> | ls');
} catch (e: any) {
  console.error('error: ' + e.message);
  process.exitCode = 1;
}
