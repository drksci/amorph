// lean: draws body/lib/lean/<def>.am from the maze Lean the organism keeps (organism/lean/Amorph/Maze.lean), one unit per definition, and the
// three definitions the food cases are written with (See, open3, cut3). A unit is (u lean/<def> (lean "<def> : <type>") (lean "<source>")):
// the contract is the type, the impl the definition as a string leaf. The maze ones are already in the library the REPL imports (Amorph.Maze),
// so they are only to be read; the others are the prelude body/kernel.ts assembles in front of every Lean check (namespace Amorph.Body).
// usage: node lab/colony/lean.mjs   (writes body/lib/lean/; run by hand, the output is committed)
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
const here = join(dirname(fileURLToPath(import.meta.url)), '../..');
const src = readFileSync(join(here, 'organism/lean/Amorph/Maze.lean'), 'utf8');
const body = src.slice(src.indexOf('namespace Amorph.Maze') + 'namespace Amorph.Maze'.length, src.indexOf('end Amorph.Maze')).trim().split('\n\n');
const types = { Pos: 'Type', Maze: 'Type', fnv: 'String → Nat', step: 'Pos → Nat → Pos', carve: 'Maze → Nat → Nat → Int', look: 'Maze → Pos → List Nat',
  goal: 'Maze → Pos', ring: 'Maze → Pos → Nat → List Pos → List Pos → Nat → Nat', far: 'Maze → Nat', walks: 'Maze → List Pos → Bool' };
const defs = {};
for (let i = 0; i < body.length; i++) {
  const m = /^(?:abbrev|structure|def) (\w+)/m.exec(body[i]);
  if (!m) fail('no definition in: ' + body[i]);
  // a doc comment stands in the chunk before its definition
  defs[m[1]] = body[i];
}
const prelude = {
  See: ['Type', 'abbrev See := Pos → List Nat'],
  open3: ['See', 'def open3 : See := fun p => [0, 1, 2, 3].filter fun d => (d != 2 || 0 < p.2) && (d != 3 || 0 < p.1) && (step p d).1 < 3 && (step p d).2 < 3'],
  cut3: ['See', 'def cut3 : See := fun p => (open3 p).filter fun d => step p d != (1, 0)'],
};
function fail(m) { throw new Error(m); }
const dir = join(here, 'body/lib/lean'); mkdirSync(dir, { recursive: true });
const put = (n, type, source) => writeFileSync(join(dir, n + '.am'), `(u lib/lean/${n} (lean ${JSON.stringify(n + ' : ' + type)}) (lean ${JSON.stringify(source)}))\n`);
for (const n of Object.keys(types)) { if (!defs[n]) fail('no ' + n); put(n, types[n], defs[n]); }
for (const [n, [t, s]] of Object.entries(prelude)) put(n, t, s);
console.log(Object.keys(types).length + Object.keys(prelude).length + ' lean units');
