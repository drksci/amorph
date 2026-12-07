// doc/figs-bench: draws doc/fig/bench.svg and doc/fig/seasons.svg from committed results. `node doc/figs-bench.mjs`. Reads, writes, calls nothing.
// bench.svg: lab/bench/results/{A,V,L}-{3,4,5}.tsv (C3, converters + small tasks) and lab/bench/runs/c4/{A,V,L}-1/results.tsv (C4, blocksworld).
// seasons.svg: lab/life/runs/seasons/v3/{A,B}{1,2,3}.tsv, energy at the end of each round, thought priced 20x.
import { readFileSync, writeFileSync } from 'node:fs'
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
