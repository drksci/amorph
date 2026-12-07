// want.mjs <id> <check file> <task file>: the unit that posts a task as a want, (u want/<id> (sh "check" "text") (_))
import { readFileSync } from 'node:fs';
const [id, check, task] = process.argv.slice(2), s = f => JSON.stringify(readFileSync(f, 'utf8').trim());
console.log(`(u want/${id} (sh ${s(check)} ${s(task)}) (_))`);
