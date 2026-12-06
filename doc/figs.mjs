// doc/figs: draws the figures of the README, doc/fig/*.svg, from the committed results. Run `node doc/figs.mjs` (it finds the results from its own location, so any directory will do). It reads, writes the figures, and calls nothing.
// Sources: lab/session/runs/2/session.tsv and lab/session/runs/2/<arm>/vectors.tsv (the hidden columns per message), lab/study/runs/1/study.tsv and lab/study/runs/2/study.tsv,
// and, for the library ablation, whose runs kept no table, the numbers of the README table (commit 76c5764 kept its replies). The words a study reply called
// were read from the replies (organism/.amorph/neural) and are listed below as they are in the README.
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs'

const root = new URL('..', import.meta.url).pathname
const read = p => readFileSync(root + p, 'utf8')
const tsv = p => { const [h, ...rows] = read(p).trim().split('\n').map(l => l.split('\t')); return rows.map(r => Object.fromEntries(h.map((k, i) => [k, r[i]]))) }
const esc = s => String(s).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;')
mkdirSync(root + 'doc/fig', { recursive: true })

// One style for every figure. Transparent background; the inks swap with the viewer's colour scheme, the series hues are mid-tone and read on both.
const style = `<style>
.t{font:600 15px system-ui,-apple-system,"Segoe UI",Helvetica,Arial,sans-serif;fill:#1f2328}
.s{font:12px system-ui,-apple-system,"Segoe UI",Helvetica,Arial,sans-serif;fill:#59636e}
.l{font:12px system-ui,-apple-system,"Segoe UI",Helvetica,Arial,sans-serif;fill:#1f2328}
.b{font:600 12px system-ui,-apple-system,"Segoe UI",Helvetica,Arial,sans-serif;fill:#1f2328}
.n{font:11px system-ui,-apple-system,"Segoe UI",Helvetica,Arial,sans-serif;fill:#59636e}
.m{font:11px ui-monospace,SFMono-Regular,Menlo,Consolas,monospace;fill:#59636e}
.ax{stroke:#59636e;stroke-width:1;fill:none}
.gr{stroke:#59636e;stroke-opacity:.18;stroke-width:1}
.bx{fill:#59636e;fill-opacity:.07;stroke:#59636e;stroke-opacity:.55;stroke-width:1.2}
.ln{stroke:#59636e;stroke-width:1.5;fill:none}
.ink{fill:#1f2328}
.c1{fill:#257de0}.c2{fill:#e76624}.c3{fill:#00a888}.c4{fill:#d28e05}
.k1{stroke:#257de0}.k2{stroke:#e76624}.k3{stroke:#00a888}.k4{stroke:#d28e05}
.fail{fill:none;stroke:#e5484d;stroke-width:1.5}
.failt{fill:#e5484d}
.lawg{stroke:#00a888;stroke-width:1.5;fill:none}
.bad{stroke:#e5484d;stroke-width:1.5;fill:none}
@media (prefers-color-scheme:dark){
.t,.l,.b{fill:#e6edf3}.s,.m,.n{fill:#9198a1}.ink{fill:#e6edf3}
.ax,.ln{stroke:#9198a1}.gr{stroke:#9198a1}.bx{fill:#9198a1;stroke:#9198a1}
.c1{fill:#338ced}.k1{stroke:#338ced}
}
</style>`
const svg = (w, h, title, body) => `<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}" role="img" font-family="system-ui,sans-serif">
${style}
<title>${esc(title)}</title>
<defs><marker id="ar" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse"><path d="M0 0L10 5L0 10z" class="ink"/></marker></defs>
${body}
</svg>
`
const text = (x, y, s, cls = 'l', anchor = 'start') => `<text x="${x}" y="${y}" class="${cls}" text-anchor="${anchor}">${esc(s)}</text>`
const put = (name, s) => { writeFileSync(root + 'doc/fig/' + name, s); console.log('doc/fig/' + name) }

// 1. The loop
{
  const W = 960, H = 316
  const box = (x, y, w, h, lines, cls = 'bx') => `<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="8" class="${cls}"/>` +
    lines.map((l, i) => text(x + w / 2, y + h / 2 - (lines.length - 1) * 8 + i * 16 + 4, l, i ? 's' : 'b', 'middle')).join('')
  const arrow = (d) => `<path d="${d}" class="ln" marker-end="url(#ar)"/>`
  let b = text(24, 30, 'One step: nothing lands unless it compiles and every law still holds', 't')
  const y = 110, h = 74
  b += box(24, y, 150, h, ['task', 'a message, or a', 'typed hole + claim'])
  b += box(204, y, 170, h, ['prompt', 'drawn by the tree from', 'its own source and laws'])
  b += box(404, y, 120, h, ['model', 'replies with code', 'and maybe a law'])
  b += box(554, y, 170, h, ['Lean check', 'types, totality, the new', 'claim on generated data'])
  b += box(754, y, 182, h, ['law gate', 'every earlier law, run', 'over the new code'])
  b += arrow(`M174 ${y + h / 2}H202`) + arrow(`M374 ${y + h / 2}H402`) + arrow(`M524 ${y + h / 2}H552`) + arrow(`M724 ${y + h / 2}H752`)
  // land
  b += `<rect x="704" y="244" width="232" height="58" rx="8" class="bx" style="stroke:#00a888;stroke-opacity:1"/>`
  b += text(820, 268, 'lands, in one step', 'b', 'middle') + text(820, 286, 'code saved; its claim becomes a law', 's', 'middle')
  b += arrow(`M845 ${y + h}V242`) + text(853, 220, 'all true', 's')
  b += `<path d="M704 273H289V186" class="ln" marker-end="url(#ar)"/>` + text(470, 266, 'the next prompt shows the tree as it now is', 's', 'middle')
  // bounce
  b += `<rect x="470" y="44" width="260" height="40" rx="8" class="bx" style="stroke:#e5484d;stroke-opacity:1"/>`
  b += text(600, 62, 'bounce: nothing changes', 'b', 'middle') + text(600, 77, 'dev/stderr names why, or which law', 's', 'middle')
  b += `<path d="M754 ${y + 20}H742V64H732" class="ln" marker-end="url(#ar)"/>` + `<path d="M639 ${y}V86" class="ln"/>`
  b += text(736, 100, 'any false', 's', 'end')
  b += `<path d="M470 64H289V108" class="ln" marker-end="url(#ar)"/>` + text(296, 58, 'one retry, carrying the reason', 's')
  b += text(24, 226, 'A law can be added, and', 's') + text(24, 242, 'never weakened or removed', 's') + text(24, 258, 'by a step (the session arm may', 's') + text(24, 274, 'amend one, logged and scored).', 's')
  put('loop.svg', svg(W, H, 'The amorph loop: task, prompt from the tree, model, Lean check, law gate, then the change lands or bounces', b))
}

// 2. Session run 2: which hidden columns pass after each message, per arm
{
  const rows = tsv('lab/session/runs/2/session.tsv')
  const span = [[1, 20], [2, 20], [3, 20], [4, 20], [5, 15], [16, 20], [6, 20], [7, 20], [9, 20], [10, 20], [11, 20], [14, 20], [18, 20], [20, 20]] // SessionRef.colSpan
  const names = ['1 name starts with prefix', '2 no deleted rows', '3 sorted by id', '4 no id twice', '5 minScore, unscored fails', '16 minScore, unscored = 0',
    '6 limit after sorting', '7 group filter', '9 skip before limit', '10 never group 0', '11 at most 5 rows', '14 no id above 9', '18 highest score per id', '20 all together']
  const arms = [['amorph', 'laws in Lean, no conversation', 1], ['plain', 'a conversation, compacted twice', 2],
    ['notes', 'plain + a notes file', 3], ['tests', 'plain + a test file it runs', 4]]
  const cw = 14, ch = 12, gx = 146, W = 960
  const pw = gx + 20 * cw + 10, ph = 54 + 14 * ch + 26
  let b = text(24, 30, 'Session run 2: twenty messages, two compactions, one arm per panel', 't')
  b += text(24, 50, 'Each square is a stated requirement checked in secret after a message. Filled: holds. Red outline: stated but not built. Blank: not stated yet, or retired.', 's')
  arms.forEach(([arm, desc, c], k) => {
    const ox = 24 + (k % 2) * (pw + 32), oy = 78 + Math.floor(k / 2) * (ph + 18)
    const vec = read(`lab/session/runs/2/${arm}/vectors.tsv`).trim().split('\n').map(l => l.split('\t')[1])
    const mine = rows.filter(r => r.arm === arm)
    const last = mine[mine.length - 1], calls = mine.reduce((a, r) => a + +r.calls, 0)
    const [n] = last.reqs_passing.split('/')
    b += text(ox, oy, arm, 'b') + text(ox + 56, oy, desc, 's')
    b += text(ox + pw - 4, oy, `${n} of 13 at the end, ${calls} calls`, 'b', 'end')
    const gy = oy + 34
    // conflict row
    mine.forEach(r => {
      const x = ox + gx + (r.message - 1) * cw + cw / 2, y = gy - 10
      if (r.conflict_kind === 'true') b += `<path d="M${x - 5} ${y + 4}L${x} ${y - 5}L${x + 5} ${y + 4}z" class="ink"/>`
      else if (r.conflict_kind === 'false') b += `<path d="M${x - 5} ${y + 4}L${x} ${y - 5}L${x + 5} ${y + 4}z" class="bad"/>`
    })
    b += text(ox + gx - 8, gy - 6, 'CONFLICT reply', 'n', 'end')
    names.forEach((nm, j) => {
      const y = gy + j * ch
      b += text(ox + gx - 8, y + ch - 2, nm, 'n', 'end')
      for (let m = 1; m <= 20; m++) {
        const x = ox + gx + (m - 1) * cw
        if (m < span[j][0] || m > span[j][1]) continue
        b += vec[m - 1][j] === '1'
          ? `<rect x="${x + 1.5}" y="${y + 1.5}" width="${cw - 3}" height="${ch - 3}" rx="2" class="c${c}"/>`
          : `<rect x="${x + 2.5}" y="${y + 2.5}" width="${cw - 5}" height="${ch - 5}" rx="1.5" class="fail"/>`
      }
    })
    const by = gy + 14 * ch
    for (let m = 1; m <= 20; m++) if ([1, 5, 7, 10, 12, 14, 16, 19].includes(m)) b += text(ox + gx + (m - 1) * cw + cw / 2, by + 14, m, 'm', 'middle')
    b += text(ox + gx - 8, by + 14, 'message', 'n', 'end')
    if (arm === 'amorph') b += text(ox + gx + 10 * cw, by + 28, 'nothing to compact: the laws are not in a context', 'n', 'middle')
    else for (const m of [7, 14]) {
      const x = ox + gx + m * cw
      b += `<path d="M${x} ${gy - 16}V${by + 2}" class="ln" stroke-dasharray="3 3"/>` + text(x, by + 28, 'compacted', 'n', 'middle')
    }
  })
  const ly = 78 + 2 * (ph + 18) + 6
  b += `<rect x="24" y="${ly - 10}" width="13" height="10" rx="2" class="c1"/>` + text(42, ly, 'holds', 's')
  b += `<rect x="96" y="${ly - 9}" width="11" height="8" rx="1.5" class="fail"/>` + text(112, ly, 'stated, not built', 's')
  b += `<path d="M228 ${ly}L233 ${ly - 9}L238 ${ly}z" class="ink"/>` + text(244, ly, 'CONFLICT at a planted contradiction (12, 19)', 's')
  b += `<path d="M520 ${ly}L525 ${ly - 9}L530 ${ly}z" class="bad"/>` + text(536, ly, 'CONFLICT where none was planted: the change was refused', 's')
  b += text(24, ly + 22, 'No arm lost a requirement it had built (0 regressions everywhere). The gap is changes the conversation arms refused. n = 1. Source: session/run2.', 's')
  put('session.svg', svg(W, ly + 34, 'Session run 2: requirements holding after each of twenty messages, for amorph, plain, notes and tests', b))
}

// 3. Study: the evolved arm on the six held-out tasks, run 1 (signatures) and run 2 (signatures and descriptions)
{
  const r1 = tsv('lab/study/runs/1/study.tsv').filter(r => r.arm === 'evolved'), r2 = tsv('lab/study/runs/2/study.tsv')
  const words = { // grown words each reply called, read from the replies (README, study section)
    errand: ['pathBetween', ''], avoidSet: ['', ''], farthestCell: ['', 'distMap'], withinSteps: ['', 'spread'],
    checkpoint: ['pathBetween', 'joinPaths, pathBetween'], sweep: ['', 'deadEndCells, joinPaths, pathToNearest, regionSize'] }
  const W = 960, gx = 130, max = 3000, bw = 470, bh = 14
  const sx = v => gx + v / max * bw
  let b = text(24, 30, 'Study: a frozen library of 20 grown words, on 6 held-out tasks', 't')
  b += text(24, 50, 'Characters each reply wrote. Filled: the reply called a grown word. Outlined: it wrote its own search. Every task was solved in both runs.', 's')
  const top = 82
  for (const v of [0, 1000, 2000, 3000]) b += `<path d="M${sx(v)} ${top - 8}V${top + 6 * 46 - 6}" class="gr"/>` + text(sx(v), top + 6 * 46 + 8, v.toLocaleString('en'), 'm', 'middle')
  r1.forEach((a, i) => {
    const c = r2.find(r => r.task === a.task), y = top + i * 46
    b += text(gx - 10, y + 18, a.task, 'b', 'end')
    ;[[a, 0, 1, 'run 1, signatures'], [c, 1, 2, 'run 2, + descriptions']].forEach(([r, k, col, lab]) => {
      const yy = y + k * (bh + 4), w = sx(+r.reply_chars) - gx, used = words[a.task][k]
      b += used ? `<rect x="${gx}" y="${yy}" width="${w}" height="${bh}" rx="3" class="c${col}"/>`
        : `<rect x="${gx + .75}" y="${yy + .75}" width="${w - 1.5}" height="${bh - 1.5}" rx="3" class="k${col}" fill="none" stroke-width="1.5"/>`
      b += text(gx + w + 8, yy + 11, `${(+r.reply_chars).toLocaleString('en')}${r.calls > 1 ? ' in 2 calls' : ''}${used ? ' · ' + used : ''}`, 'm')
    })
  })
  const ly = top + 6 * 46 + 34
  b += `<rect x="${gx}" y="${ly - 10}" width="13" height="10" rx="2" class="c1"/>` + text(gx + 18, ly, 'run 1: signatures only, reuse in 2 of 6', 's')
  b += `<rect x="${gx + 290}" y="${ly - 10}" width="13" height="10" rx="2" class="c2"/>` + text(gx + 308, ly, 'run 2: each signature with its task description, reuse in 4 of 6', 's')
  b += text(24, ly + 22, 'Reuse rose; outcomes did not: 6 of 6 solved and 7 calls in both runs, and every arm, the plain retry loop included, solved 6 of 6. Source: study/run1, study/run2.', 's')
  put('study.svg', svg(W, ly + 34, 'Study: characters written per held-out task, evolved arm, run 1 against run 2, marking replies that called a grown word', b))
}

// 4. Library ablation: twelve related maze tasks, library on and off
{
  const d = { seconds: { first: [92, 86], last: [57, 176] }, characters: { first: [1811, 2695], last: [961, 3721] } } // README table: [library, no library]
  const W = 960, ph = 190
  let b = text(24, 30, 'Library ablation: twelve related maze tasks, every one solved in both arms', 't')
  b += text(24, 50, 'The prompts differ only in whether learned words are shown and carried. Cost, not reliability, changed.', 's')
  ;[['seconds', 'model seconds', 200], ['characters', 'characters of code written', 4000]].forEach(([k, lab, max], p) => {
    const ox = 24 + p * 470, oy = 80, base = oy + ph, sy = v => base - v / max * (ph - 30)
    b += text(ox, oy, lab, 'b')
    for (let v = 0; v <= max; v += max / 4) b += `<path d="M${ox + 40} ${sy(v)}H${ox + 430}" class="gr"/>` + text(ox + 34, sy(v) + 4, v.toLocaleString('en'), 'm', 'end')
    ;[['first', 'first 6 tasks'], ['last', 'last 6 tasks']].forEach(([g, gl], gi) => {
      const gx0 = ox + 70 + gi * 190
      d[k][g].forEach((v, ai) => {
        const x = gx0 + ai * 62, w = 54
        b += `<path d="M${x} ${base}V${sy(v) + 4}Q${x} ${sy(v)} ${x + 4} ${sy(v)}H${x + w - 4}Q${x + w} ${sy(v)} ${x + w} ${sy(v) + 4}V${base}z" class="c${ai ? 2 : 1}"/>`
        b += text(x + w / 2, sy(v) - 6, v.toLocaleString('en'), 'm', 'middle')
      })
      b += text(gx0 + 58, base + 18, gl, 's', 'middle')
    })
    b += `<path d="M${ox + 40} ${base}H${ox + 430}" class="ax"/>`
  })
  const ly = 80 + ph + 46
  b += `<rect x="24" y="${ly - 10}" width="13" height="10" rx="2" class="c1"/>` + text(42, ly, 'library: learned words shown and callable', 's')
  b += `<rect x="330" y="${ly - 10}" width="13" height="10" rx="2" class="c2"/>` + text(348, ly, 'no library: every task from scratch', 's')
  b += text(24, ly + 22, 'One run per arm. On the last six tasks, about 3x less model time and 4x less code with the library. Source: README table; replies kept in .amorph/neural.', 's')
  put('ablation.svg', svg(W, ly + 34, 'Library ablation: model seconds and characters of code, library against no library, first and last six tasks', b))
}
