// loop.mjs <tree> <task file>: arm L, a plain loop with one tool (a shell in the tree). The model is the command $BENCH_MODEL_CMD (default: lab/neural-api.mjs),
// which reads the transcript on stdin and writes its reply; a fenced sh block in the reply is run, anything else ends the loop. Limits: 25 calls, 5 minutes.
// Prints one line: calls, in, out, cost (micro-dollars at Sonnet's list price), wall seconds.
import { spawnSync } from 'node:child_process';
import { readFileSync, rmSync, existsSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, dirname } from 'node:path';
const [tree, taskFile] = process.argv.slice(2), here = dirname(new URL(import.meta.url).pathname);
const cmd = process.env.BENCH_MODEL_CMD || `node ${join(here, '../neural-api.mjs')}`, t0 = Date.now(), use = join(tmpdir(), `loop-${process.pid}.use`);
// A real multi-turn conversation: earlier turns go as turns (in the system file's ';; <' / ';; >' form, as amorph's do), so the prefix is cached the same way.
const sysBase = readFileSync(join(here, 'loop.sys'), 'utf8').trimEnd(), sysFile = join(tmpdir(), `loop-${process.pid}.sys`), turns = [];
let user = 'Task:\n' + readFileSync(taskFile, 'utf8').trim(), calls = 0, tin = 0, tout = 0;
while (calls < 25 && Date.now() - t0 < 300000) {
  writeFileSync(sysFile, sysBase + turns.map(([u, a]) => `\n;; <\n${u}\n;; >\n${a}`).join('') + '\n');
  const r = spawnSync('sh', ['-c', cmd], { input: user, encoding: 'utf8', env: { ...process.env, AMORPH_SYSTEM_FILE: sysFile, AMORPH_USAGE_FILE: use, AMORPH_PATH: 'loop' }, maxBuffer: 1 << 26 });
  calls++;
  if (r.status) { console.error('loop: model failed: ' + r.stderr.slice(-300)); break; }
  // one command a turn, in either form the model reaches for (a fenced sh block, or an invoke tag); anything after it, such as imagined output, is cut
  const m = /```(?:sh|bash)\n([\s\S]*?)```|<parameter name="command">([\s\S]*?)<\/parameter>/.exec(r.stdout);
  const block = m && [null, m[1] ?? m[2]];
  turns.push([user, (m ? r.stdout.slice(0, m.index + m[0].length) : r.stdout).trim() || '(empty)']);
  if (!block) break;
  const o = spawnSync('bash', ['-c', block[1]], { cwd: tree, encoding: 'utf8', timeout: 60000, env: { ...process.env, PYTHONDONTWRITEBYTECODE: '1' } });
  user = `[exit ${o.status ?? 124}]\n${((o.stdout ?? '') + (o.stderr ?? '')).slice(-4000)}`;
}
rmSync(sysFile, { force: true });
if (existsSync(use)) for (const l of readFileSync(use, 'utf8').split('\n')) { const m = / in (\d+) out (\d+)/.exec(l); if (m) { tin += +m[1]; tout += +m[2]; } }
rmSync(use, { force: true });
console.log([calls, tin, tout, tin * 2 + tout * 10, Math.round((Date.now() - t0) / 1000)].join('\t'));
