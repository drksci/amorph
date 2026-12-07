// doc/figs-arch: draws the architecture diagrams in doc/fig/ (arch, memory, pulse), each as a light and a dark file. `node doc/figs-arch.mjs`.
// Schematic, except pulse.svg's bars, read from lab/pulse/results/*.tsv. Reads, writes, calls nothing.
import { readFileSync, writeFileSync } from 'node:fs'
const root = new URL('..', import.meta.url).pathname
const F = 'system-ui,-apple-system,"Segoe UI",Helvetica,Arial,sans-serif', M = 'ui-monospace,SFMono-Regular,Menlo,Consolas,monospace'
const css = `<style>.t{font:600 15px ${F};fill:#1f2328}.s{font:12px ${F};fill:#59636e}.l{font:12px ${F};fill:#1f2328}.b{font:600 12px ${F};fill:#1f2328}.h{font:600 13px ${F};fill:#1f2328}
.m{font:11.5px ${M};fill:#1f2328}.ms{font:11.5px ${M};fill:#59636e}.ax{stroke:#59636e;stroke-width:1.2;fill:none}.gr{stroke:#59636e;stroke-opacity:.18}.pn{fill:#f6f8fa;stroke:#d1d9e0}
@media (prefers-color-scheme:dark){.t,.l,.b,.h,.m{fill:#e6edf3}.s,.ms{fill:#9198a1}.ax{stroke:#9198a1}.gr{stroke:#9198a1}.pn{fill:#161b22;stroke:#3d444d}}</style>`
const C = { body: '#257de0', kernel: '#8250df', model: '#e76624', world: '#8a8f98', ok: '#2da44e', bad: '#e5484d', mem: '#bf8700' }
const defs = `<defs><marker id="a" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto"><path d="M0 0L10 5L0 10z" fill="#8a8f98"/></marker></defs>`
const esc = s => String(s).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;')
function fig(name, W, H, title, sub, draw) {
  const o = [`<text class="t" x="20" y="28">${esc(title)}</text>`]
  if (sub) o.push(`<text class="s" x="20" y="47">${esc(sub)}</text>`)
  draw(o)
  writeFileSync(root + `doc/fig/${name}.svg`, `<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}" viewBox="0 0 ${W} ${H}">${css}${defs}${o.join('')}</svg>\n`)
}
const box = (o, x, y, w, h, c, title, lines = [], mono = false) => {
  o.push(`<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="8" fill="${c}" fill-opacity=".09" stroke="${c}" stroke-width="1.4"/>`)
  if (title) o.push(`<text class="b" x="${x + 12}" y="${y + 20}">${esc(title)}</text>`)
  lines.forEach((l, i) => o.push(`<text class="${mono ? 'm' : 's'}" x="${x + 12}" y="${y + (title ? 40 : 20) + i * 16}">${esc(l)}</text>`))
}
const arrow = (o, pts, dash) => o.push(`<polyline class="ax" ${dash ? 'stroke-dasharray="4 4"' : ''} points="${pts}" marker-end="url(#a)"/>`)
const label = (o, x, y, t, anchor = 'start') => o.push(`<text class="s" x="${x}" y="${y}" text-anchor="${anchor}">${esc(t)}</text>`)

// arch: world, body, kernel, model
fig('arch', 1000, 470, 'amorph at a glance: the body is code, the kernel is its brain stem, the model is a device', 'Everything above the kernel is units (u name contract impl) in one git tree; the kernel alone touches the tree, the ledger and the outside world.', o => {
  box(o, 20, 70, 180, 130, C.world, 'World', ['a task arrives each morning:', 'manifest.json + check.py', 'posted as a want with a', 'hole: (u want/N7 (sh ...) (_))'])
  box(o, 240, 70, 520, 230, C.body, 'Body: a tree of units, content-addressed in git')
  const tiles = [['want/', 'tasks with holes'], ['bind/', 'reflexes'], ['sense/', 'what is shown'], ['tick', 'the heartbeat'], ['view', 'builds the prompt'], ['find, links', 'memory search'], ['op/', 'contract operators'], ['etc/law', 'laws'], ['proc/ledger', 'energy, paid'], ['var/log', 'its own record'], ['dev/think', 'the model device'], ['etc/sys', 'the language']]
  tiles.forEach(([n, d], i) => { const x = 254 + (i % 4) * 126, y = 102 + Math.floor(i / 4) * 64; o.push(`<rect class="pn" x="${x}" y="${y}" width="118" height="54" rx="6"/><text class="m" x="${x + 8}" y="${y + 21}">${esc(n)}</text><text class="s" x="${x + 8}" y="${y + 40}">${esc(d)}</text>`) })
  box(o, 240, 330, 520, 120, C.kernel, 'Kernel (body/kernel.ts): the brain stem', ['eval the term language · swap: compare-and-swap, a step lands whole or not at all', 'contracts: sh checks run in a throwaway copy, Lean propositions checked by Lean', 'ledger: every thought, node and sh run debits energy; a paid want credits it', 'race / par: flights in parallel, the first that lands wins, the rest are cut · trace'])
  box(o, 796, 70, 194, 130, C.model, 'Model (a device)', ['(think path model prompt)', 'system: etc/sys, the language', 'prompt: what view renders', 'reply: a term the kernel runs'])
  box(o, 800, 330, 180, 120, C.ok, 'Effects', ['a want paid: energy in', 'a unit swapped: the body', 'changed itself', 'a bounce: the reason goes', 'to var/log, the next view'])
  arrow(o, '200,135 236,135'); label(o, 205, 127, 'want')
  arrow(o, '760,135 792,135'); label(o, 762, 127, 'think')
  arrow(o, '830,200 830,240 780,240 780,350 764,350', true); label(o, 838, 232, 'reply: a term the kernel runs')
  arrow(o, '500,300 500,326'); arrow(o, '760,420 796,420')
  arrow(o, '330,326 330,300', true); label(o, 338, 318, 'lands')
})

// memory: trust gradient and computed links
fig('memory', 1000, 500, 'Memory: every unit is memory, on a gradient of trust, linked by the names it cites', 'A free-text unit is searchable like a markdown note; a proven one can be replayed without asking. Links are computed at read time, never stored.', o => {
  const g = [['true', 'a note', 'free text, searchable', ['(u notes/rosa true', ' "Sam takes lunch")'], C.world], ['a term', 'a claim', 'evaluated in the tree', ['(u op/among', " (= (among 2 '(1 2)) true) ...)"], C.body], ['(sh check task)', 'a method', 'replayable: run, then check', ['(u want/N5', ' (sh "check.py" task) impl)'], C.ok], ['(lean "prop")', 'a proof', 'checked by Lean', ['(u want/fibAt', ' (lean "fibAt 4 = 3") ...)'], C.kernel]]
  g.forEach(([c, k, d, ex, col], i) => { const x = 20 + i * 242; o.push(`<rect x="${x}" y="64" width="230" height="112" rx="8" fill="${col}" fill-opacity=".1" stroke="${col}"/><text class="m" x="${x + 10}" y="86">${esc(c)}</text><text class="b" x="${x + 10}" y="106">${esc(k)}</text><text class="s" x="${x + 10}" y="124">${esc(d)}</text><text class="ms" x="${x + 10}" y="150" font-size="10">${esc(ex[0])}</text><text class="ms" x="${x + 10}" y="164" font-size="10">${esc(ex[1])}</text>`) })
  arrow(o, '20,192 970,192'); label(o, 20, 210, 'less trust: shown, never replayed'); label(o, 970, 210, 'more trust: replayed as a reflex, refused if stale', 'end')
  const N = { 'want/N11': [700, 330], 'want/N10': [580, 260], 'want/N5': [560, 400], 'bind/again': [780, 440], 'proc/ledger': [920, 400], 'notes/rosa': [860, 260], 'find': [940, 320] }
  const E = [['want/N11', 'want/N10'], ['want/N10', 'want/N5'], ['bind/again', 'proc/ledger'], ['bind/again', 'want/N11'], ['notes/rosa', 'want/N11'], ['find', 'notes/rosa']]
  E.forEach(([a, b]) => { const [x1, y1] = N[a], [x2, y2] = N[b]; o.push(`<line class="ax" x1="${x1}" y1="${y1}" x2="${x2}" y2="${y2}" stroke-opacity=".6"/>`) })
  Object.entries(N).forEach(([n, [x, y]]) => o.push(`<rect class="pn" x="${x - 52}" y="${y - 13}" width="104" height="26" rx="13"/><text class="m" x="${x}" y="${y + 4}" text-anchor="middle">${esc(n)}</text>`))
  o.push(`<text class="b" x="20" y="250">read at query time</text>`); label(o, 20, 274, '(links "want/N11") → (mentions want/N10)'); label(o, 20, 292, '   (mentioned-by bind/again notes/rosa)')
  label(o, 20, 314, '(find "lunch break") → units with both words, a snippet')
  label(o, 20, 340, 'contracts compose from op/ units with contracts'); label(o, 20, 358, 'of their own: op/all, op/any, op/not, op/among,'); label(o, 20, 376, 'op/holds (lifts a proof into a claim) ...'); label(o, 20, 412, 'Edges: a unit names another as a whole word.'); label(o, 20, 430, 'Nothing stores them, so they cannot go stale.')
})

// pulse: race, par, hedge; schematic lanes plus measured totals
{
  const t = a => readFileSync(root + `lab/pulse/results/${a}.tsv`, 'utf8').trim().split('\n').slice(1).map(l => l.split('\t'))
  const arms = [['again', 'serial (one after another)', '#8a8f98'], ['par', 'par (all at once, wait for all)', '#7fb2ec'], ['race', 'race (first to land wins, rest cut)', '#257de0'], ['hedge', 'hedge (race the reflex against a thought)', '#2da44e']]
  const tot = arms.map(([a]) => t(a).reduce((s, r) => s + +r[4], 0)), d4 = arms.map(([a]) => +t(a).find(r => r[1] === 'd4')[4])
  fig('pulse', 1000, 400, 'Parallelism: several things fly, one lands, the rest are cut', 'Left, schematic: day 4 of the pulse world, three proven methods to try. Right, measured: wall time for the five days (lab/pulse/results).', o => {
    const x0 = 30, sc = 52
    const lane = (y, segs, name, total) => { o.push(`<text class="b" x="${x0}" y="${y - 6}">${esc(name)}</text>`); segs.forEach(([s, w, c, txt, cut]) => o.push(`<rect x="${x0 + s * sc}" y="${y}" width="${w * sc}" height="18" rx="3" fill="${c}" fill-opacity="${cut ? .25 : .85}" ${cut ? `stroke="${c}" stroke-dasharray="3 3"` : ''}/><text class="s" x="${x0 + s * sc + 4}" y="${y + 13}" ${cut ? '' : 'fill="#fff" style="fill:#fff"'}>${esc(txt)}</text>`)); o.push(`<text class="s" x="${x0 + 6.6 * sc}" y="${y + 13}">${total}</text>`) }
    lane(90, [[0, 2.1, '#8a8f98', 'N3 fails'], [2.1, 2.1, '#8a8f98', 'N2 fails'], [4.2, 2.1, '#2da44e', 'N1 passes']], 'serial', `${d4[0]} s`)
    lane(150, [[0, 2.3, '#2da44e', 'N1 passes'], [0, 0, '#000', ''], [2.3, 3.1, '#8a8f98', 'waits for slowest', true]], 'par', `${d4[1]} s`)
    lane(210, [[0, 2.3, '#2da44e', 'N1 passes, lands'], [2.3, 1.2, '#e5484d', 'N2, N3 cut', true]], 'race', `${d4[2]} s`)
    lane(270, [[0, 2.5, '#2da44e', 'reflex lands'], [2.5, 1.5, '#e76624', 'thought cut', true]], 'hedge', `${d4[3]} s`)
    label(o, x0, 340, 'A cut kills the shell process group; nothing it did is kept, because a flight only looks and never writes.')
    label(o, x0, 358, 'Trials are shared: two requests for one script on one commit are one run. Landing stays one at a time.')
    label(o, x0, 376, 'Binders fly from launch beside thought; a landing re-checks the trace, so a stale flight flies again.')
    const bx = 520, bw = 300, max = Math.max(...tot) * 1.1
    o.push(`<text class="b" x="${bx}" y="84">five days, total wall time</text>`)
    arms.forEach(([a, n, c], i) => { const y = 100 + i * 52, w = bw * tot[i] / max; o.push(`<text class="l" x="${bx}" y="${y + 12}">${esc(n)}</text><rect x="${bx}" y="${y + 18}" width="${w}" height="18" rx="3" fill="${c}"/><text class="s" x="${bx + w + 8}" y="${y + 31}">${tot[i].toFixed(1)} s · day 4: ${d4[i]} s</text>`) })
    label(o, bx, 316, 'Days 1-3 think in every arm; the gain is on reflex days.')
  })
}
