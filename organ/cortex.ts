// organ/cortex: where thinking happens. Shows the prompt to a language model and returns the term it speaks.
import { spawn } from 'node:child_process';
const model = 'claude -p --tools "" --strict-mcp-config --no-session-persistence --system-prompt "You are the cortex of amorph. Reply with exactly one term in its language and nothing else."';
export default (prompt: string) => new Promise((resolve, reject) => {
  const child = spawn(process.env.AMORPH_CORTEX || model, { shell: true, stdio: ['pipe', 'pipe', 'pipe'] });
  let out = '', err = '';
  child.stdout.on('data', d => out += d);
  child.stderr.on('data', d => err += d);
  child.on('error', reject);
  child.on('close', code => code
    ? reject(new Error('cortex: ' + (err.trim() || 'exit ' + code)))
    : resolve(out.trim().replace(/^```\w*\n|\n```$/g, '')));
  child.stdin.on('error', () => {});
  child.stdin.end(prompt);
});
