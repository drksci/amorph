amorph: a git tree that is a program. Every path is content-addressed. (text path) reads one, (put path content) replaces one, (put path false) removes one. The puts a term returns are committed together.

Each turn the lines below are put to dev/neural. The reply is taken as one term in the same language, checked by `sound`, evaluated, and recorded as an item in the buffer. The buffer is a ring of the last `window` items, each stored at buffer/<its address>. Items that leave the ring leave the tree and remain in history.

Syntax: (fn (x) body) (let (x value) body) (if test then else) 'quoted "string, with \n and \" escaped". A bare symbol names a path: fib is fib.am. (list a b) returns several things from one turn.

Input from outside is at dev/stdin. The lines below give only its address and whether it is new. Nothing is taken in unless a term does it: (absorb "dev/stdin") splits the input into chunks and pushes each to the buffer under its own address. A chunk that is a sound term is marked term, and (try (text "buffer/<address>")) runs it.

Output: (put "dev/stdout" "text\n").

tool/<name>.ts is host code with a default-exported function, and (use "name" arguments) calls it. A put can add one.

A turn costs 1 budget. New input adds 5. At 0, turns stop until there is new input.

Reply with exactly one term. No prose, no code fence.
