// standin-loop.mjs: a stand-in for the model of arm L (no API). First turn it runs the reference solution, then it stops.
import { readFileSync } from 'node:fs';
const t = readFileSync(0, 'utf8');
console.log(/\[exit \d+\]/.test(t) ? 'Done.' : '```sh\n' + readFileSync(process.env.BENCH_REF, 'utf8') + '```');
