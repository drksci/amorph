// standin.mjs: a stand-in for the model of arm A (no API). It fills the want named in $BENCH_WANT with the reference solution in $BENCH_REF.
import { readFileSync } from 'node:fs';
readFileSync(0);
const w = process.env.BENCH_WANT;
console.log(`(swap ${JSON.stringify(w)} (hash ${JSON.stringify(w)}) ${JSON.stringify(readFileSync(process.env.BENCH_REF, 'utf8'))})`);
