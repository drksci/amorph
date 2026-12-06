// report: what lab/colony/run.sh needs that the shell does badly. Reads files only; never calls a model.
//   node report.mjs library <organism dir> <arm dir>   today's top-level *.am words, each as a unit (u name true term) that nothing reaches; comments dropped, names the seed has skipped
//   node report.mjs contracts <arm dir>                the units whose contract is not true, or that stand under a food's or an etc/law/ contract, one name a line (for the mutant report)
//   node report.mjs summary <arm dir> <arm>            one line per measure, per run: units over time, contracts, food eaten, depth of unit references, view swaps, paths
import { readdirSync, readFileSync, writeFileSync, existsSync } from 'node:fs';
import { join } from 'node:path';
import { createHash } from 'node:crypto';

const tokens = s => (s.match(/"(?:[^"\\]|\\.)*"|[()']|;[^\n]*|[^\s()';"]+/g) || []).filter(x => x[0] !== ';');
function read(s) {
  const t = tokens(s); let i = 0;
  const one = () => { const x = t[i++]; if (x === "'") return ['quote', one()]; if (x === '(') { const l = []; while (t[i] !== ')' && i < t.length) l.push(one()); i++; return l; } return x[0] === '"' ? { s: JSON.parse(x.replace(/\n/g, '\\n')) } : x; };
  return one();
}
const byHash = {};
const units = dir => {
  const out = {};
  const walk = rel => { for (const e of readdirSync(join(dir, rel), { withFileTypes: true })) {
    const p = rel ? rel + '/' + e.name : e.name;
    if (e.name.startsWith('.') || ['proc', 'var', 'dev', 'etc', 'lib'].includes(p)) continue;
    if (e.isDirectory()) walk(p); else if (p.endsWith('.am')) { const u = read(readFileSync(join(dir, p), 'utf8')); if (Array.isArray(u) && u[0] === 'u' && u.length === 4 && !(Array.isArray(u[3]) && u[3].length === 1 && u[3][0] === '_')) { out[p.slice(0, -3)] = u; const b = readFileSync(join(dir, p)); byHash[createHash('sha1').update(`blob ${b.length}\0`).update(b).digest('hex')] = p.slice(0, -3); } }
  } };
  walk(''); return out;
};
const [mode, a, b] = process.argv.slice(2);
if (mode === 'library') {
  let n = 0;
  for (const f of readdirSync(a).filter(f => f.endsWith('.am')).sort()) {
    const name = f.slice(0, -3), dest = join(b, f);
    if (existsSync(dest)) continue;
    writeFileSync(dest, `(u ${name} true ${tokens(readFileSync(join(a, f), 'utf8')).join(' ').replace(/' /g, "'").replace(/\( /g, '(').replace(/ \)/g, ')')})\n`); n++;
  }
  console.log(n);
} else if (mode === 'contracts') {
  // a filled food stands under its Lean contract, a unit the laws name under theirs
  const laws = existsSync(join(a, 'etc/law')) ? readdirSync(join(a, 'etc/law')).map(f => f.replace(/\.am$/, '')) : [];
  for (const [n, u] of Object.entries(units(a))) if (u[2] !== 'true' || laws.some(k => n === k || n.startsWith(k + '/'))) console.log(n);
} else if (mode === 'summary') {
  const us = units(a), names = Object.keys(us), rows = existsSync(join(a, '.amorph/arrivals.tsv')) ? readFileSync(join(a, '.amorph/arrivals.tsv'), 'utf8').split('\n').filter(Boolean).map(l => l.split('\t')) : [];
  // a unit refers to another when the other's name is a symbol in its contract or impl, a whole word in a string there (a Lean body), or its #address (a vtable slot)
  const syms = (x, acc) => { if (Array.isArray(x)) x.forEach(y => syms(y, acc)); else if (typeof x === 'string') acc.add(byHash[x.slice(1)] ?? x); else if (x && x.s) for (const w of x.s.match(/[A-Za-z][\w/'-]*/g) || []) acc.add(w); return acc; };
  const refs = Object.fromEntries(names.map(n => [n, [...syms([us[n][2], us[n][3]], new Set())].filter(m => m !== n && us[m])]));
  const depth = {}, d = (n, stack = []) => depth[n] ??= stack.includes(n) ? 0 : 1 + Math.max(0, ...refs[n].map(m => d(m, [...stack, n])));
  names.forEach(n => d(n));
  const deepest = names.sort((x, y) => depth[y] - depth[x])[0];
  const ledger = existsSync(join(a, 'proc/ledger.am')) ? readFileSync(join(a, 'proc/ledger.am'), 'utf8') : '';
  const eaten = (/\(eaten \(([^)]*)\)\)/.exec(ledger)?.[1] ?? '').split(' ').filter(Boolean), spent = Number(/\(spent ([\d.]+)\)/.exec(ledger)?.[1] ?? 0);
  const landed = rows.filter(r => /^\(landed [^)]/.test(r[7])), view = landed.filter(r => /[( ](view|sense\/[\w/-]+)[ )]/.test(r[7])).length;
  const firstEat = rows.reduce((acc, r, i) => { if (i === 0 || r[11] !== rows[i - 1][11]) acc.push(`${r[0]}:${r[11]}`); return acc; }, []).filter(x => !x.endsWith(':0'));
  console.log(`${b}\treplies\t${rows.length}`);
  console.log(`${b}\tlanded with a swap\t${landed.length}`);
  console.log(`${b}\tunits over time\t${rows.map(r => r[9]).join(',')}`);
  console.log(`${b}\tcontracts\t${names.filter(n => us[n][2] !== 'true').sort().join(',')}`);
  console.log(`${b}\tfood eaten\t${eaten.length}${eaten.length ? ' (' + eaten.join(',') + ')' : ''}`);
  console.log(`${b}\teaten by reply\t${firstEat.join(',')}`);
  console.log(`${b}\tenergy per food\t${eaten.length ? Math.round(spent / eaten.length) : '-'}`);
  console.log(`${b}\tdepth of unit references\t${deepest ? depth[deepest] + ' (' + deepest + ')' : 0}`);
  console.log(`${b}\tview or sense/ swaps landed\t${view}`);
  console.log(`${b}\tpaths opened\t${[...new Set(rows.map(r => r[1]))].join(',')}`);
}
