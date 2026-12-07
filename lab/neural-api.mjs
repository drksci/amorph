// neural-api: a dev/neural wiring that asks a Claude model through the Messages API.
// Reads the prompt on stdin, writes the reply text on stdout. Wire it with
//   echo 'node /abs/path/lab/neural-api.mjs' > organism/.amorph/dev/neural
// The key comes from ANTHROPIC_API_KEY, or from the file named by AMORPH_KEY_FILE. The model is AMORPH_MODEL (default claude-haiku-5-5), the reply cap AMORPH_MAX_TOKENS (default 4096; a model that thinks first needs room for that too).
// AMORPH_SYSTEM_FILE, if set, names a file whose text is sent as the system prompt in place of the line below (body/kernel.ts sends env/sys);
// AMORPH_USAGE_FILE, if set, is a file the usage line is also appended to, so the body's kernel can debit the real tokens. Unset, nothing changes.
// AMORPH_TRACE_FILE, if set, is a file one JSON line {path, model, system_len, prompt, reply} is appended to per call (path is $AMORPH_PATH; bench/trace.mjs shows them).
// The body's kernel clears it for its own calls, which it records itself, cache hits included; arm L (bench/loop.mjs) is the caller that keeps it.
// The kernel caches every reply under the address of its prompt, so this runs only on a miss.
import { appendFileSync, readFileSync } from 'node:fs';

const key = process.env.ANTHROPIC_API_KEY || (process.env.AMORPH_KEY_FILE && readFileSync(process.env.AMORPH_KEY_FILE, 'utf8').trim());
if (!key) { console.error('neural-api: no key (ANTHROPIC_API_KEY or AMORPH_KEY_FILE)'); process.exit(1); }
const prompt = readFileSync(0, 'utf8');
const sys = process.env.AMORPH_SYSTEM_FILE ? readFileSync(process.env.AMORPH_SYSTEM_FILE, 'utf8') : 'Reply with the code the prompt asks for and nothing else: no prose, no Markdown fences.';
const body = {
  model: process.env.AMORPH_MODEL || 'claude-haiku-5-5',
  max_tokens: Number(process.env.AMORPH_MAX_TOKENS) || 4096,
  // AMORPH_EFFORT (low, medium, high, ...): how much the model thinks before it replies; thinking is billed as output. Unset, the model's default.
  ...(process.env.AMORPH_EFFORT ? { output_config: { effort: process.env.AMORPH_EFFORT } } : {}),
  system: sys.split('\n;; <\n')[0],
  // A system file may carry earlier turns after its system text: each turn is ';; <' (what was shown) then ';; >' (what was said back), on lines of their own.
  // They go ahead of the prompt as turns of the conversation, so a model sees replies in the language before it gives one.
  messages: [...sys.split('\n;; <\n').slice(1).flatMap(t => { const [u, a] = t.split('\n;; >\n'); return [{ role: 'user', content: u }, { role: 'assistant', content: a.trimEnd() }]; }), { role: 'user', content: prompt }],
};
// Prompt caching: the system text and the earlier turns are the same on every call, the prompt is not. One breakpoint goes on the last
// stable block (the last earlier turn, or the system text when there are none), so that prefix is read from the cache at a tenth of the price.
// Below the model's minimum (512 tokens on the current models) it silently does not cache.
{
  const turns = body.messages.slice(0, -1);
  if (turns.length) { const a = turns[turns.length - 1]; a.content = [{ type: 'text', text: a.content, cache_control: { type: 'ephemeral' } }]; }
  else body.system = [{ type: 'text', text: body.system, cache_control: { type: 'ephemeral' } }];
}
// What the kernel debits is 'in': uncached input, plus cache writes at 1.25x and cache reads at the model's read rate, in input-token units.
const readRate = /sonnet-5-5|opus-5-5/.test(body.model) ? 0.05 : /fable-5-2|fable-5-1/.test(body.model) ? 0.025 : 0.1;
for (let attempt = 0; ; attempt++) {
  const r = await fetch('https://api.anthropic.com/v1/messages', {
    method: 'POST',
    headers: { 'x-api-key': key, 'anthropic-version': '2023-06-01', 'content-type': 'application/json' },
    body: JSON.stringify(body),
  });
  if (r.ok) {
    const j = await r.json();
    const text = j.content.filter(c => c.type === 'text').map(c => c.text).join('');
    process.stdout.write(text);
    if (process.env.AMORPH_TRACE_FILE) appendFileSync(process.env.AMORPH_TRACE_FILE, JSON.stringify({ path: process.env.AMORPH_PATH || '', model: body.model, system_len: sys.length, prompt, reply: text }) + '\n');
    const u = j.usage, w = u.cache_creation_input_tokens || 0, rd = u.cache_read_input_tokens || 0;
    const usage = `neural-api: ${body.model} in ${Math.ceil(u.input_tokens + 1.25 * w + readRate * rd)} out ${u.output_tokens} stop ${j.stop_reason} raw ${u.input_tokens} write ${w} read ${rd}`;
    console.error(usage);
    if (process.env.AMORPH_USAGE_FILE) appendFileSync(process.env.AMORPH_USAGE_FILE, usage + '\n');
    break;
  }
  if (attempt < 4 && (r.status === 429 || r.status >= 500)) { await new Promise(s => setTimeout(s, 2000 * 2 ** attempt)); continue; }
  console.error(`neural-api: HTTP ${r.status} ${await r.text()}`); process.exit(1);
}
