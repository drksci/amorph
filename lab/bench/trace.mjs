// trace.mjs <run dir>...: one self-contained HTML file (stdout, or -o file) of the steps each arm took, a lane per run dir, a node per step.
// Reads what run.sh leaves in a run dir (<arm>-<seed>/): results.tsv, <id>.patch, and per arm
//   A/S: <id>.arrivals.tsv, <id>.varlog/ (the body's var/log at the end of the task), the body dir <g>/ (.amorph/blob, .amorph/tree)
//   L:   <id>.turns.json        V: <id>.jsonl (claude -p --output-format stream-json --verbose)
// No network, no model, no JS in the page: plain CSS and details/summary.
import { readFileSync, readdirSync, existsSync, writeFileSync, mkdtempSync, rmSync } from 'node:fs';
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

// ---- diffs ----
function udiff(a, b, la, lb) {
  const d = mkdtempSync(join(tmpdir(), 'trace-')); writeFileSync(join(d, 'a'), a ?? ''); writeFileSync(join(d, 'b'), b ?? '');
  const out = sh('diff', ['-u', '--label', la, '--label', lb, join(d, 'a'), join(d, 'b')]); rmSync(d, { recursive: true, force: true }); return out || '(no difference)';
}
const dcolor = t => esc(t).split('\n').map(l => /^\+(?!\+\+)/.test(l) ? `<span class="add">${l}</span>` : /^-(?!--)/.test(l) ? `<span class="del">${l}</span>` : /^@@/.test(l) ? `<span class="hunk">${l}</span>` : l).join('\n');
const pre = (t, n = 8000) => `<pre>${esc(cut(t, n))}</pre>`;
// a diff as GitHub shows it: one box per file, its path as the header, then the changed lines with old and new line numbers; no raw patch headers
function prettyDiff(t) {
  const files = []; let f = null, o = 0, n = 0;
  for (const l of String(t ?? '').split('\n')) {
    let m;
    if ((m = /^diff --git a\/(.*) b\/(.*)$/.exec(l))) { f = { path: m[2], rows: [], flag: '' }; files.push(f); continue; }
    if (/^(index |similarity |rename |old mode|new mode|deleted file|new file|Binary )/.test(l)) { if (f && /^new file/.test(l)) f.flag = 'added'; if (f && /^deleted file/.test(l)) f.flag = 'deleted'; continue; }
    if ((m = /^--- (?:a\/)?(.*)$/.exec(l))) { if (!f) { f = { path: m[1], rows: [], flag: '' }; files.push(f); } continue; }
    if ((m = /^\+\+\+ (?:b\/)?(.*)$/.exec(l))) { if (f && m[1] !== '/dev/null') f.path = m[1]; continue; }
    if ((m = /^@@ -(\d+)(?:,\d+)? \+(\d+)(?:,\d+)? @@ ?(.*)$/.exec(l))) { if (!f) { f = { path: '', rows: [], flag: '' }; files.push(f); } o = +m[1]; n = +m[2]; f.rows.push(['hunk', '', '', m[3] || '']); continue; }
    if (!f || l === '\\ No newline at end of file') continue;
    if (l.startsWith('+')) f.rows.push(['add', '', n++, l.slice(1)]);
    else if (l.startsWith('-')) f.rows.push(['del', o++, '', l.slice(1)]);
    else if (l.startsWith(' ') || l === '') { if (f.rows.length) f.rows.push(['ctx', o++, n++, l.slice(1)]); }
  }
  for (const f of files) while (f.rows.length && f.rows.at(-1)[0] === 'ctx' && !f.rows.at(-1)[3]) f.rows.pop();
  if (!files.length) return `<pre>${esc(t)}</pre>`;
  return files.map(f => {
    const add = f.rows.filter(r => r[0] === 'add').length, del = f.rows.filter(r => r[0] === 'del').length;
    return `<div class="file"><div class="fhead">${esc(f.path)}${f.flag ? ` <i>${f.flag}</i>` : ''}<span class="stat"><span class="pass">+${add}</span> <span class="fail">−${del}</span></span></div><table class="diff">`
      + f.rows.map(([k, a, b, c]) => k === 'hunk' ? `<tr class="hunk"><td colspan="3">⋯ ${esc(c)}</td></tr>` : `<tr class="${k}"><td class="ln">${a}</td><td class="ln">${b}</td><td class="code">${esc(c) || ' '}</td></tr>`).join('') + '</table></div>';
  }).join('');
}
const patchPre = (t, n = 20000) => prettyDiff(cut(t, n));
const det = (title, body, open) => body ? `<details${open ? ' open' : ''}><summary>${esc(title)}</summary>${body}</details>` : '';

// ---- steps: { kind, label, cost (micro-dollars), outcome, sub, body (html) } ----
function ampBlob(dir, hash) { // an address (a prefix of 6 digits or more) in the body's content store
  const d = join(dir, '.amorph/blob'); if (!hash || !existsSync(d)) return null;
  const f = readdirSync(d).find(n => n.startsWith(hash)); return f ? rd(join(d, f)) : null;
}
function amorphSteps(run, id, bodyDir, kin) {
  const rows = tsv(join(run, `${id}.arrivals.tsv`)); if (!rows.length) return [];
  const logDir = join(run, `${id}.varlog`), recs = {}, seen = {}, known = {};  // known: the last address seen for a unit
  const treeDir = join(bodyDir, '.amorph/tree');
  const log = sh('git', ['log', '--reverse', '--format=%H%x09%s'], treeDir).split('\n').filter(Boolean).map(l => l.split('\t'));
  let at = log.findIndex(c => c[1] === `base ${id}`), paid = [];
  if (at >= 0) for (let k = at + 1; k < log.length && !log[k][1].startsWith('base '); k++) paid.push(log[k][0]);
  const steps = [];
  for (const r of rows) {
    const [seq, path, model, tin, tout, cost, how, came, energy, , , npaid] = r;
    if (!(path in recs)) { const t = rd(join(logDir, path + '.am')); recs[path] = t ? t.split('\n').filter(l => l.startsWith('((said')) : []; }
    const total = rows.filter(x => x[1] === path).length, k = rows.filter(x => x[1] === path).indexOf(r), recL = recs[path];
    const rec = recL.length - total + k >= 0 ? recL[recL.length - total + k] : null, pr = rec ? parse(rec) : null;
    const said = pr && field(pr, 'said')?.[1], took = pr && field(pr, 'took')?.[1], value = pr && field(pr, 'value'), effect = pr ? field(pr, 'effect')?.slice(1) ?? [] : [];
    const landed = /^\(landed/.test(came), np = +npaid, wasPaid = steps.length ? np > steps.at(-1).np : np > (kin.paid0 ?? 0);
    const outcome = how === 'bound' ? 'bound' : path === 'sleep' ? 'sleep' : !landed ? 'bounced' : wasPaid ? 'paid' : 'landed';
    let units = '';
    for (const e of effect) {
      const name = e[0]?.s, nh = e[1]?.blob; if (!name) continue;
      const sw = value && JSON.stringify(value).includes('swap') ? findSwap(value, name) : null;
      const oldH = sw ?? known[name], oldT = oldH ? ampBlob(bodyDir, oldH) : null, newT = nh ? ampBlob(bodyDir, nh) : null;
      if (nh) known[name] = nh;
      units += det(`unit ${name}  ${oldH ? '#' + oldH.slice(0, 8) : '(none)'} -> ${nh ? '#' + nh.slice(0, 8) : 'removed'}`,
        (oldT == null && oldH ? '<p class="note">old blob is not in the store; shown as all new</p>' : '') + (newT == null && nh ? '<p class="note">new blob is not in the store</p>' : '') + patchPre(udiff(oldT, newT ?? '', `${name} (old)`, `${name} (new)`)), outcome !== 'bounced');
    }
    const commit = wasPaid && paid.length ? paid.shift() : null;
    const cpatch = commit ? sh('git', ['show', '--format=%h %s%n', commit], treeDir) : '';
    steps.push({ kind: path, label: `${seq}. ${path}`, cost: +cost, np, outcome, sub: `${model} in ${tin} out ${tout}, ${how}, energy ${energy}`,
      body: det('said', pre(typeof said === 'string' ? said : said ? showv(said) : '(no record kept)')) + det('took', pre(`${came}\n${took ? showv(took) : ''}`), true)
        + det('value', pre(value ? showv(value[1] ?? value) : ''), false) + units + det(`work tree commit ${commit ? commit.slice(0, 7) : ''}`, cpatch && patchPre(cpatch)) });
  }
  while (paid.length && steps.length) { const c = paid.shift(); steps.at(-1).body += det('work tree commit ' + c.slice(0, 7) + ' (not tied to an arrival)', patchPre(sh('git', ['show', '--format=%h %s%n', c], treeDir))); }
  return steps;
}
function findSwap(v, name) { // the old address a swap of the unit names: (swap "name" #old ...)
  if (!Array.isArray(v)) return null;
  if (isSym(v[0], 'swap') && v[1] === name && v[2]?.blob) return v[2].blob;
  for (const x of v) { const f = findSwap(x, name); if (f) return f; } return null;
}
function loopSteps(run, id) {
  const t = rd(join(run, `${id}.turns.json`)); if (!t) return [];
  return JSON.parse(t).map((u, i) => ({ kind: u.command == null ? 'end' : 'sh', label: `${i + 1}. ${u.command == null ? 'reply, no command' : 'sh'}`, cost: u.in * 2 + u.out * 10,
    outcome: u.command == null ? 'landed' : u.exit === 0 ? 'landed' : 'bounced', sub: u.command == null ? 'the loop ends' : `exit ${u.exit}, in ${u.in} out ${u.out}`,
    body: det('said', pre(u.said)) + (u.command == null ? '' : det('command', pre(u.command), true) + det('output tail', pre(u.tail))) }));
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
  for (const m of msgs) {
    const share = Math.round(total * w(m) / sum), calls = m.content.filter(c => c.type === 'tool_use'), said = m.content.filter(c => c.type === 'text').map(c => c.text).join('\n');
    if (!calls.length) { steps.push({ kind: 'text', label: `${steps.length + 1}. reply`, cost: share, approx: true, outcome: 'landed', sub: 'no tool call', body: det('said', pre(said), true) }); continue; }
    calls.forEach((c, j) => { const inp = c.input ?? {}, main = inp.command ?? inp.file_path ?? inp.pattern ?? inp.path ?? '', out = results[c.id] ?? '';
      steps.push({ kind: c.name, label: `${steps.length + 1}. ${c.name}`, cost: j ? 0 : share, approx: true, outcome: /^(Error|<tool_use_error>)/.test(out) ? 'bounced' : 'landed',
        sub: cut(String(main).split('\n')[0], 70), body: (j || !said ? '' : det('said', pre(said))) + det('input', pre(inp.command ?? JSON.stringify(inp, null, 1)), true) + det('result tail', pre(out.slice(-1500))) }); });
  }
  if (fin && steps.length) steps.at(-1).sub += `  (claude total ${usd(total)}, ${fin.num_turns} turns)`;
  return steps;
}

// ---- the page ----
const lanes = args.map(d => {
  const dir = resolve(d), name = basename(dir), arm = name.split('-')[0], res = tsv(join(dir, 'results.tsv')).slice(1);
  return { dir, name, arm, res };
});
const ids = [...new Set(lanes.flatMap(l => l.res.map(r => r[2])))];
const css = `body{font:13px/1.4 system-ui,sans-serif;margin:16px;color:#222;background:#fafafa}h1{font-size:18px;margin:0 0 4px}h2{font-size:14px;margin:22px 0 6px;border-bottom:1px solid #bbb;padding-bottom:2px}
.grid{display:grid;gap:12px;align-items:start}.lane{min-width:0}.lh{font-weight:600;padding:4px 6px;background:#333;color:#fff;border-radius:4px}.lh span{font-weight:400;opacity:.8}
.arrow{text-align:center;color:#888;line-height:14px;font-size:12px}.node{border:1px solid #ccc;border-left:6px solid #999;background:#fff;border-radius:4px;padding:3px 6px}
.node>summary{cursor:pointer;list-style:none}.node>summary b{font-weight:600}.sub{color:#666;font-size:11px;overflow-wrap:anywhere}.cost{float:right;color:#555;font-variant-numeric:tabular-nums}
.landed{border-left-color:#3a9a4a}.bounced{border-left-color:#d03a3a}.paid{border-left-color:#c79a00;background:#fffbe8}.bound{border-left-color:#2a6fd0}.sleep{border-left-color:#8a4fc0}.none{color:#999;font-style:italic}
.tag{display:inline-block;font-size:10px;padding:0 5px;border-radius:8px;color:#fff;background:#999;margin-right:4px;text-transform:uppercase}.tag.landed{background:#3a9a4a}.tag.bounced{background:#d03a3a}.tag.paid{background:#c79a00}.tag.bound{background:#2a6fd0}.tag.sleep{background:#8a4fc0}
details details{margin:4px 0 4px 6px}details>summary{cursor:pointer;color:#345;font-size:12px}pre{margin:2px 0;padding:4px;background:#f1f1f1;overflow:auto;max-height:340px;font:11px/1.3 ui-monospace,monospace;white-space:pre-wrap;overflow-wrap:anywhere}
.file{border:1px solid #d0d7de;border-radius:6px;margin:6px 0;overflow:hidden}.fhead{background:#f6f8fa;padding:4px 8px;font:12px ui-monospace,monospace;border-bottom:1px solid #d0d7de}.fhead i{color:#888}.stat{float:right}table.diff{border-collapse:collapse;width:100%;font:12px/1.45 ui-monospace,monospace}table.diff td{padding:0 6px;white-space:pre-wrap;vertical-align:top}td.ln{color:#8c959f;text-align:right;width:1%;user-select:none}tr.add td{background:#e6ffec}tr.add td.ln{background:#ccffd8}tr.del td{background:#ffebe9}tr.del td.ln{background:#ffd7d5}tr.hunk td{background:#ddf4ff;color:#57606a}.add{color:#116611;background:#e4f6e4}.del{color:#991111;background:#fbe6e6}.hunk{color:#666}.note{color:#a60;font-size:11px;margin:2px 0}.pass{color:#3a9a4a}.fail{color:#d03a3a}.legend{margin:6px 0}`;
let html = `<!doctype html><html><head><meta charset="utf-8"><title>amorph bench trace</title><style>${css}</style></head><body><h1>amorph bench trace</h1>
<div class="legend">${['landed', 'bounced', 'paid', 'bound', 'sleep'].map(o => `<span class="tag ${o}">${o}</span>`).join('')} Click a step to see what was said or run, the result and the code change. Cost per step, and the running cost of the lane under it.</div>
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
    try { steps = 'ASH'.includes(l.arm) ? amorphSteps(l.dir, id, join(l.dir, g), { paid0: l.paid0 ?? 0 }) : l.arm === 'L' ? loopSteps(l.dir, id) : claudeSteps(l.dir, id); }
    catch (e) { steps = [{ kind: 'error', label: 'trace error', cost: 0, outcome: 'bounced', sub: e.message, body: '' }]; }
    if (steps.length && steps.at(-1).np != null) l.paid0 = steps.at(-1).np;
    const patch = rd(join(l.dir, `${id}.patch`));
    const last = steps.at(-1); if (last) last.body += det(`the task's patch (git diff base)${'ASH'.includes(l.arm) ? ', all steps' : ''}`, patchPre(patch || '(empty)'), true);
    const verdict = `<span class="${r[3] === 'PASS' ? 'pass' : 'fail'}">${esc(r[3])}</span>`;
    html += `<div class="lane"><div class="sub">${esc(l.name)} ${esc(id)}: hidden ${verdict}, paid ${esc(r[4])}, ${esc(r[5])} thoughts or turns, ${esc(r[6])} micro-dollars</div>`;
    if (!steps.length) html += `<div class="node none">no steps captured${patch ? '' : ' (and no patch)'}</div>`;
    steps.forEach((s, i) => {
      run[l.name] += s.cost;
      html += (i ? '<div class="arrow">&#8595;</div>' : '') + `<details class="node ${s.outcome}"><summary><span class="cost">${s.approx ? '~' : ''}${usd(s.cost)} <small>&Sigma;${usd(run[l.name])}</small></span><span class="tag ${s.outcome}">${s.outcome}</span><b>${esc(s.label)}</b><div class="sub">${esc(s.sub)}</div></summary>${s.body}</details>`;
    });
    html += '</div>';
  }
  html += '</div>';
}
html += '</body></html>\n';
if (outFile) writeFileSync(outFile, html); else process.stdout.write(html);
