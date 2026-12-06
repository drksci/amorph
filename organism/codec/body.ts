// codec/body: grows the tree as one organism (a biomorph): one cell per node of bytecode. Genes in, a drawing out. Pure: no files, no clock, no randomness beyond a seeded generator.
const sexps = (src: string): any[] => {
  const toks = src.match(/"(?:\\.|[^"\\])*"|[()]|[^\s()]+/g) ?? [];
  let i = 0;
  const one = (): any => {
    const t = toks[i++];
    if (t === '(') { const l: any[] = []; while (i < toks.length && toks[i] !== ')') l.push(one()); i++; return l; }
    if (t[0] === '"') return JSON.parse(t);
    if (t === 'true') return true;
    if (t === 'false') return false;
    return Number.isNaN(Number(t)) ? t : Number(t);
  };
  const out: any[] = [];
  while (i < toks.length) out.push(one());
  return out;
};

// Bytecode is a tree of arrays. Every array node is one node, visited depth-first in preorder.
const flatten = (n: any, out: any[]) => {
  if (!Array.isArray(n) || typeof n[0] !== 'string') return;
  const t = n[0];
  out.push({ kind: t, arg: t === '@' || t === 'p' ? String(n[1]) : '' });
  for (let i = t === 'fn' ? 2 : t === 'if' || t === 'ap' ? 1 : n.length; i < n.length; i++) flatten(n[i], out);
};
const toGenes = (l: any): any[] => (Array.isArray(l) ? l.filter((g: any) => Array.isArray(g) && typeof g[0] === 'string').map((g: any) => {
  const nodes: any[] = [];
  try { flatten(JSON.parse(String(g[3])), nodes); } catch { /* bad bytecode: one constant cell below */ }
  if (!nodes.length) nodes.push({ kind: 'k', arg: '' });
  const deps = [...new Set<string>(nodes.filter((x) => x.kind === '@' && x.arg !== g[0]).map((x) => x.arg))];
  return { name: g[0], hue: Number(g[1]) || 100, strength: Number(g[2]) || 0, nodes, deps };
}) : []);

// Layer = 0 with no deps, else 1 + max layer of deps. Self edges and cycle-closing edges are ignored.
const layers = (genes: any[]) => {
  const set = new Set(genes.map((g) => g.name)), memo = new Map<string, number>(), stack = new Set<string>();
  const deps = new Map<string, string[]>(genes.map((g) => [g.name, g.deps.filter((d: string) => set.has(d)).sort()]));
  const go = (w: string): number => {
    if (memo.has(w)) return memo.get(w)!;
    stack.add(w);
    let d = 0;
    for (const x of deps.get(w)!) if (!stack.has(x)) d = Math.max(d, 1 + go(x));
    stack.delete(w); memo.set(w, d);
    return d;
  };
  for (const w of [...set].sort()) go(w);
  return { layer: memo, deps };
};

// Seeded from a word's name (FNV-1a, then mulberry32), so a word keeps its place when its definition changes.
const hash = (s: string) => { let a = 2166136261; for (let i = 0; i < s.length; i++) a = Math.imul(a ^ s.charCodeAt(i), 16777619) >>> 0; return a; };
const prng = (name: string) => {
  let a = hash(name);
  return () => { a = (a + 0x6d2b79f5) >>> 0; let t = a; t = Math.imul(t ^ (t >>> 15), t | 1); t ^= t + Math.imul(t ^ (t >>> 7), t | 61); return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
};
const CH: any = { '@': '@', p: 'p', fn: 'f', if: '?', k: 'k', v: 'v', ap: 'a' };

// Grow the creature. Cells are claimed on the left half and mirrored to the right.
const grow = (genes: any[], o: any) => {
  const { W, H, top } = o, hw = W / 2, { layer, deps } = layers(genes);
  const order = [...genes].sort((a, b) => layer.get(a.name)! - layer.get(b.name)! || (a.name < b.name ? -1 : 1));
  const total = order.reduce((s, g) => s + g.nodes.length, 0);
  const k = Math.max(1, Math.ceil(total / (0.35 * hw * (H - top)))); // keep every k-th node when they would not fit
  const kept = order.map((g) => g.nodes.filter((_: any, i: number) => i % k === 0));
  const hueOf = new Map(order.map((g) => [g.name, g.hue]));
  const grid = new Int16Array(hw * H).fill(-1), cells: number[][][] = order.map(() => []);
  const inb = (x: number, y: number) => x >= 0 && x < hw && y >= top && y < H;
  const free = (x: number, y: number) => inb(x, y) && grid[y * hw + x] < 0;
  const adj = (x: number, y: number) => [[x - 1, y], [x + 1, y], [x, y - 1], [x, y + 1]].filter(([a, b]) => inb(a, b));
  const claim = (i: number, x: number, y: number) => { grid[y * hw + x] = i; cells[i].push([x, y]); };
  const near = (list: number[][]) => { const m = new Map<number, number[]>(); for (const [x, y] of list) for (const [a, b] of adj(x, y)) if (free(a, b)) m.set(b * hw + a, [a, b]); return [...m.values()]; };
  const idx = new Map(order.map((g, i) => [g.name, i]));
  order.forEach((g, i) => {
    const n = kept[i].length, l = layer.get(g.name)!;
    let start: number[] | undefined;
    if (l === 0) {
      const placed = order.flatMap((_, j) => (layer.get(order[j].name) === 0 ? cells[j] : []));
      start = placed.length ? near(placed).sort((p, q) => q[1] - p[1] || q[0] - p[0])[0] : (free(hw - 1, H - 1) ? [hw - 1, H - 1] : undefined);
    } else {
      const ds = deps.get(g.name)!, best = ds.reduce((m, d) => (layer.get(d)! > layer.get(m)! ? d : m), ds[0]);
      let c = near(cells[idx.get(best)!]);
      if (!c.length) c = near(cells.flat());
      start = c.sort((p, q) => p[1] - q[1] || q[0] - p[0])[0];
    }
    if (!start) return;
    claim(i, start[0], start[1]);
    const rnd = prng(g.name);
    while (cells[i].length < n) {
      const fr = near(cells[i]);
      if (!fr.length) break;
      const my = cells[i].reduce((s, c) => s + c[1], 0) / cells[i].length;
      const w = fr.map(([, y]) => Math.min(2.5, Math.max(0.3, 1 + 0.5 * (my - y)))); // mild upward bias
      let r = rnd() * w.reduce((s, v) => s + v, 0), q = 0;
      while (q < w.length - 1 && r >= w[q]) r -= w[q++];
      claim(i, fr[q][0], fr[q][1]);
    }
  });
  // Paint to a full-width pixel layer. Each pixel: ch (plain char), c (xterm colour), a (SGR attr).
  const px: any[] = new Array(W * H).fill(null), at = (x: number, y: number): any => (x >= 0 && x < W && y >= 0 && y < H ? px[y * W + x] : 1);
  const put = (x: number, y: number, p: any) => { px[y * W + x] = p; px[y * W + (W - 1 - x)] = p; };
  const all: number[][] = [];
  cells.forEach((cs, i) => {
    const g = order[i], a = g.strength <= 0 ? '2' : g.strength >= 3 ? '1' : '';
    cs.forEach(([x, y], j) => {
      const nd = kept[i][j];
      let c = g.hue, ch = CH[nd.kind] ?? 'k';
      if (nd.kind === '@') { if (nd.arg === g.name) { c = 232; ch = 'o'; } else c = hueOf.get(nd.arg) ?? 245; }
      else if (nd.kind === 'p') c = 16 + (hash(nd.arg) % 216);
      else if (nd.kind === 'fn') c = 255;
      else if (nd.kind === 'if') c = 226;
      else if (nd.kind === 'k') c = 240;
      else if (nd.kind === 'v') c = 244;
      put(x, y, { ch, c, a, eye: ch === 'o' });
      all.push([x, y]);
    });
  });
  const body = (x: number, y: number) => { const p = at(x, y); return p && p !== 1 && p.ch !== '.'; };
  if (o.laws) for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) { // membrane
    if (px[y * W + x]) continue;
    let t = false;
    for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) if (body(x + dx, y + dy)) t = true;
    if (t) px[y * W + x] = { ch: '.', c: 240, a: '' };
  }
  const solid = all.filter(([x, y]) => !px[y * W + x].eye);
  if (o.ring && solid.length) { // working memory: bright cores near the centroid, in mirrored pairs
    const cy = solid.reduce((s, c) => s + c[1], 0) / solid.length, cx = (W - 1) / 2;
    const d = ([x, y]: number[]) => (x - cx) ** 2 + (y - cy) ** 2;
    [...solid].sort((p, q) => d(p) - d(q) || p[1] - q[1] || p[0] - q[0]).slice(0, Math.min(7, o.ring)).forEach(([x, y]) => put(x, y, { ch: '*', c: 231, a: '1' }));
  }
  if (o.ports) { // four antennae above the body: stdin, stdout, stderr, neural
    let gtop = H;
    for (let y = H - 1; y >= 0; y--) for (let x = 0; x < W; x++) if (body(x, y)) gtop = y;
    [hw - 7, hw - 3, hw + 2, hw + 6].forEach((x, q) => {
      let ty = gtop;
      for (let y = 0; y < H; y++) if (body(x, y)) { ty = y; break; }
      const lit = o.ports[q], red = q === 2;
      if (ty < 2) return;
      px[(ty - 1) * W + x] = { ch: '|', c: lit ? (red ? 196 : 46) : 238, a: '' };
      px[(ty - 2) * W + x] = { ch: lit ? (red ? '!' : '@') : '+', c: lit ? (red ? 196 : 226) : 238, a: lit ? '1' : '' };
    });
  }
  for (let t = 0; t < (o.tasks ?? 0); t++) { // hollow buds: a dim 3x3 ring, outside the membrane near the top
    const cands: number[][] = [];
    for (let y = 2; y < H - 2; y++) for (let x = 2; x < W - 2; x++) {
      if ((t % 2 === 0) !== (x < (W - 1) / 2)) continue;
      let clear = true, nearby = false;
      for (let dy = -3; dy <= 3; dy++) for (let dx = -3; dx <= 3; dx++) {
        const p = at(x + dx, y + dy);
        if (p && p !== 1) { if (Math.abs(dx) <= 2 && Math.abs(dy) <= 2) clear = false; else nearby = true; }
      }
      if (clear) cands.push([nearby ? 0 : 1, y, Math.abs(x - (W - 1) / 2), x]);
    }
    const c = cands.sort((p, q) => p[0] - q[0] || p[1] - q[1] || p[2] - q[2] || p[3] - q[3])[0];
    if (!c) break;
    for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) if (dx || dy) px[(c[1] + dy) * W + c[3] + dx] = { ch: '~', c: 245, a: '' };
  }
  return { px, W, H, order, layer, k, total };
};

// Render pixels as half blocks: 256-colour ANSI, or one character per text row when plain.
const render = ({ px, W, H }: any, plain: boolean) => {
  const rows: string[] = [];
  for (let t = 0; t < H / 2; t++) {
    let s = '', cur = '';
    for (let x = 0; x < W; x++) {
      const a = px[2 * t * W + x], b = px[(2 * t + 1) * W + x];
      if (plain) { s += (a ?? b)?.ch ?? ' '; continue; }
      let ch = ' ', code = '0';
      const sg = (p: any) => `${p.a ? ';' + p.a : ''};38;5;${p.c}`;
      if (a && b) { if (a.c === b.c && a.a === b.a) { ch = '█'; code = '0' + sg(a); } else { ch = '▀'; code = '0' + sg(a) + `;48;5;${b.c}`; } }
      else if (a) { ch = '▀'; code = '0' + sg(a); } else if (b) { ch = '▄'; code = '0' + sg(b); }
      if (code !== cur) { s += `\x1b[${code}m`; cur = code; }
      s += ch;
    }
    rows.push(plain ? s : s + '\x1b[0m');
  }
  return rows;
};

// The key: every word with its node count, in its own colour, grouped by layer, lowest first, wrapped to 100 columns.
const key = (o: any, plain: boolean) => {
  const out: string[] = [], max = Math.max(0, ...o.layer.values());
  for (let l = 0; l <= max; l++) {
    const items = o.order.filter((g: any) => o.layer.get(g.name) === l);
    let line = '', vis = 0, lab = `L${l}`.padEnd(4);
    for (const g of items) {
      const t = `${g.name}(${g.nodes.length})`, piece = plain ? t : `\x1b[${g.strength <= 0 ? '2;' : g.strength >= 3 ? '1;' : ''}38;5;${g.hue}m${t}\x1b[0m`;
      if (vis + t.length + 1 > 94 && line) { out.push(lab + line); line = ''; vis = 0; lab = '    '; }
      line += (line ? ' ' : '') + piece; vis += t.length + 1;
    }
    if (line) out.push(lab + line);
  }
  return out;
};

const frame = (mode: string, genes: any[], ports: any[], ring: number, laws: number, tasks: any[]) => {
  const plain = mode !== 'color';
  const o = grow(genes, { W: 96, H: 64, top: 4, laws, ring, ports, tasks: tasks.length });
  const legend = plain
    ? '@ ref, p primitive, f fn, ? if, k constant, v variable, a apply, o eye (self-call), . membrane (laws), * core (memory), |+ antennae (@ lit, ! stderr), ~ bud (open task)'
    : 'one cell per node | hue = word, speckled with what it uses | dark eye = self-call | grey skin = laws | white = memory | antennae = ports | ring = open task | faint = never fired, bold = strong';
  return [`${genes.length} words  ${o.total} nodes  1 cell = ${o.k} node${o.k === 1 ? '' : 's'}`, ...render(o, plain), '', ...key(o, plain), '', legend].join('\n');
};

const stages = (mode: string, lists: any[]) => {
  if (!lists.length) return 'no stages yet';
  const plain = mode !== 'color', out: string[] = [];
  const orgs = lists.map((l, i) => {
    const o = grow(toGenes(l), { W: 48, H: 32, top: 0 });
    return [`stage ${i + 1}  ${o.total} nodes` + (o.k > 1 ? `  1 cell = ${o.k}` : ''), render(o, plain)] as [string, string[]];
  });
  for (let i = 0; i < orgs.length; i += 2) {
    const ch = orgs.slice(i, i + 2);
    out.push(ch.map(([t]) => t.padEnd(48)).join('  ').trimEnd());
    for (let r = 0; r < 16; r++) out.push(ch.map(([, rows]) => rows[r]).join('  '));
    out.push('');
  }
  return out.join('\n');
};

export default {
  decode: (text: string): string => {
    try {
      const f = sexps(text)[0];
      if (Array.isArray(f) && f[0] === 'frame' && f.length === 7)
        return frame(String(f[1]), toGenes(f[2]), f[3] ?? [], Number(f[4]) || 0, Number(f[5]) || 0, Array.isArray(f[6]) ? f[6] : []);
      if (Array.isArray(f) && f[0] === 'stages') return stages(String(f[1]), f.slice(2));
    } catch { /* fall through to the message */ }
    return 'expected (frame MODE GENES PORTS MEMORY LAWS TASKS) or (stages MODE GENES ...)';
  },
  encode: (v: unknown): string => String(v),
};
