Run data behind lab/JOURNAL.md E16 and the traces in lab/bench/traces/. These are compact copies of run.sh output dirs: results.tsv, the per-task files (arrivals, ledger, patch, task, io.jsonl, turns.json, V's stream-json) and the body's var/log (`<g>.varlog/`, which includes S's dream log). The body trees and blob stores are left out.
- c4/: blocksworld B1-B5, seed 1, A L V, captured with in/out for the trace. L-1-xmlbug is the first L run, which lost B4 and B5 to the `<parameter name="cmd">` transform bug.
- habit/: arm H. H-1 converters, H-2 blocksworld (habit kept out of the hole set), H-3 B1-B5 (habit wakes a thought).
- bw/: blocksworld B1-B8. A-1, S-1..3 (async dream), V-1.
- rosa/: Rosa's Flowers N1-N20, seed 1 (E19, E20). R-1 amorph + reflex, A-1 amorph, V-1 Claude Code, W-1 Claude Code + the same reflex (the fairness control).
- courier/: the courier's day D1-D20 (E17, E20). Seed 1: R-1, A-1, V-1, and R-1-slow-reflex (the first reflex, which replayed every past method). Seed 2: R-2, V-2, and V-2-D15-rerun (day 15 alone, after an API safeguard error).
- c3/: R-3, amorph + reflex on the C3 tasks, seed 3.

All run data is passed through `lab/bench/scrub.py` before it is committed: host details in Claude Code's init events and absolute scratch paths are removed.
