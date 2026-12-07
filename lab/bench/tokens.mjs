// tokens.mjs <run dir>...: tokens per run, in, out and total, counted the same way for every arm. Writes nothing; prints a TSV.
// in is input-token equivalents, one formula for every arm, the one lab/neural-api.mjs uses for amorph: uncached input + 1.25 x cache writes
// + 0.1 x cache reads (whatever the cache entry's lifetime; Claude Code writes 1-hour entries, priced differently, so its $ is its own figure). amorph (A S H R): the arrivals rows of each task, real thoughts only (a replay from the body's own cache spends nothing);
// lab/neural-api.mjs already reports in this unit. Claude Code (V W): the usage of the result event of each task's stream-json.
// loop (L): the turns' in and out. Output tokens are output tokens everywhere.
import { readFileSync, existsSync, readdirSync } from 'node:fs'
import { join, basename } from 'node:path'
export function count(dir) {
  const arm = basename(dir).split('-')[0], res = readFileSync(join(dir, 'results.tsv'), 'utf8').trim().split('\n').slice(1).map(l => l.split('\t'))
  let tin = 0, tout = 0, n = 0
  for (const r of res) {
    const id = r[2]; let i = 0, o = 0
    if ('ASHR'.includes(arm)) {
      const f = join(dir, id + '.arrivals.tsv')
      if (existsSync(f)) for (const l of readFileSync(f, 'utf8').trim().split('\n').filter(Boolean)) { const c = l.split('\t'); if (c[6] === 'real') { i += +c[3]; o += +c[4] } }
    } else if ('VW'.includes(arm)) {
      const f = join(dir, id + '.jsonl')
      if (existsSync(f)) {
        const j = readFileSync(f, 'utf8').split('\n').filter(Boolean).map(l => { try { return JSON.parse(l) } catch { return {} } }).filter(e => e.type === 'result').pop()
        const u = j?.usage
        if (u) { i += u.input_tokens + 1.25 * (u.cache_creation_input_tokens || 0) + 0.1 * (u.cache_read_input_tokens || 0); o += u.output_tokens }
      }
    } else if (arm === 'L') {
      const f = join(dir, id + '.turns.json')
      if (existsSync(f)) for (const t of JSON.parse(readFileSync(f, 'utf8'))) { i += t.in || 0; o += t.out || 0 }
    }
    tin += i; tout += o; n++
  }
  return { dir, arm, n, in: Math.round(tin), out: Math.round(tout), total: Math.round(tin + tout) }
}
if (import.meta.url === 'file://' + process.argv[1]) {
  console.log('run\tarm\ttasks\tin\tout\ttotal')
  for (const d of process.argv.slice(2)) { const r = count(d); console.log([r.dir, r.arm, r.n, r.in, r.out, r.total].join('\t')) }
}
