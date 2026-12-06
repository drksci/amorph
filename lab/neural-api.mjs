// neural-api: a dev/neural wiring that asks a Claude model through the Messages API.
// Reads the prompt on stdin, writes the reply text on stdout. Wire it with
//   echo 'node /abs/path/lab/neural-api.mjs' > organism/.amorph/dev/neural
// The key comes from ANTHROPIC_API_KEY, or from the file named by AMORPH_KEY_FILE. The model is AMORPH_MODEL (default claude-haiku-5-5), the reply cap AMORPH_MAX_TOKENS (default 4096; a model that thinks first needs room for that too).
// AMORPH_SYSTEM_FILE, if set, names a file whose text is sent as the system prompt in place of the line below (body/kernel.ts sends env/sys);
// AMORPH_USAGE_FILE, if set, is a file the usage line is also appended to, so the body's kernel can debit the real tokens. Unset, nothing changes.
// The kernel caches every reply under the address of its prompt, so this runs only on a miss.
import { appendFileSync, readFileSync } from 'node:fs';

const key = process.env.ANTHROPIC_API_KEY || (process.env.AMORPH_KEY_FILE && readFileSync(process.env.AMORPH_KEY_FILE, 'utf8').trim());
if (!key) { console.error('neural-api: no key (ANTHROPIC_API_KEY or AMORPH_KEY_FILE)'); process.exit(1); }
const prompt = readFileSync(0, 'utf8');
const sys = process.env.AMORPH_SYSTEM_FILE ? readFileSync(process.env.AMORPH_SYSTEM_FILE, 'utf8') : 'Reply with the code the prompt asks for and nothing else: no prose, no Markdown fences.';
const body = {
  model: process.env.AMORPH_MODEL || 'claude-haiku-5-5',
  max_tokens: Number(process.env.AMORPH_MAX_TOKENS) || 4096,
  system: sys.split('\n;; <\n')[0],
  // A system file may carry earlier turns after its system text: each turn is ';; <' (what was shown) then ';; >' (what was said back), on lines of their own.
  // They go ahead of the prompt as turns of the conversation, so a model sees replies in the language before it gives one.
  messages: [...sys.split('\n;; <\n').slice(1).flatMap(t => { const [u, a] = t.split('\n;; >\n'); return [{ role: 'user', content: u }, { role: 'assistant', content: a.trimEnd() }]; }), { role: 'user', content: prompt }],
};
for (let attempt = 0; ; attempt++) {
  const r = await fetch('https://api.anthropic.com/v1/messages', {
    method: 'POST',
    headers: { 'x-api-key': key, 'anthropic-version': '2023-06-01', 'content-type': 'application/json' },
    body: JSON.stringify(body),
  });
  if (r.ok) {
    const j = await r.json();
    process.stdout.write(j.content.filter(c => c.type === 'text').map(c => c.text).join(''));
    const usage = `neural-api: ${body.model} in ${j.usage.input_tokens} out ${j.usage.output_tokens} stop ${j.stop_reason}`;
    console.error(usage);
    if (process.env.AMORPH_USAGE_FILE) appendFileSync(process.env.AMORPH_USAGE_FILE, usage + '\n');
    break;
  }
  if (attempt < 4 && (r.status === 429 || r.status >= 500)) { await new Promise(s => setTimeout(s, 2000 * 2 ** attempt)); continue; }
  console.error(`neural-api: HTTP ${r.status} ${await r.text()}`); process.exit(1);
}
