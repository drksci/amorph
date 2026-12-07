"""Scrub run data before it is committed: keep what the benchmark measured, drop what describes the machine it ran on.

python3 lab/bench/scrub.py <file or dir> ...

- A Claude Code `system/init` event is cut to type, subtype, model, tools and claude_code_version: the rest lists the
  host's plugins, skills, sockets and paths, none of which the benchmark compares.
- Absolute scratch paths become $RUN, so a path reads as relative to the run directory.
SCRUB_EXTRA=a,b also replaces those literal strings (an id split across stream fragments). Idempotent; edits in place; touches .jsonl, .html, .tsv, .txt, .log, .patch, .task and .am files only.
"""
import json, os, re, sys

KEEP = ('type', 'subtype', 'model', 'tools', 'claude_code_version')
PATH = re.compile(r'/tmp/claude-0/[^\s"\'\\<>]*?/bench(?=/)|/tmp/claude-0/s/\d+/scratchpad|/root/\.claude/[^\s"\'\\<>]*|/tmp/cc-socks/[^\s"\'\\<>]*|/tmp/claude-0/[^\s"\'\\<>]*')
ORG = re.compile(r'\b[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}_[0-9a-f-]{36}\b')
EXT = ('.jsonl', '.html', '.tsv', '.txt', '.log', '.patch', '.task', '.am')


def init(line):
    try:
        d = json.loads(line)
    except ValueError:
        return line
    if isinstance(d, dict) and d.get('type') == 'system' and d.get('subtype') == 'init':
        return json.dumps({k: d[k] for k in KEEP if k in d}) + '\n'
    return line


def scrub(p):
    s = open(p, encoding='utf-8', errors='surrogateescape').read()
    t = ''.join(init(l) for l in s.splitlines(True)) if p.endswith('.jsonl') else s
    t = re.sub(r'"subtype":"init".*?"written_at":"[^"]*"\}', '"subtype":"init"}', t) if p.endswith('.html') else t
    t = re.sub(r'([/-])s([/-])\d{9,}\2', r'\1s\2$ID\2', ORG.sub('$ORG', PATH.sub('$RUN', t)))
    for w in filter(None, os.environ.get('SCRUB_EXTRA', '').split(',')):
        t = t.replace(w, '$ID')
    if t != s:
        open(p, 'w', encoding='utf-8', errors='surrogateescape').write(t)
        return 1
    return 0


n = 0
for a in sys.argv[1:]:
    for root, _, files in (os.walk(a) if os.path.isdir(a) else [(os.path.dirname(a), None, [os.path.basename(a)])]):
        for f in files:
            q = os.path.join(root, f)
            if os.path.islink(q):  # a link into a scratch dir: point it at $RUN instead
                t = os.readlink(q); u = PATH.sub('$RUN', t)
                if u != t: os.unlink(q); os.symlink(u, q); n += 1
            elif f.endswith(EXT):
                n += scrub(q)
print(f'scrubbed {n} files')
