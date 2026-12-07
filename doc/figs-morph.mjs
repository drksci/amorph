// doc/figs-morph: the hero. The body of the Rosa's Flowers run (lab/bench/runs/rosa/R-1) grown as one creature, a cell per node of
// code, mirror-symmetric, by the growth rule of organism/codec/body.ts: units in layers by what they cite, each seeded by its name so it
// keeps its place as the body grows. Innate units first; then one want a morning, sprouting from the organ that paid it (the reflex, or
// the model), in the colour of the method that solved it. Writes doc/fig/morph.svg (the animation, split into light and dark by
// figs-all) and doc/fig/morph/day-NN.svg (one still a morning). Reads the run, writes, calls nothing.
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs'
const root = new URL('..', import.meta.url).pathname, run = 'lab/bench/runs/rosa/R-1/'
const read = p => readFileSync(root + p, 'utf8')
const tsv = p => { const [h, ...r] = read(p).trim().split('\n').map(l => l.split('\t')); return r.map(x => Object.fromEntries(h.map((k, i) => [k, x[i]]))) }
const R = tsv(run + 'results.tsv'), V = tsv('lab/bench/runs/rosa/V-1/results.tsv'), N = R.length

// ---- genes: name, hue, nodes (kind per token), deps (names cited) ----
const tokens = s => s.match(/"(?:\\.|[^"\\])*"|[()]|[^\s()]+/g) ?? []
const KW = new Set('def for while if elif else return import from in and or not lambda try except with yield break continue True False None fn let'.split(' '))
const kindOf = t => t === 'self' ? 'eye' : t === '(' || t === ')' ? null : /^"/.test(t) ? 'p' : /^-?\d/.test(t) ? 'k' : KW.has(t) ? (t === 'fn' || t === 'def' || t === 'lambda' ? 'fn' : 'if') : /^[a-z/_.]+$/i.test(t) && t.includes('/') ? '@' : 'v'
const script = s => s.replace(/\\n/g, '\n').match(/[A-Za-z_][\w./]*|\d+(?:\.\d+)?|"[^"\n]*"|'[^'\n]*'|[^\s\w]/g) ?? []
const unitSrc = p => read(p).replace(/^;.*\n/gm, '')
const lastSwap = d => { const L = read(run + `N${d}.io.jsonl`).trim().split('\n').map(l => JSON.parse(l)); const s = L.filter(x => (x.reply || '').includes(`(swap "want/N${d}"`)).at(-1); return s ? s.reply : '' }
const methodDays = R.map((r, i) => +r.thoughts > 0 ? i + 1 : 0).filter(Boolean)
const methods = methodDays.map(d => { const m = lastSwap(d).match(/\(swap "want\/N\d+" #[0-9a-f]+ "([\s\S]*)"\)\s*$/); return m ? m[1] : lastSwap(d) })
const methodOf = d => methodDays.filter(x => x <= d).length - 1

const innate = [
  ['kernel', 'body/kernel.ts', 245, 'ts'], ['tick', 'lab/bench/arm-r/tick.am', 215], ['view', 'body/view.am', 205], ['dev/think', 'body/dev/think.am', 20],
  ['proc/ledger', 'body/proc/ledger.am', 230], ['etc/law/view', 'body/etc/law/view.am', 250], ['find', 'lab/bench/arm-r/find.am', 200],
  ['links', 'lab/bench/arm-r/links.am', 195], ['sense/memory', 'lab/bench/arm-r/sense/memory.am', 210], ['bind/again', 'lab/bench/arm-r/bind/again.am', 150],
]
const genes = []
for (const [name, p, hue, ts] of innate) {
  const toks = ts ? script(read(p)).slice(0, 260) : tokens(unitSrc(p))
  const nodes = toks.map(kindOf).filter(Boolean).map((k, i) => ({ kind: k, arg: k === '@' ? toks.filter(t => kindOf(t))[i] : '' }))
  genes.push({ name, hue, sat: name === 'bind/again' ? 62 : name === 'dev/think' ? 70 : name === 'kernel' ? 34 : 16, nodes, deps: name === 'kernel' ? [] : ['kernel'], day: 0 })
}
const MH = [188, 292, 38] // method hues: first planner, the faster one, the one with the lunch break
for (let d = 1; d <= N; d++) {
  const thought = +R[d - 1].thoughts > 0, m = methodOf(d), toks = script(methods[m] || '')
  const keep = thought ? toks : toks.filter((_, i) => i % 3 === 0) // a replayed method grows a smaller bud than the one thought wrote
  genes.push({ name: `want/N${String(d).padStart(2, '0')}`, hue: MH[m % 3], sat: thought ? 78 : 62, light: thought ? 6 : 0, nodes: keep.map(kindOf).filter(Boolean).map(k => ({ kind: k, arg: '' })), deps: [thought ? 'dev/think' : 'bind/again'], day: d, thought })
}

// ---- growth (organism/codec/body.ts, ported; wants placed by day so each morning only adds cells) ----
const fnv = s => { let a = 2166136261; for (let i = 0; i < s.length; i++) a = Math.imul(a ^ s.charCodeAt(i), 16777619) >>> 0; return a }
const prng = name => { let a = fnv(name); return () => { a = (a + 0x6d2b79f5) >>> 0; let t = a; t = Math.imul(t ^ (t >>> 15), t | 1); t ^= t + Math.imul(t ^ (t >>> 7), t | 61); return ((t ^ (t >>> 14)) >>> 0) / 4294967296 } }
const Wc = 112, Hc = 96, hw = Wc / 2, top = 2
const layer = g => g.name === 'kernel' ? 0 : g.day === 0 ? 1 : 2
const order = [...genes].sort((a, b) => layer(a) - layer(b) || a.day - b.day || (a.name < b.name ? -1 : 1))
const total = order.reduce((s, g) => s + g.nodes.length, 0), k = Math.max(1, Math.ceil(total / (0.40 * hw * (Hc - top))))
const kept = order.map(g => g.nodes.filter((_, i) => i % k === 0))
const grid = new Int16Array(hw * Hc).fill(-1), cells = order.map(() => [])
const inb = (x, y) => x >= 0 && x < hw && y >= top && y < Hc, free = (x, y) => inb(x, y) && grid[y * hw + x] < 0
const adj = (x, y) => [[x - 1, y], [x + 1, y], [x, y - 1], [x, y + 1]].filter(([a, b]) => inb(a, b))
const claim = (i, x, y) => { grid[y * hw + x] = i; cells[i].push([x, y]) }
const near = list => { const m = new Map(); for (const [x, y] of list) for (const [a, b] of adj(x, y)) if (free(a, b)) m.set(b * hw + a, [a, b]); return [...m.values()] }
const idx = new Map(order.map((g, i) => [g.name, i]))
order.forEach((g, i) => {
  let start
  if (!g.deps.length) start = [hw - 1, Math.round(Hc * .5)]
  else { let c = near(cells[idx.get(g.deps[0])]); if (!c.length) c = near(cells.flat()); const up = g.day ? (g.thought ? -1 : 1) : -1; start = c.sort((p, q) => up * (p[1] - q[1]) || q[0] - p[0])[0] }
  if (!start) return
  claim(i, ...start)
  const rnd = prng(g.name)
  while (cells[i].length < kept[i].length) {
    const fr = near(cells[i]); if (!fr.length) break
    const my = cells[i].reduce((s, c) => s + c[1], 0) / cells[i].length, mx = cells[i].reduce((s, c) => s + c[0], 0) / cells[i].length
    const w = fr.map(([x, y]) => Math.min(2.5, Math.max(0.3, 1 + 0.35 * (my - y) * (g.thought ? 1 : -.4) + 0.25 * (mx - x) * .3)))
    let r = rnd() * w.reduce((s, v) => s + v, 0), q = 0
    while (q < w.length - 1 && r >= w[q]) r -= w[q++]
    claim(i, ...fr[q])
  }
})

// ---- paint ----
const S = 8, PAD = 24, W = 1000
const colour = (g, nd) => {
  const L = { fn: 72, if: 66, '@': 60, v: 54, p: 46, k: 38, eye: 14 }[nd.kind] ?? 50
  return nd.kind === 'eye' ? 'hsl(230 30% 12%)' : `hsl(${g.hue + (nd.kind === 'p' ? 18 : nd.kind === 'k' ? -14 : 0)} ${g.sat}% ${L + (g.light || 0)}%)`
}
const px = [] // [x, y, fill, day, eye]
order.forEach((g, i) => cells[i].forEach(([x, y], j) => { const nd = kept[i][j], f = colour(g, nd); px.push([x, y, f, g.day, nd.kind === 'eye']); px.push([Wc - 1 - x, y, f, g.day, nd.kind === 'eye']) }))
const occ = new Map(px.map(([x, y, , d]) => [y * Wc + x, d]))
const skin = new Map()
for (const [x, y, , d] of px) for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) { const key = (y + dy) * Wc + x + dx; if (!occ.has(key)) skin.set(key, Math.min(skin.get(key) ?? 99, d)) }
const yMin = Math.min(...px.map(p => p[1])) - 1, xMin = Math.min(...px.map(p => p[0])), xMax = Math.max(...px.map(p => p[0]))
const X0 = Math.round(640 - (xMin + xMax + 1) * S / 2), yMax = Math.max(...px.map(p => p[1])) + 1, H = Math.max(560, (yMax - yMin + 1) * S + 2 * PAD)
const cx = x => X0 + x * S, cy = y => PAD + (y - yMin) * S
const rect = (x, y, f, cls, extra = '') => `<rect class="${cls}" x="${cx(x) + .5}" y="${cy(y) + .5}" width="${S - 1}" height="${S - 1}" rx="2" fill="${f}"${extra}/>`

const cum = (rows, d) => rows.slice(0, d).reduce((s, r) => s + +r.cost / 1e6, 0)
const ev = d => { const r = R[d - 1], t = +r.thoughts; return !t ? ['the reflex replays its method', 'no model call &#183; $0'] : d === methodDays[0] ? ['learns the route', `${t} thoughts &#183; $${(r.cost / 1e6).toFixed(3)}`] : d === methodDays[1] ? ['outgrows its planner, relearns', `${t} thoughts &#183; $${(r.cost / 1e6).toFixed(3)}`] : ['a new rule: a lunch break. Adapts', `${t} thoughts &#183; $${(r.cost / 1e6).toFixed(3)}`] }
const css = `<style>.t{font:600 26px system-ui,-apple-system,"Segoe UI",Helvetica,Arial,sans-serif;fill:#1f2328}.e{font:15px system-ui,-apple-system,"Segoe UI",Helvetica,Arial,sans-serif;fill:#1f2328}.s{font:12.5px system-ui,-apple-system,"Segoe UI",Helvetica,Arial,sans-serif;fill:#59636e}.n{font:600 15px ui-monospace,SFMono-Regular,Menlo,Consolas,monospace;fill:#1f2328}
.sk{fill:#8a8f98;fill-opacity:.16}.c{}.ey{fill:#1f2328}
@media (prefers-color-scheme:dark){.t,.e,.n{fill:#e6edf3}.s{fill:#9198a1}.sk{fill:#c9d1d9;fill-opacity:.10}.ey{fill:#0d1117}}</style>`
const defs = `<defs><filter id="glow" x="-10%" y="-10%" width="120%" height="120%"><feGaussianBlur stdDeviation="4" result="b"/><feComponentTransfer in="b" result="g"><feFuncA type="linear" slope=".55"/></feComponentTransfer><feMerge><feMergeNode in="g"/><feMergeNode in="SourceGraphic"/></feMerge></filter></defs>`
const legend = `<g transform="translate(24 ${H - 290})"><text class="s" y="0">each cell is a node of the body's code</text>${[[188, 'method 1 (day 1)'], [292, 'method 2 (day 5)'], [38, 'method 3 (day 11)'], [150, 'the reflex, bind/again'], [215, 'innate body (kernel, tick, view, ...)']].map(([h, l], i) => `<rect x="0" y="${12 + i * 18}" width="11" height="11" rx="2" fill="hsl(${h} ${h === 215 ? 18 : 70}% 56%)"/><text class="s" x="18" y="${21 + i * 18}">${l}</text>`).join('')}<text class="s" y="114">bright: written by thought</text><text class="s" y="132">soft: replayed by the reflex</text></g>`
const panel = d => { const [e, s] = d ? ev(d) : ['innate body', 'kernel, tick, view, ledger, memory, the reflex']; const a = cum(R, d), v = cum(V, d); return `<text class="t" x="24" y="52">${d ? `Day ${d}` : 'Day 0'}</text><text class="e" x="24" y="80">${e}</text><text class="s" x="24" y="100">${s}</text>${d ? `<text class="s" x="24" y="${H - 96}">Rosa's Flowers &#183; ${d} of 20 mornings</text><text class="s" x="24" y="${H - 72}">amorph + reflex</text><text class="n" x="150" y="${H - 72}">$${a.toFixed(3)}</text><text class="s" x="24" y="${H - 50}">Claude Code</text><text class="n" x="150" y="${H - 50}">$${v.toFixed(3)}</text>` : ''}` }
const body = (upto, cls = () => '') => {
  const o = []
  for (const [key, d] of skin) if (d <= upto) o.push(`<rect class="sk${cls(d)}" x="${cx(key % Wc) + .5}" y="${cy(Math.floor(key / Wc)) + .5}" width="${S - 1}" height="${S - 1}" rx="2"/>`)
  o.push(`<g filter="url(#glow)">`)
  for (const [x, y, f, d, eye] of px) if (d <= upto) o.push(rect(x, y, f, (eye ? 'ey' : 'c') + cls(d), ''))
  o.push(`</g>`)
  return o.join('')
}
const svg = inner => `<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}" viewBox="0 0 ${W} ${H}">${css}${defs}${inner}</svg>\n`

mkdirSync(root + 'doc/fig/morph', { recursive: true })
for (let d = 0; d <= N; d++) writeFileSync(root + `doc/fig/morph/day-${String(d).padStart(2, '0')}.svg`, svg(body(d) + panel(d) + legend))

// ---- the animation: cells of morning d bloom in at its time; captions switch; the grown body holds, then it begins again ----
const step = 0.95, t0 = 1.2, hold = 4.5, T = t0 + step * N + hold, pc = s => (100 * s / T).toFixed(2) + '%'
let kf = ''
for (let d = 0; d <= N; d++) {
  const a = d ? t0 + (d - 1) * step : 0, out = T - 0.6
  kf += `@keyframes b${d}{0%{opacity:${d ? 0 : 1};transform:scale(${d ? .2 : 1})}${d ? `${pc(a)}{opacity:0;transform:scale(.2)}${pc(a + .45)}{opacity:1;transform:scale(1)}` : ''}${pc(out)}{opacity:1;transform:scale(1)}100%{opacity:${d ? 0 : 1};transform:scale(${d ? .2 : 1})}}.d${d}{animation:b${d} ${T}s ease-out infinite;transform-box:fill-box;transform-origin:center}`
  const ca = d ? t0 + (d - 1) * step : 0, cb = d === N ? T - .6 : t0 + d * step, f = .12
  kf += d ? `@keyframes p${d}{0%{opacity:0}${pc(ca)}{opacity:0}${pc(ca + f)}{opacity:1}${pc(cb)}{opacity:1}${pc(Math.min(cb + f, T))}{opacity:0}100%{opacity:0}}.q${d}{opacity:0;animation:p${d} ${T}s linear infinite}`
          : `@keyframes p0{0%{opacity:1}${pc(cb)}{opacity:1}${pc(cb + f)}{opacity:0}${pc(T - .3)}{opacity:0}100%{opacity:1}}.q0{animation:p0 ${T}s linear infinite}`
}
kf += `@media (prefers-reduced-motion:reduce){[class*=" d"],.q0,[class^=q]{animation:none!important}.q${N}{opacity:1!important}}`
const captions = Array.from({ length: N + 1 }, (_, d) => `<g class="q${d}">${panel(d)}</g>`).join('')
writeFileSync(root + 'doc/fig/morph.svg', svg(`<style>${kf}</style>` + body(N, d => ` d${d}`) + captions + legend))
console.log(`morph: ${genes.length} units, ${total} nodes, 1 cell = ${k} node${k > 1 ? 's' : ''}, ${px.length} cells, ${skin.size} skin`)
