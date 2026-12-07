#!/bin/sh
# swe.sh <lite.json> <instance id>...: SWE-bench Lite instances (pytest-dev/pytest) as bench tasks, in the "tests given" variant: every arm sees the
# issue text and the failing tests (the instance's test patch is in the base tree); the hidden check is FAIL_TO_PASS and PASS_TO_PASS.
# Writes $BENCH_TASKS/<id>/{repo,task.txt,check,score,venv}. Each instance gets a Python 3.9 venv with its pytest version's test deps; the tree's
# own src/ is what runs (PYTHONPATH=src). The pytest clone is cached at $BENCH_TASKS/.pytest.git.
set -eu
lite=${1:?usage: swe.sh <lite.json> <id>...}; shift; T=${BENCH_TASKS:?set BENCH_TASKS}; mkdir -p "$T"
[ -d "$T/.pytest.git" ] || git clone -q --filter=blob:none https://github.com/pytest-dev/pytest "$T/.pytest.git"
for id in "$@"; do
  d=$T/$id; [ -f "$d/score" ] && continue; rm -rf "$d"; mkdir -p "$d/repo"
  python3 - "$lite" "$id" "$d" <<'PY'
import json, sys, shlex
lite, iid, d = sys.argv[1:]
r = next(x for x in json.load(open(lite)) if x['instance_id'] == iid)
open(f'{d}/meta', 'w').write(f"{r['base_commit']} {r['version']}\n")
open(f'{d}/test.patch', 'w').write(r['test_patch'])
open(f'{d}/task.txt', 'w').write(r['problem_statement'].strip() + '\n\nThe failing tests that must pass: ' + ' '.join(json.loads(r['FAIL_TO_PASS'])) + '\n')
run = f'PYTHONPATH=src {d}/venv/bin/python -m pytest -q -p no:cacheprovider'
f2p, p2p = json.loads(r['FAIL_TO_PASS']), json.loads(r['PASS_TO_PASS'])
open(f'{d}/check', 'w').write(f"git checkout -q base -- testing && {run} -x {' '.join(map(shlex.quote, f2p))} 2>&1")
open(f'{d}/score', 'w').write(f"{run} {' '.join(map(shlex.quote, f2p + p2p))}\n")
PY
  read base ver < "$d/meta"
  git -C "$T/.pytest.git" archive "$base" | tar xf - -C "$d/repo"
  (cd "$d/repo" && git apply "$d/test.patch")
  v=$(ls "$d/repo/src/_pytest" > /dev/null 2>&1 && echo src) ; [ -n "$v" ] || { echo "swe: $id has no src/ layout" >&2; exit 1; }
  echo "version = '$ver.0'; __version__ = version" > "$d/repo/src/_pytest/_version.py"
  uv venv -q -p 3.9 "$d/venv" && uv pip install -q -p "$d/venv/bin/python" "pytest[testing]==$ver.0" 2>&1 | tail -2
  echo "swe: $id ready (pytest $ver)"
done
