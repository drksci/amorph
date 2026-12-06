#!/bin/sh
# Smoke test: build, then drive the Lean REPL over JSON.
set -e
cd "$(dirname "$0")"
export PATH="$HOME/.elan/bin:$PATH"
lake build
echo '--- good command'
printf '%s\n\n' '{"cmd": "def double (n : Nat) : Nat := n + n\n#eval double 21"}' | lake exe repl
echo '--- deliberate error'
out=$(printf '%s\n\n' '{"cmd": "def bad : Nat := \"x\""}' | lake exe repl)
echo "$out"
echo "$out" | grep -q '"severity": *"error"' && echo "$out" | grep -q '"pos"' || { echo "no positioned error"; exit 1; }
echo 'lean ok'
