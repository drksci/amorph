// maze: a maze seen one cell at a time. Moves go in, one per line (n e s w); the local view comes back.
// usage: node maze.js init <w> <h> <seed>   (from outside the tree: lays a maze, prints its shortest path)
// state is .amorph/maze.json (or $MAZE_STATE), outside the world: no term can read the map.
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';
import { dirname } from 'node:path';

const file = process.env.MAZE_STATE || '.amorph/maze.json';
const D = { n: [0, -1], e: [1, 0], s: [0, 1], w: [-1, 0] };
const L = 'nesw';
const opp = { n: 's', s: 'n', e: 'w', w: 'e' };
const cell = (m, c, d) => (((c / m.w) | 0) + D[d][1]) * m.w + (c % m.w) + D[d][0];

// a perfect maze (one path between any two cells) carved depth-first from a seeded generator
function carve(w, h, seed) {
  let a = seed >>> 0;
  const rnd = () => { a = (a + 0x6D2B79F5) >>> 0; let t = a; t = Math.imul(t ^ (t >>> 15), t | 1); t ^= t + Math.imul(t ^ (t >>> 7), t | 61); return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
  const open = Array.from({ length: w * h }, () => '');
  const seen = new Set([0]), stack = [0];
  while (stack.length) {
    const c = stack[stack.length - 1], x = c % w, y = (c / w) | 0;
    const next = [...L].filter(d => { const nx = x + D[d][0], ny = y + D[d][1]; return nx >= 0 && ny >= 0 && nx < w && ny < h && !seen.has(ny * w + nx); });
    if (!next.length) { stack.pop(); continue; }
    const d = next[Math.floor(rnd() * next.length)], n = cell({ w }, c, d);
    open[c] += d; open[n] += opp[d]; seen.add(n); stack.push(n);
  }
  return open;
}
const shortest = (m) => {
  const dist = new Map([[0, 0]]), q = [0];
  while (q.length) { const c = q.shift(); for (const d of m.open[c]) { const n = cell(m, c, d); if (!dist.has(n)) { dist.set(n, dist.get(c) + 1); q.push(n); } } }
  return dist.get(m.w * m.h - 1);
};
const make = (w, h, seed) => ({ w, h, seed, open: carve(w, h, seed) });

if (process.argv[2] === 'init') {
  const [w, h, seed] = process.argv.slice(3).map(Number);
  mkdirSync(dirname(file), { recursive: true });
  writeFileSync(file, JSON.stringify({ w, h, seed, at: 0, steps: 0 }));
  console.log(shortest(make(w, h, seed)));
} else {
  const input = readFileSync(0, 'utf8');
  const s = JSON.parse(readFileSync(file, 'utf8')), m = { ...make(s.w, s.h, s.seed), at: s.at, steps: s.steps };
  const goal = m.w * m.h - 1;
  for (const c of input.split(/\s+/).join('').toLowerCase()) {
    if (m.at === goal) break;              // the maze ends at the goal
    if (!(c in D)) continue;
    m.steps++;                             // a wall costs a step too, and does not move
    if (m.open[m.at].includes(c)) m.at = cell(m, m.at, c);
  }
  writeFileSync(file, JSON.stringify({ w: m.w, h: m.h, seed: m.seed, at: m.at, steps: m.steps }));
  console.log(`moves: n e s w, one per line\nopen: ${[...L].filter(d => m.open[m.at].includes(d)).join(' ')}\ngoal: ${m.at === goal ? 'yes' : 'no'}\nsteps: ${m.steps}`);
}
