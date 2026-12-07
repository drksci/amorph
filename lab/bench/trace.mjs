// trace.mjs <run dir>...: one self-contained HTML file (stdout, or -o file) of the steps each arm took, a lane per run dir, a node per step.
// Reads what run.sh leaves in a run dir (<arm>-<seed>/): results.tsv, <id>.patch, and per arm
//   A/S/H: <id>.arrivals.tsv, <id>.varlog/ (the body's var/log at the end of the task), <id>.want.am, <id>.io.jsonl (what each path was shown and said),
//          the body dir <g>/ (.amorph/blob, .amorph/tree)
//   L:   <id>.turns.json, <id>.io.jsonl        V: <id>.jsonl (claude -p --output-format stream-json --verbose), <id>.task
// A step that swapped units of the body is a "self" step: the organism changing itself, shown as a diff of each unit, old against new.
// No network, no model, no JS in the page: plain CSS and details/summary.
import { readFileSync, readdirSync, existsSync, writeFileSync, mkdtempSync, rmSync, statSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { join, basename, resolve } from 'node:path';
import { spawnSync } from 'node:child_process';
import { tmpdir } from 'node:os';

const args = process.argv.slice(2); let outFile = null;
if (args[0] === '-o') { args.shift(); outFile = args.shift(); }
if (!args.length) { console.error('usage: node lab/bench/trace.mjs [-o out.html] <run dir>...'); process.exit(1); }

const rd = f => { try { return readFileSync(f, 'utf8'); } catch { return null; } };
const esc = s => String(s ?? '').replace(/[&<>"]/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
const usd = micro => '$' + (micro / 1e6).toFixed(4);
const cut = (s, n) => { s = String(s ?? ''); return s.length > n ? s.slice(0, n) + `\n... (${s.length - n} more characters)` : s; };
const tsv = f => (rd(f) ?? '').split('\n').filter(Boolean).map(l => l.split('\t'));
const sh = (cmd, a, cwd) => { const r = spawnSync(cmd, a, { cwd, encoding: 'utf8', maxBuffer: 1 << 26 }); return r.status === 0 || r.status === 1 ? r.stdout : ''; };

// ---- the body's data format: enough of a reader for a var/log record ----
function parse(s) {
  let i = 0;
  const ws = () => { while (i < s.length && /\s/.test(s[i])) i++; };
  const one = () => {
    ws();
    if (s[i] === "'") { i++; return one(); }
    if (s[i] === '(') { i++; const l = []; for (;;) { ws(); if (i >= s.length) return l; if (s[i] === ')') { i++; return l; } l.push(one()); } }
    if (s[i] === '"') { let j = i + 1; while (j < s.length && s[j] !== '"') j += s[j] === '\\' ? 2 : 1; const raw = s.slice(i, j + 1); i = j + 1; try { return JSON.parse(raw); } catch { return raw.slice(1, -1); } }
    let j = i; while (j < s.length && !/[\s()]/.test(s[j])) j++;
    const a = s.slice(i, j); i = j;
    return a[0] === '#' ? { blob: a.slice(1) } : { s: a };
  };
  return one();
}
const field = (rec, k) => Array.isArray(rec) ? rec.find(x => Array.isArray(x) && x[0]?.s === k) : undefined;
const isSym = (x, n) => x && typeof x === 'object' && x.s === n;
const showv = v => typeof v === 'string' ? JSON.stringify(v) : Array.isArray(v) ? '(' + v.map(showv).join(' ') + ')' : v?.blob ? '#' + v.blob : v?.s ?? '';


// ---- syntax highlighting, in plain JS: amorph code (s-expressions), Python, shell, JS. Per line, so it also serves the rows of a diff. ----
const W = s => new Set(s.split(' '));
const KW = {
  am: W('u fn let if cond swap think at eval sh verify hash show head slice split str len map and or not quote do begin true false'),
  py: W('def class return if elif else for while in not and or is import from as with try except finally raise pass break continue lambda None True False yield global assert del'),
  sh: W('if then else elif fi for while do done case esac in function return exit cd echo set export local cat git sed awk grep python3 python node timeout test'),
  js: W('const let var function return if else for while of in import from export default await async new class try catch finally throw null undefined true false typeof'),
};
const TOK = {
  am: /(;[^\n]*)|("(?:[^"\\]|\\.)*"?)|([()])|(#[0-9a-f]{6,})|((?:-?\d+(?:\.\d+)?)(?![^\s()]))|([^\s()"';]+)|([\s\S])/gy,
  py: /(#[^\n]*)|("(?:[^"\\]|\\.)*"?|'(?:[^'\\]|\\.)*'?)|()()(\b\d+(?:\.\d+)?\b)|(\w+)|([\s\S])/gy,
  sh: /(#[^\n]*)|("(?:[^"\\]|\\.)*"?|'[^']*'?)|()()(\b\d+\b)|(\$\{?\w+\}?|[\w.\/-]+)|([\s\S])/gy,
  js: /(\/\/[^\n]*)|("(?:[^"\\]|\\.)*"?|'(?:[^'\\]|\\.)*'?|`(?:[^`\\]|\\.)*`?)|()()(\b\d+(?:\.\d+)?\b)|(\w+)|([\s\S])/gy,
};
const langOf = f => /\.am$/.test(f) ? 'am' : /\.py$/.test(f) ? 'py' : /\.(sh|bash)$/.test(f) ? 'sh' : /\.(m?js|ts|json)$/.test(f) ? 'js' : '';
const hl = (text, lang) => {
  text = String(text ?? ''); if (!TOK[lang]) return esc(text);
  const re = TOK[lang], kw = KW[lang]; re.lastIndex = 0; let out = '', m;
  while (re.lastIndex < text.length && (m = re.exec(text))) {
    const [t, com, str, par, adr, num, word] = m, e = esc(t);
    out += com != null ? `<i class="c">${e}</i>` : str != null ? `<i class="s">${e}</i>` : par ? `<i class="p">${e}</i>` : adr ? `<i class="a">${e}</i>`
      : num ? `<i class="n">${e}</i>` : word ? (kw.has(word) ? `<i class="k">${e}</i>` : lang === 'am' && word.includes('/') ? `<i class="u">${e}</i>` : lang === 'sh' && word[0] === '$' ? `<i class="n">${e}</i>` : e) : e;
  }
  return out;
};
// amorph source laid out for reading and diffing: a form too long for a line breaks after its head, one argument to a line
function fmtAm(src) {
  const t = String(src ?? ''); let i = 0;
  const ws = () => { while (i < t.length && /\s/.test(t[i])) i++; };
  const one = () => {
    ws(); let q = '';
    while (t[i] === "'") { q += "'"; i++; }
    if (t[i] === '(') { i++; const l = []; for (;;) { ws(); if (i >= t.length) throw 0; if (t[i] === ')') { i++; return { q, l }; } l.push(one()); } }
    if (t[i] === ';') { const j = t.indexOf('\n', i), raw = t.slice(i, j < 0 ? t.length : j); i += raw.length; return { q, a: raw, c: 1 }; }
    if (t[i] === '"') { let j = i + 1; while (j < t.length && t[j] !== '"') j += t[j] === '\\' ? 2 : 1; if (j >= t.length) throw 0; const raw = t.slice(i, j + 1); i = j + 1; return { q, a: raw }; }
    let j = i; while (j < t.length && !/[\s()]/.test(t[j])) j++; if (j === i) throw 0; const a = t.slice(i, j); i = j; return { q, a };
  };
  const flat = n => n.q + (n.l ? '(' + n.l.map(flat).join(' ') + ')' : n.a);
  const lay = (n, ind) => {
    if (!n.l || !n.l.length) return flat(n);
    const f = flat(n); if (!n.l.some(x => x.c) && f.length + ind <= 110) return f;
    const [h, ...r] = n.l, pad = ' '.repeat(ind + 2);
    return n.q + '(' + (h.l ? lay(h, ind + 1) : flat(h)) + r.map(x => '\n' + pad + lay(x, ind + 2)).join('') + ')';
  };
  try { const out = []; ws(); while (i < t.length) { out.push(lay(one(), 0)); ws(); } return out.join('\n') + '\n'; } catch { return t; }
}
const gitHash = s => createHash('sha1').update(`blob ${Buffer.byteLength(s)}\0`).update(s).digest('hex');

// ---- diffs ----
function udiff(a, b, la, lb) {
  const d = mkdtempSync(join(tmpdir(), 'trace-')); writeFileSync(join(d, 'a'), a ?? ''); writeFileSync(join(d, 'b'), b ?? '');
  const out = sh('diff', ['-u', '--label', la, '--label', lb, join(d, 'a'), join(d, 'b')]); rmSync(d, { recursive: true, force: true }); return out || '(no difference)';
}
const dcolor = t => esc(t).split('\n').map(l => /^\+(?!\+\+)/.test(l) ? `<span class="add">${l}</span>` : /^-(?!--)/.test(l) ? `<span class="del">${l}</span>` : /^@@/.test(l) ? `<span class="hunk">${l}</span>` : l).join('\n');
const pre = (t, n = 8000, lang = '') => `<pre${lang ? ' class="code"' : ''}>${lang ? hl(cut(t, n), lang) : esc(cut(t, n))}</pre>`;
const amlang = t => /^\s*'?\(/.test(String(t ?? '')) ? 'am' : '';
// a diff as GitHub shows it: one box per file, its path as the header, then the changed lines with old and new line numbers; no raw patch headers
function prettyDiff(t, force) {
  const files = []; let f = null, o = 0, n = 0;
  for (const l of String(t ?? '').split('\n')) {
    let m;
    if ((m = /^diff --git a\/(.*) b\/(.*)$/.exec(l))) { f = { path: m[2], rows: [], flag: '' }; files.push(f); continue; }
    if (/^(index |similarity |rename |old mode|new mode|deleted file|new file|Binary )/.test(l)) { if (f && /^new file/.test(l)) f.flag = 'added'; if (f && /^deleted file/.test(l)) f.flag = 'deleted'; continue; }
    if ((m = /^--- (?:a\/)?(.*)$/.exec(l))) { if (!f) { f = { path: m[1], rows: [], flag: '' }; files.push(f); } continue; }
    if ((m = /^\+\+\+ (?:b\/)?(.*)$/.exec(l))) { if (f && m[1] !== '/dev/null') f.path = m[1]; continue; }
    if ((m = /^@@ -(\d+)(?:,\d+)? \+(\d+)(?:,\d+)? @@ ?(.*)$/.exec(l))) { if (!f) { f = { path: '', rows: [], flag: '' }; files.push(f); } o = +m[1]; n = +m[2]; if (m[3] || f.rows.length) f.rows.push(['hunk', '', '', m[3] || '']); continue; }
    if (!f || l === '\\ No newline at end of file') continue;
    if (l.startsWith('+')) f.rows.push(['add', '', n++, l.slice(1)]);
    else if (l.startsWith('-')) f.rows.push(['del', o++, '', l.slice(1)]);
    else if (l.startsWith(' ') || l === '') { if (f.rows.length) f.rows.push(['ctx', o++, n++, l.slice(1)]); }
  }
  for (const f of files) while (f.rows.length && f.rows.at(-1)[0] === 'ctx' && !f.rows.at(-1)[3]) f.rows.pop();
  if (!files.length) return `<pre>${esc(t)}</pre>`;
  return files.map(f => {
    const add = f.rows.filter(r => r[0] === 'add').length, del = f.rows.filter(r => r[0] === 'del').length;
    const lang = force || langOf(f.path);
    return `<div class="file"><div class="fhead">${esc(f.path)}${f.flag ? ` <i>${f.flag}</i>` : ''}<span class="stat"><span class="pass">+${add}</span> <span class="fail">−${del}</span></span></div><table class="diff">`
      + f.rows.map(([k, a, b, c]) => k === 'hunk' ? `<tr class="hunk"><td colspan="3">⋯ ${esc(c)}</td></tr>` : `<tr class="${k}"><td class="ln">${a}</td><td class="ln">${b}</td><td class="code">${hl(c, lang) || ' '}</td></tr>`).join('') + '</table></div>';
  }).join('');
}
const patchPre = (t, n = 20000, force) => prettyDiff(cut(t, n), force);
const det = (title, body, open) => body ? `<details${open ? ' open' : ''}><summary>${esc(title)}</summary>${body}</details>` : '';

// ---- steps: { kind, label, cost (micro-dollars), outcome, sub, body (html), self (units of the body this step swapped) } ----
// in and out: one turn as the model had it. A long input is collapsed until opened.
const io = (inp, out, o = {}) => {
  const open = x => String(x ?? '').length <= (o.limit ?? 400);
  return det(`in: ${o.inTitle ?? 'what was shown'} (${String(inp ?? '').length} characters)`, inp == null ? `<p class="note">${o.missing ?? 'not recorded'}</p>` : pre(inp, 30000, o.inLang), inp != null && open(inp))
    + det(`out: ${o.outTitle ?? 'what it said'} (${String(out ?? '').length} characters)`, out == null ? '<p class="note">not recorded</p>' : pre(out, 30000, o.outLang ?? amlang(out)), true);
};
const jsonl = f => (rd(f) ?? '').split('\n').filter(Boolean).map(l => { try { return JSON.parse(l); } catch { return null; } }).filter(Boolean);
const fileCache = new Map();
function amFiles(dir, out = new Map()) { // every .am under a dir, by address
  if (!existsSync(dir)) return out;
  for (const n of readdirSync(dir)) {
    if (['.amorph', 'var', 'node_modules', '.git'].includes(n)) continue;
    const f = join(dir, n), st = statSync(f);
    if (st.isDirectory()) amFiles(f, out); else if (n.endsWith('.am')) { const t = rd(f); if (t != null) out.set(gitHash(t), t); }
  }
  return out;
}
const here = new URL('.', import.meta.url).pathname;
function extras(...dirs) { const m = new Map(); for (const d of dirs) { if (!fileCache.has(d)) fileCache.set(d, amFiles(d)); for (const [k, v] of fileCache.get(d)) m.set(k, v); } return m; }
function ampBlob(dir, hash) { // an address (a prefix of 6 digits or more) in the body's content store
  const d = join(dir, '.amorph/blob'); if (!hash || !existsSync(d)) return null;
  const f = readdirSync(d).find(n => n.startsWith(hash)); return f ? rd(join(d, f)) : null;
}
// the text at an address: the store, else a file the run or the seed body held (the want as run.sh first wrote it, a seed unit, a unit file of the body now)
function textAt(run, id, bodyDir, name, h) {
  if (!h) return null;
  const t = ampBlob(bodyDir, h); if (t != null) return t;
  const ex = extras(bodyDir, join(here, '../../body'), join(here, '../life/seasons/common'), join(here, 'arm-s'), join(here, 'arm-h'));
  for (const [k, v] of ex) if (k.startsWith(h)) return v;
  if (name.startsWith('want/')) { // a want unit is written by want.mjs from the task: write it again
    const tid = name.slice(5), td = join(here, 'tasks', tid), saved = rd(join(run, `${tid}.want.am`));
    const w = saved ?? (existsSync(td) ? sh('node', [join(here, 'want.mjs'), tid, join(td, 'check'), join(td, 'task.txt')]) : '');
    if (w && gitHash(w).startsWith(h)) return w;
  }
  return null;
}
function amorphSteps(run, id, bodyDir, kin) {
  const rows = tsv(join(run, `${id}.arrivals.tsv`)); if (!rows.length) return [];
  const logDir = join(run, `${id}.varlog`), recs = {}, known = kin.known;  // known: the last address seen for a unit, across tasks
  const iol = jsonl(join(run, `${id}.io.jsonl`)), iobyPath = {};
  for (const x of iol) (iobyPath[x.path] ??= []).push(x);
  const treeDir = join(bodyDir, '.amorph/tree');
  const log = sh('git', ['log', '--reverse', '--format=%H%x09%s'], treeDir).split('\n').filter(Boolean).map(l => l.split('\t'));
  let at = log.findIndex(c => c[1] === `base ${id}`), paid = [];
  if (at >= 0) for (let k = at + 1; k < log.length && !log[k][1].startsWith('base '); k++) paid.push(log[k][0]);
  const steps = [];
  for (const r of rows) {
    const [seq, path, model, tin, tout, cost, how, came, energy, , , npaid] = r;
    if (!(path in recs)) { const t = rd(join(logDir, path + '.am')); recs[path] = t ? t.split('\n').filter(l => l.startsWith('((said')) : []; }
    const same = rows.filter(x => x[1] === path), total = same.length, k = same.indexOf(r), recL = recs[path];
    const rec = recL.length - total + k >= 0 ? recL[recL.length - total + k] : null, pr = rec ? parse(rec) : null;
    const said = pr && field(pr, 'said')?.[1], took = pr && field(pr, 'took')?.[1], value = pr && field(pr, 'value'), effect = pr ? field(pr, 'effect')?.slice(1) ?? [] : [];
    const turn = (iobyPath[path] ?? [])[k], reply = typeof said === 'string' ? said : said ? showv(said) : turn?.reply;
    const landed = /^\(landed/.test(came), np = +npaid, wasPaid = steps.length ? np > steps.at(-1).np : np > (kin.paid0 ?? 0);
    const outcome = how === 'bound' ? 'bound' : path === 'sleep' ? 'sleep' : !landed ? 'bounced' : wasPaid ? 'paid' : 'landed';
    let units = '', self = [];
    for (const e of effect) {
      const name = e[0]?.s, nh = e[1]?.blob; if (!name) continue;
      const sw = value && JSON.stringify(value).includes('swap') ? findSwap(value, name) : null;
      const oldH = sw ?? known[name], oldRaw = oldH ? textAt(run, id, bodyDir, name, oldH) : null, newRaw = nh ? textAt(run, id, bodyDir, name, nh) : null;
      if (nh) known[name] = nh; else delete known[name];
      const isNew = !oldH, a = oldRaw == null ? '' : fmtAm(oldRaw), b = newRaw == null ? '' : fmtAm(newRaw);
      self.push({ name, isNew, removed: !nh });
      units += det(`${name}  ${isNew ? 'new unit' : '#' + oldH.slice(0, 8)} → ${nh ? '#' + nh.slice(0, 8) : 'removed'}`,
        (oldRaw == null && oldH ? `<p class="note">the old text at #${oldH.slice(0, 8)} could not be recovered (not in the store, the seed body or the run's files); shown as all new</p>` : '') + (newRaw == null && nh ? '<p class="note">the new text is not in the store</p>' : '')
        + patchPre(udiff(a, b, `${name} (old)`, `${name} (new)`), 40000, 'am'), true);
    }
    const commit = wasPaid && paid.length ? paid.shift() : null;
    const cpatch = commit ? sh('git', ['show', '--format=%h %s%n', commit], treeDir) : '';
    const selfHtml = self.length ? `<div class="selfbox"><div class="selfh"><span class="tag self">self</span>the body changed itself: ${self.map(u => `<code>${esc(u.name)}</code>`).join(', ')}</div>${units}</div>` : '';
    const inp = turn?.prompt, bound = how === 'bound';
    steps.push({ kind: path, label: `${seq}. ${path}`, cost: +cost, np, outcome, self, sub: `${model} in ${tin} out ${tout}, ${how}, energy ${energy}`,
      body: selfHtml + io(inp, reply, { inTitle: bound ? `the binder's input` : path === 'dream' ? 'what the dream was shown' : `what ${path} was shown`, outTitle: bound ? 'what the binder emitted' : 'what the model said', outLang: 'am', missing: 'not recorded: this run left no io.jsonl (run.sh sets AMORPH_TRACE_FILE); the replies cache holds the reply but not the prompt' })
        + det('took', pre(`${came}\n${took ? showv(took) : ''}`, 8000, 'am'), !self.length) + det('value', pre(value ? showv(value[1] ?? value) : '', 8000, 'am'), false)
        + det(`code change in the work tree, commit ${commit ? commit.slice(0, 7) : ''}`, cpatch && patchPre(cpatch)) });
  }
  while (paid.length && steps.length) { const c = paid.shift(); steps.at(-1).body += det('code change in the work tree, commit ' + c.slice(0, 7) + ' (not tied to an arrival)', patchPre(sh('git', ['show', '--format=%h %s%n', c], treeDir))); }
  return steps;
}
function findSwap(v, name) { // the old address a swap of the unit names: (swap "name" #old ...)
  if (!Array.isArray(v)) return null;
  if (isSym(v[0], 'swap') && v[1] === name && v[2]?.blob) return v[2].blob;
  for (const x of v) { const f = findSwap(x, name); if (f) return f; } return null;
}
function loopSteps(run, id) {
  const t = rd(join(run, `${id}.turns.json`)); if (!t) return [];
  const iol = jsonl(join(run, `${id}.io.jsonl`));
  return JSON.parse(t).map((u, i) => ({ kind: u.command == null ? 'end' : 'sh', label: `${i + 1}. ${u.command == null ? 'reply, no command' : 'sh'}`, cost: u.in * 2 + u.out * 10,
    outcome: u.command == null ? 'landed' : u.exit === 0 ? 'landed' : 'bounced', sub: u.command == null ? 'the loop ends' : `exit ${u.exit}, in ${u.in} out ${u.out}`,
    body: io(u.prompt ?? iol[i]?.prompt, u.said ?? iol[i]?.reply, { inTitle: i ? 'the output of the last command' : 'the task', outTitle: 'what the model said', outLang: '' })
      + (u.command == null ? '' : det('command', pre(u.command, 8000, 'sh'), true) + det('output tail', pre(u.tail))) }));
}
function claudeSteps(run, id) {
  const t = rd(join(run, `${id}.jsonl`)); if (!t) return [];
  const ev = t.split('\n').filter(Boolean).map(l => { try { return JSON.parse(l); } catch { return null; } }).filter(Boolean);
  const results = {}, msgs = [], byId = new Map();
  for (const e of ev) {
    if (e.type === 'user') for (const c of e.message?.content ?? []) if (c.type === 'tool_result') results[c.tool_use_id] = typeof c.content === 'string' ? c.content : (c.content ?? []).map(x => x.text ?? '').join('\n');
    if (e.type === 'assistant' && e.message) { const id = e.message.id ?? 'm' + msgs.length; let m = byId.get(id); if (!m) { m = { content: [], usage: e.message.usage }; byId.set(id, m); msgs.push(m); } m.content.push(...(e.message.content ?? [])); m.usage = e.message.usage ?? m.usage; }
  }
  const fin = ev.filter(e => e.type === 'result').pop(), total = fin ? Math.round(fin.total_cost_usd * 1e6) : 0;
  const w = m => { const u = m.usage ?? {}; return (u.input_tokens ?? 0) * 2 + (u.output_tokens ?? 0) * 10 + (u.cache_read_input_tokens ?? 0) * 0.2 + (u.cache_creation_input_tokens ?? 0) * 2.5; };
  const sum = msgs.reduce((a, m) => a + w(m), 0) || 1, steps = [];
  let prevIn = rd(join(run, `${id}.task`)), inTitle = 'the task';  // what the model had before this message: the task, then the results of the calls before
  for (const m of msgs) {
    const share = Math.round(total * w(m) / sum), calls = m.content.filter(c => c.type === 'tool_use'), said = m.content.filter(c => c.type === 'text').map(c => c.text).join('\n');
    const outText = [said, ...calls.map(c => `${c.name} ${JSON.stringify(c.input ?? {}, null, 1)}`)].filter(Boolean).join('\n');
    if (!calls.length) { steps.push({ kind: 'text', label: `${steps.length + 1}. reply`, cost: share, approx: true, outcome: 'landed', sub: 'no tool call', body: io(prevIn, said, { inTitle, outTitle: 'what it said', outLang: '' }) }); continue; }
    calls.forEach((c, j) => { const inp = c.input ?? {}, main = inp.command ?? inp.file_path ?? inp.pattern ?? inp.path ?? '', out = results[c.id] ?? '';
      steps.push({ kind: c.name, label: `${steps.length + 1}. ${c.name}`, cost: j ? 0 : share, approx: true, outcome: /^(Error|<tool_use_error>)/.test(out) ? 'bounced' : 'landed',
        sub: cut(String(main).split('\n')[0], 70), body: (j ? '' : io(prevIn, outText, { inTitle, outTitle: 'what it said and called', outLang: '' }))
          + det('call', pre(inp.command ?? JSON.stringify(inp, null, 1), 8000, c.name === 'Bash' ? 'sh' : /\.(py|sh|m?js)$/.test(inp.file_path ?? '') ? langOf(inp.file_path) : ''), !!j)
          + det('result', pre(out.slice(-3000)), out.length < 400) }); });
    prevIn = calls.map(c => `[${c.name}] ${(results[c.id] ?? '').slice(-3000)}`).join('\n\n'); inTitle = 'the results of its last calls';
  }
  if (fin && steps.length) steps.at(-1).sub += `  (claude total ${usd(total)}, ${fin.num_turns} turns)`;
  return steps;
}

// ---- the page ----
const lanes = args.map(d => {
  const dir = resolve(d), name = basename(dir), arm = name.split('-')[0], res = tsv(join(dir, 'results.tsv')).slice(1);
  return { dir, name, arm, res, known: {} };
});
const ids = [...new Set(lanes.flatMap(l => l.res.map(r => r[2])))];
const css = `body{font:13px/1.4 system-ui,sans-serif;margin:16px;color:#222;background:#fafafa}h1{font-size:18px;margin:0 0 4px}h2{font-size:14px;margin:22px 0 6px;border-bottom:1px solid #bbb;padding-bottom:2px}
.grid{display:grid;gap:12px;align-items:start}.lane{min-width:0}.lh{font-weight:600;padding:4px 6px;background:#333;color:#fff;border-radius:4px}.lh span{font-weight:400;opacity:.8}
.arrow{text-align:center;color:#888;line-height:14px;font-size:12px}.node{border:1px solid #ccc;border-left:6px solid #999;background:#fff;border-radius:4px;padding:3px 6px}
.node>summary{cursor:pointer;list-style:none}.node>summary b{font-weight:600}.sub{color:#666;font-size:11px;overflow-wrap:anywhere}.cost{float:right;color:#555;font-variant-numeric:tabular-nums}
.landed{border-left-color:#3a9a4a}.bounced{border-left-color:#d03a3a}.paid{border-left-color:#c79a00;background:#fffbe8}.bound{border-left-color:#2a6fd0}.sleep{border-left-color:#8a4fc0}.none{color:#999;font-style:italic}
.tag{display:inline-block;font-size:10px;padding:0 5px;border-radius:8px;color:#fff;background:#999;margin-right:4px;text-transform:uppercase}.tag.landed{background:#3a9a4a}.tag.bounced{background:#d03a3a}.tag.paid{background:#c79a00}.tag.bound{background:#2a6fd0}.tag.sleep{background:#8a4fc0}
details details{margin:4px 0 4px 6px}details>summary{cursor:pointer;color:#345;font-size:12px}pre{margin:2px 0;padding:4px;background:#f1f1f1;overflow:auto;max-height:340px;font:11px/1.3 ui-monospace,monospace;white-space:pre-wrap;overflow-wrap:anywhere}
.file{border:1px solid #d0d7de;border-radius:6px;margin:6px 0;overflow:hidden}.fhead{background:#f6f8fa;padding:4px 8px;font:12px ui-monospace,monospace;border-bottom:1px solid #d0d7de}.fhead i{color:#888}.stat{float:right}table.diff{border-collapse:collapse;width:100%;font:12px/1.45 ui-monospace,monospace}table.diff td{padding:0 6px;white-space:pre-wrap;vertical-align:top}td.ln{color:#8c959f;text-align:right;width:1%;user-select:none}tr.add td{background:#e6ffec}tr.add td.ln{background:#ccffd8}tr.del td{background:#ffebe9}tr.del td.ln{background:#ffd7d5}tr.hunk td{background:#ddf4ff;color:#57606a}.add{color:#116611;background:#e4f6e4}.del{color:#991111;background:#fbe6e6}.hunk{color:#666}.note{color:#a60;font-size:11px;margin:2px 0}.pass{color:#3a9a4a}.fail{color:#d03a3a}.legend{margin:6px 0}
.tag.self{background:#8250df}.node.selfn{box-shadow:inset -5px 0 0 #8250df;background:#fbf8ff}.selfbox{border:2px solid #8250df;border-radius:6px;background:#f6f0ff;margin:4px 0;padding:2px 6px 4px}.selfh{font-weight:600;color:#5a2fb0;margin:3px 0}.selfh code,.selfsum code{background:#ece2ff;padding:0 4px;border-radius:3px;font:11px ui-monospace,monospace;color:#3b1d80}
.selfbox .file{max-height:440px;overflow:auto}
.selfsum{margin:6px 0 0;padding:4px 6px;border:1px dashed #8250df;border-radius:4px;background:#f6f0ff;font-size:12px}
pre.code,td.code{color:#24292f}i.p{color:#9aa0a6;font-style:normal}i.s{color:#0a6b2f;font-style:normal}i.n{color:#b35900;font-style:normal}i.a{color:#8250df;font-style:normal}i.k{color:#cf222e;font-weight:600;font-style:normal}i.c{color:#6a737d;font-style:italic}i.u{color:#0550ae;font-style:normal}`;
let html = `<!doctype html><html><head><meta charset="utf-8"><title>amorph bench trace</title><style>${css}</style></head><body><h1>amorph bench trace</h1>
<div class="legend">${['landed', 'bounced', 'paid', 'bound', 'sleep'].map(o => `<span class="tag ${o}">${o}</span>`).join('')}<span class="tag self">self</span> the body swapped its own units (shown as a diff, old against new); a work-tree patch is a change to the task's repo, not the body. Click a step to see what it was shown (in), what it said (out), and what changed. Cost per step, and the running cost of the lane under it.</div>
<div class="grid" style="grid-template-columns:repeat(${lanes.length},minmax(0,1fr))">${lanes.map(l => {
  const tot = l.res.reduce((a, r) => a + (+r[6] || 0), 0), ok = l.res.filter(r => r[3] === 'PASS').length;
  return `<div class="lh">${esc(l.name)} <span>${ok}/${l.res.length} hidden pass, ${usd(tot)} by the ledger of results.tsv</span></div>`; }).join('')}</div>`;
const run = Object.fromEntries(lanes.map(l => [l.name, 0]));
for (const id of ids) {
  html += `<h2>${esc(id)}</h2><div class="grid" style="grid-template-columns:repeat(${lanes.length},minmax(0,1fr))">`;
  for (const l of lanes) {
    const r = l.res.find(x => x[2] === id);
    if (!r) { html += `<div class="lane none">not run</div>`; continue; }
    const g = rd(join(l.dir, `${id}.body`))?.trim() || (id[0] === 'F' ? 'F' : id[0] === 'B' ? 'B' : id);
    let steps = [];
    try { steps = 'ASHR'.includes(l.arm) ? amorphSteps(l.dir, id, join(l.dir, g), { paid0: l.paid0 ?? 0, known: l.known }) : l.arm === 'L' ? loopSteps(l.dir, id) : claudeSteps(l.dir, id); }
    catch (e) { steps = [{ kind: 'error', label: 'trace error', cost: 0, outcome: 'bounced', sub: e.message, body: '' }]; }
    if (steps.length && steps.at(-1).np != null) l.paid0 = steps.at(-1).np;
    const patch = rd(join(l.dir, `${id}.patch`));
    const last = steps.at(-1); if (last) last.body += det(`the task's patch (git diff base)${'ASHR'.includes(l.arm) ? ', all steps' : ''}`, patchPre(patch || '(empty)'), true);
    const verdict = `<span class="${r[3] === 'PASS' ? 'pass' : 'fail'}">${esc(r[3])}</span>`;
    html += `<div class="lane"><div class="sub">${esc(l.name)} ${esc(id)}: hidden ${verdict}, paid ${esc(r[4])}, ${esc(r[5])} thoughts or turns, ${esc(r[6])} micro-dollars</div>`;
    if (!steps.length) html += `<div class="node none">no steps captured${patch ? '' : ' (and no patch)'}</div>`;
    steps.forEach((s, i) => {
      run[l.name] += s.cost;
      html += (i ? '<div class="arrow">&#8595;</div>' : '') + `<details class="node ${s.outcome}${s.self?.length ? ' selfn' : ''}"><summary><span class="cost">${s.approx ? '~' : ''}${usd(s.cost)} <small>&Sigma;${usd(run[l.name])}</small></span><span class="tag ${s.outcome}">${s.outcome}</span>${s.self?.length ? `<span class="tag self">self${s.self.length > 1 ? ' ×' + s.self.length : ''}</span>` : ''}<b>${esc(s.label)}</b><div class="sub">${esc(s.sub)}</div></summary>${s.body}</details>`;
    });
    if ('ASHR'.includes(l.arm)) { // which units of the body changed in this task
      const ch = new Map(); for (const st of steps) for (const u of st.self ?? []) { const c = ch.get(u.name) ?? { n: 0, isNew: false, removed: false }; c.n++; c.isNew ||= u.isNew; c.removed = u.removed; ch.set(u.name, c); }
      html += `<div class="selfsum"><span class="tag self">self</span>${ch.size ? `body changed in ${esc(id)}: ` + [...ch].map(([n, c]) => `<code>${esc(n)}</code>${c.removed ? ' removed' : c.isNew ? ' new' : ''}${c.n > 1 ? ' ×' + c.n : ''}`).join(', ') : `<span class="none">the body kept every unit as it was in ${esc(id)}</span>`}</div>`;
    }
    html += '</div>';
  }
  html += '</div>';
}
html += '</body></html>\n';
if (outFile) writeFileSync(outFile, html); else process.stdout.write(html);
