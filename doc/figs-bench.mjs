// doc/figs-bench: draws doc/fig/bench.svg and doc/fig/seasons.svg from committed results. `node doc/figs-bench.mjs`. Reads, writes, calls nothing.
// bench.svg: lab/bench/results/{A,V,L}-{3,4,5}.tsv (C3, converters + small tasks) and lab/bench/runs/c4/{A,V,L}-1/results.tsv (C4, blocksworld).
// seasons.svg: lab/life/runs/seasons/v3/{A,B}{1,2,3}.tsv, energy at the end of each round, thought priced 20x.
import { readFileSync, writeFileSync, existsSync } from 'node:fs'
import { count } from '../lab/bench/tokens.mjs'
const root = new URL('..', import.meta.url).pathname
const tsv = p => { const [h, ...r] = readFileSync(root + p, 'utf8').trim().split('\n').map(l => l.split('\t')); return r.map(x => Object.fromEntries(h.map((k, i) => [k, x[i]]))) }
const F = 'system-ui,-apple-system,"Segoe UI",Helvetica,Arial,sans-serif'
const css = `<style>.t{font:600 15px ${F};fill:#1f2328}.s{font:12px ${F};fill:#59636e}.l{font:12px ${F};fill:#1f2328}.b{font:600 12px ${F};fill:#1f2328}
.ax{stroke:#59636e;stroke-width:1;fill:none}.gr{stroke:#59636e;stroke-opacity:.18}
@media (prefers-color-scheme:dark){.t,.l,.b{fill:#e6edf3}.s{fill:#9198a1}.ax{stroke:#9198a1}.gr{stroke:#9198a1}}</style>`
const col = { A: '#257de0', V: '#e76624', L: '#8a8f98', B: '#e5484d' }
const name = { A: 'amorph', V: 'Claude Code (claude -p)', L: 'plain tool loop' }

// bench: two panels, total $ per run (dots) and mean (bar), pass count as label
const sum = rows => ({ pass: rows.filter(r => r.hidden === 'PASS').length, n: rows.length, usd: rows.reduce((a, r) => a + +r.cost, 0) / 1e6 })
const panels = [
  { title: 'C3: 12 coding tasks (Python), 3 seeds', runs: a => [3, 4, 5].map(s => sum(tsv(`lab/bench/results/${a}-${s}.tsv`))) },
  { title: 'C4: blocksworld planning, 5 instances', runs: a => [sum(tsv(`lab/bench/runs/c4/${a}-1/results.tsv`))] },
]
let W = 860, H = 330, o = [], pw = 380
o.push(`<text class="t" x="20" y="26">Same model, same effort, same tasks and checks: total API cost per run</text>`)
panels.forEach((p, i) => {
  const x0 = 70 + i * (pw + 50), y0 = 270, h = 190, data = ['A', 'V', 'L'].map(a => [a, p.runs(a)])
  const max = Math.max(...data.flatMap(([, r]) => r.map(x => x.usd))) * 1.15
  o.push(`<text class="b" x="${x0}" y="58">${p.title}</text>`)
  for (let k = 0; k <= 4; k++) { const v = max * k / 4, y = y0 - h * k / 4; o.push(`<line class="gr" x1="${x0}" x2="${x0 + pw - 20}" y1="${y}" y2="${y}"/><text class="s" x="${x0 - 6}" y="${y + 4}" text-anchor="end">$${v.toFixed(2)}</text>`) }
  data.forEach(([a, r], j) => {
    const cx = x0 + 30 + j * 115, m = r.reduce((s, x) => s + x.usd, 0) / r.length, bh = h * m / max
    o.push(`<rect x="${cx}" y="${y0 - bh}" width="70" height="${bh}" fill="${col[a]}" fill-opacity=".85" rx="2"/>`)
    r.forEach((x, q) => o.push(`<circle cx="${cx + 20 + q * 15}" cy="${y0 - h * x.usd / max}" r="3.5" fill="#fff" stroke="#1f2328" stroke-width="1"/>`))
    o.push(`<text class="b" x="${cx + 35}" y="${y0 - bh - 8}" text-anchor="middle">$${m.toFixed(3)}</text>`)
    o.push(`<text class="l" x="${cx + 35}" y="${y0 + 16}" text-anchor="middle">${a === 'A' ? 'amorph' : a === 'V' ? 'Claude Code' : 'tool loop'}</text>`)
    o.push(`<text class="s" x="${cx + 35}" y="${y0 + 31}" text-anchor="middle">pass ${r.map(x => x.pass).join(', ')} of ${r[0].n}</text>`)
  })
  o.push(`<line class="ax" x1="${x0}" x2="${x0 + pw - 20}" y1="${y0}" y2="${y0}"/>`)
})
writeFileSync(root + 'doc/fig/bench.svg', `<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}" viewBox="0 0 ${W} ${H}">${css}${o.join('')}</svg>\n`)

// seasons: energy by round
o = []; W = 960; H = 360
const x0 = 80, y0 = 300, w = 620, h = 230, R = 8, E = 2e6
o.push(`<text class="t" x="20" y="26">Thought priced 20x, 8 rounds of number wants (rounds 5-8 are repeats only): energy at the end of each round</text>`)
for (let k = 0; k <= 4; k++) { const v = E * k / 4, y = y0 - h * k / 4; o.push(`<line class="gr" x1="${x0}" x2="${x0 + w}" y1="${y}" y2="${y}"/><text class="s" x="${x0 - 6}" y="${y + 4}" text-anchor="end">${(v / 1e6).toFixed(1)}M</text>`) }
for (let r = 0; r <= R; r++) o.push(`<text class="s" x="${x0 + w * r / R}" y="${y0 + 18}" text-anchor="middle">${r}</text>`)
o.push(`<text class="s" x="${x0 + w / 2}" y="${y0 + 36}" text-anchor="middle">round</text><line class="ax" x1="${x0}" x2="${x0 + w}" y1="${y0}" y2="${y0}"/>`)
const X = r => x0 + w * r / R, Y = e => y0 - h * Math.max(0, Math.min(E, e)) / E
for (const arm of ['A', 'B']) for (const s of [1, 2, 3]) {
  const rows = tsv(`lab/life/runs/seasons/v3/${arm}${s}.tsv`), last = {}
  for (const r of rows) last[r.round] = +r.energy
  const pts = [[0, 1e6], ...Object.keys(last).map(Number).sort((a, b) => a - b).map(r => [r, last[r]])]
  o.push(`<polyline fill="none" stroke="${col[arm]}" stroke-width="2.2" points="${pts.map(([r, e]) => `${X(r)},${Y(e)}`).join(' ')}"/>`)
  const [lr, le] = pts.at(-1)
  if (le <= 0 || lr < R) o.push(`<text x="${X(lr)}" y="${Y(le) + 4}" text-anchor="middle" font-size="16" fill="${col.B}">✕</text><text class="s" x="${X(lr) + 10}" y="${Y(le) - 6}">starved, round ${le <= 0 ? lr : lr + 1}</text>`)
}
o.push(`<rect x="${x0 + w + 24}" y="90" width="14" height="4" fill="${col.A}"/><text class="l" x="${x0 + w + 44}" y="96">amorph + binder (3 seeds)</text>`)
o.push(`<text class="s" x="${x0 + w + 44}" y="112">47/47 paid, 0 thoughts</text><text class="s" x="${x0 + w + 44}" y="126">in rounds 5-8</text>`)
o.push(`<rect x="${x0 + w + 24}" y="160" width="14" height="4" fill="${col.B}"/><text class="l" x="${x0 + w + 44}" y="166">no binder (3 seeds)</text>`)
o.push(`<text class="s" x="${x0 + w + 44}" y="182">one thought per round;</text><text class="s" x="${x0 + w + 44}" y="196">2 of 3 starved</text>`)
writeFileSync(root + 'doc/fig/seasons.svg', `<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}" viewBox="0 0 ${W} ${H}">${css}${o.join('')}</svg>\n`)

// courier.svg: lab/bench/runs/courier/{R,A,V}-1/results.tsv, cumulative cost by day; days paid by the reflex (bound) marked; the rule change at day 11
function daysFig(dir, out, title, sub, rule, metric = 'cost', seed = 1) {
  const arms = [['R', 'amorph with its reuse reflex', '#257de0'], ['A', 'amorph without the reflex', '#7fb2ec'], ['V', 'Claude Code (claude -p)', '#e76624'], ['W', 'Claude Code + the same reflex', '#f2a679']]
  const runs = arms.map(([a]) => { try { return tsv(`${dir}/${a}-${seed}/results.tsv`) } catch { return [] } })
  const W = 1040, H = 420, x0 = 80, y0 = 340, w = 560, h = 270, N = 20
  const val = x => metric === 'wall' ? +x.wall : +x.cost / 1e6, unit = v => metric === 'wall' ? (max >= 180 ? (v / 60).toFixed(1) + ' min' : v.toFixed(0) + ' s') : '$' + v.toFixed(2)
  const cum = runs.map(r => { let s = 0; return r.map(x => (s += val(x))) })
  const max = Math.max(0.01, ...cum.flat()) * 1.1, X = d => x0 + w * d / N, Y = v => y0 - h * v / max, o = []
  o.push(`<text class="t" x="20" y="26">${title}</text>`)
  o.push(`<text class="s" x="20" y="46">${sub}</text>`)
  for (let k = 0; k <= 4; k++) { const v = max * k / 4; o.push(`<line class="gr" x1="${x0}" x2="${x0 + w}" y1="${Y(v)}" y2="${Y(v)}"/><text class="s" x="${x0 - 6}" y="${Y(v) + 4}" text-anchor="end">${unit(v)}</text>`) }
  for (let d = 0; d <= N; d += 5) o.push(`<text class="s" x="${X(d)}" y="${y0 + 18}" text-anchor="middle">${d}</text>`)
  o.push(`<text class="s" x="${x0 + w / 2}" y="${y0 + 36}" text-anchor="middle">day</text><line class="ax" x1="${x0}" x2="${x0 + w}" y1="${y0}" y2="${y0}"/>`)
  o.push(`<line x1="${X(10)}" x2="${X(10)}" y1="${y0}" y2="${y0 - h}" stroke="#e5484d" stroke-dasharray="4 4"/><text class="s" x="${X(10) + 6}" y="${y0 - h + 12}">${rule}</text>`)
  runs.forEach((r, i) => {
    if (!r.length) return
    const [a, label, c] = arms[i], pts = [[0, 0], ...cum[i].map((v, d) => [d + 1, v])]
    o.push(`<polyline fill="none" stroke="${c}" stroke-width="2.5" points="${pts.map(([d, v]) => `${X(d)},${Y(v)}`).join(' ')}"/>`)
    r.forEach((x, d) => { if (+x.bound > 0 && +x.thoughts === 0) o.push(`<circle cx="${X(d + 1)}" cy="${Y(cum[i][d])}" r="3.5" fill="${c}"/>`); if (x.hidden !== 'PASS') o.push(`<text x="${X(d + 1)}" y="${Y(cum[i][d]) - 6}" text-anchor="middle" font-size="12" fill="#e5484d">✕</text>`) })
    const pass = r.filter(x => x.hidden === 'PASS').length, free = r.filter(x => +x.bound > 0 && +x.thoughts === 0).length
    const ly = 90 + i * 58
    o.push(`<rect x="${x0 + w + 30}" y="${ly}" width="14" height="4" fill="${c}"/><text class="l" x="${x0 + w + 50}" y="${ly + 6}">${label}</text>`)
    o.push(`<text class="s" x="${x0 + w + 50}" y="${ly + 22}">${metric === 'wall' ? unit(cum[i].at(-1)) + ' wall time' : '$' + cum[i].at(-1).toFixed(3)} for ${r.length} days, ${pass} routes valid</text>`)
    if (a === 'R' || a === 'W') o.push(`<text class="s" x="${x0 + w + 50}" y="${ly + 36}">dots: ${free} days by the reflex, no model call</text>`)
  })
  writeFileSync(root + out, `<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}" viewBox="0 0 ${W} ${H}">${css}${o.join('')}</svg>\n`)
}
daysFig('lab/bench/runs/courier', 'doc/fig/courier.svg', "A courier's day, 20 mornings: cumulative API cost of planning each day's route", '12 to 63 stops with delivery windows and a km cap; from day 11 a lunch break is required. Same model, same effort, same checker.', 'lunch break required from day 11')
try { daysFig('lab/bench/runs/rosa', 'doc/fig/rosa.svg', "Rosa's Flowers, 20 mornings in Manhattan: cumulative API cost of planning the van's route", 'Real Manhattan places on the street grid, 12 to 63 deliveries a day with windows and a km cap. Day 11: a new rule, the checker changes. Same model, effort, checker.', 'day 11: Sam needs a lunch break (new rule)') } catch (e) { console.error('rosa: ' + e.message) }
daysFig('lab/bench/runs/courier', 'doc/fig/courier-time.svg', "A courier's day, 20 mornings: cumulative wall time", 'Seconds from task posted to checked route, per arm: model time plus checks and replays.', 'lunch break required from day 11', 'wall')
try { daysFig('lab/bench/runs/rosa', 'doc/fig/rosa-time.svg', "Rosa's Flowers, 20 mornings: cumulative wall time", 'Seconds from manifest posted to checked route, per arm: model time plus checks and replays.', 'day 11: new lunch-break rule', 'wall') } catch (e) { console.error('rosa-time: ' + e.message) }

// tokens.svg: tokens per run (in as input-token equivalents, one formula for every arm; out), lab/bench/tokens.mjs over the day series
{
  const sets = [["Rosa's Flowers, 20 mornings", 'lab/bench/runs/rosa'], ["A courier's day, 20 mornings", 'lab/bench/runs/courier']]
  const arms = [['R', 'amorph + reflex', '#257de0'], ['W', 'Claude Code + reflex', '#f2a679'], ['V', 'Claude Code', '#e76624'], ['A', 'amorph, no reflex', '#7fb2ec']]
  const data = sets.map(([t, d]) => [t, arms.filter(([a]) => existsSync(root + `${d}/${a}-1/results.tsv`)).map(([a, l, c]) => [l, c, count(root + `${d}/${a}-1`)])])
  const max = Math.max(...data.flatMap(([, r]) => r.map(x => x[2].total))) * 1.12
  const W = 960, x0 = 190, w = 560, rowH = 26, o = []; let y = 64
  o.push(`<text class="t" x="20" y="26">Tokens spent over twenty mornings: input (cache-weighted, same formula for every arm) and output</text>`)
  for (const [t, r] of data) {
    o.push(`<text class="b" x="20" y="${y + 4}">${t}</text>`); y += 14
    for (const [l, c, k] of r) {
      const wi = w * k.in / max, wo = w * k.out / max
      o.push(`<text class="l" x="${x0 - 8}" y="${y + 15}" text-anchor="end">${l}</text><rect x="${x0}" y="${y + 3}" width="${wi}" height="16" fill="${c}"/><rect x="${x0 + wi}" y="${y + 3}" width="${wo}" height="16" fill="${c}" fill-opacity=".45"/>`)
      o.push(`<text class="s" x="${x0 + wi + wo + 8}" y="${y + 15}">${(k.total / 1000).toFixed(1)}k  (in ${(k.in / 1000).toFixed(1)}k, out ${(k.out / 1000).toFixed(1)}k)</text>`)
      y += rowH
    }
    y += 18
  }
  o.push(`<text class="s" x="${x0}" y="${y}">solid: input; pale: output</text>`)
  writeFileSync(root + 'doc/fig/tokens.svg', `<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${y + 16}" viewBox="0 0 ${W} ${y + 16}">${css}${o.join('')}</svg>\n`)
}

// courier-2.svg: the courier replication, seed 2 (R and V only)
try { if (existsSync(root + 'lab/bench/runs/courier/R-2/results.tsv')) daysFig('lab/bench/runs/courier', 'doc/fig/courier-2.svg', "A courier's day, replication (seed 2): cumulative API cost", 'A fresh seed: new manifests, same rules. amorph with the reflex against Claude Code.', 'lunch break required from day 11', 'cost', 2) } catch (e) { console.error('courier-2: ' + e.message) }

// summary.svg: every benchmark, total API cost per run for each arm, one row per benchmark
{
  const S = rows => rows.reduce((a, r) => a + +r.cost, 0) / 1e6, P = rows => rows.filter(r => r.hidden === 'PASS').length
  const run = p => { try { return tsv(p) } catch { return null } }
  const mean = ps => { const rs = ps.map(run).filter(Boolean); return rs.length ? { usd: rs.reduce((a, r) => a + S(r), 0) / rs.length, pass: rs.map(P).join(', '), n: rs[0].length } : null }
  const benches = [
    ["Rosa's Flowers, 20 days", { R: mean(['lab/bench/runs/rosa/R-1/results.tsv']), W: mean(['lab/bench/runs/rosa/W-1/results.tsv']), V: mean(['lab/bench/runs/rosa/V-1/results.tsv']), A: mean(['lab/bench/runs/rosa/A-1/results.tsv']) }],
    ["Courier, 20 days, seed 1", { R: mean(['lab/bench/runs/courier/R-1/results.tsv']), V: mean(['lab/bench/runs/courier/V-1/results.tsv']), A: mean(['lab/bench/runs/courier/A-1/results.tsv']) }],
    ["Courier, 20 days, seed 2", { R: mean(['lab/bench/runs/courier/R-2/results.tsv']), V: mean(['lab/bench/runs/courier/V-2/results.tsv']) }],
    ['Coding, 12 tasks, mean of 3 seeds', { A: mean([3, 4, 5].map(s => `lab/bench/results/A-${s}.tsv`)), V: mean([3, 4, 5].map(s => `lab/bench/results/V-${s}.tsv`)), L: mean([3, 4, 5].map(s => `lab/bench/results/L-${s}.tsv`)) }],
    ['Blocksworld planning, 5 instances', { A: mean(['lab/bench/runs/c4/A-1/results.tsv']), V: mean(['lab/bench/runs/c4/V-1/results.tsv']), L: mean(['lab/bench/runs/c4/L-1/results.tsv']) }],
  ]
  const arm = { R: ['amorph + reflex', '#257de0'], A: ['amorph', '#7fb2ec'], W: ['Claude Code + reflex', '#f2a679'], V: ['Claude Code', '#e76624'], L: ['plain tool loop', '#8a8f98'] }
  const W = 960, x0 = 330, w = 470, bh = 15, o = []; let y = 60
  const max = Math.max(...benches.flatMap(([, d]) => Object.values(d).filter(Boolean).map(x => x.usd))) * 1.05
  o.push(`<text class="t" x="20" y="26">Every benchmark, same model, same effort, same tasks and checkers: total API cost per run</text>`)
  o.push(`<text class="s" x="20" y="44">Bars share one dollar axis. Labels: cost, then checks passed.</text>`)
  for (const [t, d] of benches) {
    o.push(`<text class="b" x="20" y="${y + 12}">${t}</text>`)
    for (const k of ['R', 'A', 'W', 'V', 'L']) {
      const x = d[k]; if (!x) continue
      const bw = Math.max(1.5, w * x.usd / max)
      o.push(`<text class="l" x="${x0 - 8}" y="${y + 12}" text-anchor="end">${arm[k][0]}</text><rect x="${x0}" y="${y + 1}" width="${bw}" height="${bh}" fill="${arm[k][1]}" rx="2"/><text class="s" x="${x0 + bw + 6}" y="${y + 12}">$${x.usd.toFixed(3)} · ${x.pass} of ${x.n}</text>`)
      y += bh + 5
    }
    y += 16
  }
  writeFileSync(root + 'doc/fig/summary.svg', `<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${y}" viewBox="0 0 ${W} ${y}">${css}${o.join('')}</svg>\n`)
}

// idea.svg: the reflex as a schematic. Stimulus -> replay checked memories -> check -> answer for $0, or think -> new memory lands only if its check passes
{
  const o = [], box = (x, y, w, h, t, s, c = '#257de0') => o.push(`<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="8" fill="${c}" fill-opacity=".10" stroke="${c}" stroke-width="1.5"/><text class="b" x="${x + w / 2}" y="${y + (s ? 24 : h / 2 + 4)}" text-anchor="middle">${t}</text>${s ? s.split('|').map((l, i) => `<text class="s" x="${x + w / 2}" y="${y + 42 + i * 15}" text-anchor="middle">${l}</text>`).join('') : ''}`)
  const arr = (pts, lab, lx, ly) => o.push(`<polyline class="ax" points="${pts}" marker-end="url(#a)"/>${lab ? `<text class="s" x="${lx}" y="${ly}">${lab}</text>` : ''}`)
  o.push(`<defs><marker id="a" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto"><path d="M0 0L10 5L0 10z" fill="#59636e"/></marker></defs>`)
  o.push(`<text class="t" x="20" y="28">The reflex: a method is memory that carries its own check</text>`)
  box(20, 60, 170, 80, 'A stimulus arrives', "today's manifest|+ its checker (check.py)", '#8a8f98')
  box(250, 60, 210, 80, 'Reflex: replay memory', 'the latest methods that passed,|run against the new check', '#257de0')
  box(530, 52, 200, 96, 'Check passes', 'answer lands|no model call, $0|(17 of 20 Rosa mornings)', '#2da44e')
  box(250, 210, 210, 80, 'Think: call the model', 'only when no memory passes|(learn, outgrow, rule change)', '#e76624')
  box(530, 210, 200, 80, 'New method lands', 'whole or not at all:|only if its check passes', '#8250df')
  arr('190,100 246,100'); arr('460,100 526,100', 'pass', 476, 92)
  arr('355,140 355,206', 'all fail', 362, 178)
  arr('460,250 526,250')
  o.push(`<polyline class="ax" points="630,210 630,152" marker-end="url(#a)"/><text class="s" x="638" y="186">and answers</text>`)
  o.push(`<polyline class="ax" stroke-dasharray="4 4" points="630,290 630,322 220,322 220,124 246,124" marker-end="url(#a)" fill="none"/><text class="s" x="232" y="340">kept as memory: a unit (name, contract, impl), searchable, linked by the names it cites; the reflex replays it next time</text>`)
  o.push(`<text class="s" x="20" y="372">In amorph the reflex is ten lines of the body's own code (bind/again); the same idea bolted onto Claude Code as a shell wrapper did as well.</text>`)
  writeFileSync(root + 'doc/fig/idea.svg', `<svg xmlns="http://www.w3.org/2000/svg" width="980" height="386" viewBox="0 0 980 386">${css}${o.join('')}</svg>\n`)
}
