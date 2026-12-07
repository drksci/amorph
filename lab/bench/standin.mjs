// standin.mjs: a stand-in for the model of arms A and S (no API). It fills the want named in $BENCH_WANT with the reference solution in $BENCH_REF.
// Asleep (path "sleep", arm S) it does what a body might do with the replay: if the replay holds no bind/conv, it writes one, a binder that reads the
// converter's name and its cases or factor from the task text and emits the script (standin-conv.am); otherwise it answers with nothing.
import { readFileSync } from 'node:fs';
const prompt = readFileSync(0, 'utf8');
if (process.env.AMORPH_PATH === 'sleep') {
  console.log(/\(u bind\/conv /.test(prompt) ? '()' : `(swap "bind/conv" false 'true '${readFileSync(new URL('./standin-conv.am', import.meta.url), 'utf8').trim()})`);
} else {
  const w = process.env.BENCH_WANT;
  console.log(`(swap ${JSON.stringify(w)} (hash ${JSON.stringify(w)}) ${JSON.stringify(readFileSync(process.env.BENCH_REF, 'utf8'))})`);
}
