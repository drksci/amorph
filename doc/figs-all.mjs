// doc/figs-all: redraws the README figures (figs-bench, figs-arch), then splits each themed SVG into a light file (X.svg) and a dark
// file (X.dark.svg) for GitHub's <picture> switch. `node doc/figs-all.mjs`. Reads committed results, writes doc/fig/, calls nothing.
import { readFileSync, writeFileSync, readdirSync } from 'node:fs'
await import('./figs-bench.mjs')
await import('./figs-arch.mjs')
await import('./figs-morph.mjs')
const dir = new URL('fig/', import.meta.url).pathname, mq = /@media \(prefers-color-scheme:dark\)\{((?:[^{}]*\{[^}]*\})*)\}/
for (const f of readdirSync(dir).filter(f => f.endsWith('.svg') && !f.endsWith('.dark.svg'))) {
  const s = readFileSync(dir + f, 'utf8'), m = s.match(mq)
  if (!m) continue
  writeFileSync(dir + f, s.replace(mq, ''))
  writeFileSync(dir + f.replace(/\.svg$/, '.dark.svg'), s.replace(mq, m[1]))
}
