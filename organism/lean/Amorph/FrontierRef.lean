import Amorph.Frontier
import Amorph.StudyRef
/-! Reference implementations for the frontier tasks, and the golden verdicts. Not imported by Amorph.lean, so no arm
of the frontier study can see them. Each task has two: `scratch`, which uses only the maze primitives (`step`, and `see` as a function),
and `W`, which is written over the words of the study's twenty grow tasks (StudyRef.lean), as a model with that library would. The
size of each is measured by lab/frontier/lengths.sh. All are total: a search counts down a fuel Nat. A definition ends at the
next blank line, so lengths.sh can cut it out; helpers sit in its `where`. -/
namespace Amorph.FrontierRef
open Amorph.Maze

/-! ## From scratch -/

def keyDoors (s t : Pos) (keys doors : List Pos) (see : Pos → List Nat) : Option Nat := go 400 0 [(s, 0)] [(s, 0)]
where
  bit (q : Pos) (m : Nat) : Nat := (List.range keys.length).foldl (fun m i => if keys[i]! == q then m ||| (1 <<< i) else m) m
  shut (q : Pos) (m : Nat) : Bool := (List.range doors.length).any fun i => doors[i]! == q && (m / 2 ^ i) % 2 == 0
  go : Nat → Nat → List (Pos × Nat) → List (Pos × Nat) → Option Nat
  | 0, _, _, _ => none
  | f + 1, d, seen, front =>
    if front.any (fun x => x.1 == t) then some d
    else if front.isEmpty then none
    else
      let nxt := front.foldl (fun (a : List (Pos × Nat) × List (Pos × Nat)) (p, m) =>
        ((see p).map (step p)).foldl (fun (a : List (Pos × Nat) × List (Pos × Nat)) q =>
          let n := (q, bit q m)
          if shut q m || a.1.contains n then a else (a.1 ++ [n], a.2 ++ [n])) a) (seen, [])
      go f (d + 1) nxt.1 nxt.2

def tourAny (s : Pos) (goals : List Pos) (see : Pos → List Nat) : Option Nat :=
  ((perms 5 goals).filterMap fun p => ((s :: p).zip p).foldl (fun a (x, y) => do let u ← a; let v ← dist x y; pure (u + v)) (some 0)).min?
where
  perms : Nat → List Pos → List (List Pos)
  | 0, _ => [[]]
  | f + 1, l => if l.isEmpty then [[]] else l.flatMap fun x => (perms f (l.erase x)).map (x :: ·)
  dist (a b : Pos) : Option Nat := distGo b 100 0 [a] [a]
  distGo (b : Pos) : Nat → Nat → List Pos → List Pos → Option Nat
  | 0, _, _, _ => none
  | f + 1, d, seen, front =>
    if front.contains b then some d
    else if front.isEmpty then none
    else
      let nxt := front.foldl (fun (a : List Pos × List Pos) p =>
        ((see p).map (step p)).foldl (fun (a : List Pos × List Pos) q => if a.1.contains q then a else (a.1 ++ [q], a.2 ++ [q])) a) (seen, [])
      distGo b f (d + 1) nxt.1 nxt.2

def countShortest (s t : Pos) (see : Pos → List Nat) : Nat := go 100 [(s, 1)] [s]
where
  go : Nat → List (Pos × Nat) → List Pos → Nat
  | 0, _, _ => 0
  | f + 1, front, seen =>
    match front.lookup t with
    | some c => c
    | none =>
      if front.isEmpty then 0
      else
        let nxt := front.foldl (fun (acc : List (Pos × Nat)) (p, c) =>
          ((see p).map (step p)).foldl (fun (acc : List (Pos × Nat)) q =>
            if seen.contains q then acc
            else match acc.lookup q with
              | some _ => acc.map fun (r, v) => if r == q then (r, v + c) else (r, v)
              | none => acc ++ [(q, c)]) acc) []
        go f nxt (seen ++ nxt.map (·.1))

def breakWalls (n : Nat) (s t : Pos) (see : Pos → List Nat) : Nat := go 100 0 (flood 200 [s] [s])
where
  flood : Nat → List Pos → List Pos → List Pos
  | 0, _, seen => seen
  | f + 1, front, seen =>
    let nxt := front.foldl (fun a p => ((see p).map (step p)).foldl (fun a q => if a.contains q || seen.contains q then a else a ++ [q]) a) []
    if nxt.isEmpty then seen else flood f nxt (seen ++ nxt)
  go : Nat → Nat → List Pos → Nat
  | 0, k, _ => k
  | f + 1, k, seen =>
    if seen.contains t then k
    else
      let nxt := ((seen.flatMap fun p => [0, 1, 2, 3].map (step p ·)).filter fun q => q.1 < n && q.2 < n && !seen.contains q).eraseDups
      go f (k + 1) (flood 200 nxt (seen ++ nxt))

def cutCells (s t : Pos) (see : Pos → List Nat) : List Pos :=
  if (reach (fun _ => false) 200 [s] [s]).contains t then
    (reach (fun _ => false) 200 [s] [s]).filter fun x => x != s && x != t && !(reach (· == x) 200 [s] [s]).contains t
  else []
where
  reach (bad : Pos → Bool) : Nat → List Pos → List Pos → List Pos
  | 0, _, seen => seen
  | f + 1, front, seen =>
    let nxt := front.foldl (fun a p => ((see p).map (step p)).foldl (fun a q => if bad q || a.contains q || seen.contains q then a else a ++ [q]) a) []
    if nxt.isEmpty then seen else reach bad f nxt (seen ++ nxt)

def patrol (s t : Pos) (route : List Pos) (see : Pos → List Nat) : Option Nat := go (route.length * 40) 0 [s]
where
  go : Nat → Nat → List Pos → Option Nat
  | 0, _, _ => none
  | f + 1, tau, cur =>
    if cur.contains t then some tau
    else if cur.isEmpty then none
    else
      let g := route[(tau + 1) % route.length]!
      let nxt := cur.foldl (fun a p => (p :: (see p).map (step p)).foldl (fun a q => if q == g || a.contains q then a else a ++ [q]) a) []
      go f (tau + 1) nxt

def farthestPair (s : Pos) (see : Pos → List Nat) : Pos × Pos × Nat :=
  ((bfs s 100 0 [s] [s] []).map (·.1)).foldl (fun b a =>
    (bfs a 100 0 [a] [a] []).foldl (fun b x => if b.2.2 < x.2 then (a, x.1, x.2) else b) b) (s, s, 0)
where
  bfs (a : Pos) : Nat → Nat → List Pos → List Pos → List (Pos × Nat) → List (Pos × Nat)
  | 0, _, _, _, acc => acc
  | f + 1, d, seen, front, acc =>
    if front.isEmpty then acc
    else
      let nxt := front.foldl (fun (a : List Pos × List Pos) p =>
        ((see p).map (step p)).foldl (fun (a : List Pos × List Pos) q => if a.1.contains q then a else (a.1 ++ [q], a.2 ++ [q])) a) (seen, [])
      bfs a f (d + 1) nxt.1 nxt.2 (acc ++ front.map fun p => (p, d))

def nested (s : Pos) (plan : List (List Pos)) (t : Pos) (see : Pos → List Nat) : Option Nat :=
  ((plan.foldl (fun acc g => acc.flatMap fun pre => (perms 5 g).map (pre ++ ·)) [[]]).filterMap fun p =>
    ((s :: p).zip (p ++ [t])).foldl (fun a (x, y) => do let u ← a; let v ← dist x y; pure (u + v)) (some 0)).min?
where
  perms : Nat → List Pos → List (List Pos)
  | 0, _ => [[]]
  | f + 1, l => if l.isEmpty then [[]] else l.flatMap fun x => (perms f (l.erase x)).map (x :: ·)
  dist (a b : Pos) : Option Nat := distGo b 100 0 [a] [a]
  distGo (b : Pos) : Nat → Nat → List Pos → List Pos → Option Nat
  | 0, _, _, _ => none
  | f + 1, d, seen, front =>
    if front.contains b then some d
    else if front.isEmpty then none
    else
      let nxt := front.foldl (fun (a : List Pos × List Pos) p =>
        ((see p).map (step p)).foldl (fun (a : List Pos × List Pos) q => if a.1.contains q then a else (a.1 ++ [q], a.2 ++ [q])) a) (seen, [])
      distGo b f (d + 1) nxt.1 nxt.2

/-! ## Over the grow words -/

namespace W
open Amorph.StudyRef

def keyDoors (s t : Pos) (keys doors : List Pos) (see : Pos → List Nat) : Option Nat :=
  ((orders 4 keys).filterMap fun ks =>
    ((ks ++ [t]).foldl (fun (a : Option (Pos × List Pos × Nat)) x => do
      let (cur, held, n) ← a
      let closed := (List.range keys.length).filterMap fun i => if held.contains keys[i]! then none else some doors[i]!
      let d ← distTo cur x (sealCells closed see)
      pure (x, held ++ [x], n + d)) (some (s, [], 0))).map (·.2.2)).min?
where
  orders : Nat → List Pos → List (List Pos)
  | 0, _ => [[]]
  | f + 1, l => [] :: l.flatMap fun x => (orders f (l.erase x)).map (x :: ·)

def tourAny (s : Pos) (goals : List Pos) (see : Pos → List Nat) : Option Nat :=
  ((perms 5 goals).filterMap fun p => legsTotal s p see).min?
where
  perms : Nat → List Pos → List (List Pos)
  | 0, _ => [[]]
  | f + 1, l => if l.isEmpty then [[]] else l.flatMap fun x => (perms f (l.erase x)).map (x :: ·)

def countShortest (s t : Pos) (see : Pos → List Nat) : Nat :=
  let dm := (distMap s see).toArray.qsort (fun a b => a.2 < b.2) |>.toList
  let cnt := dm.foldl (fun (acc : List (Pos × Nat)) (q, d) =>
    acc ++ [(q, if d == 0 then 1 else (dm.filter fun (p, e) => e + 1 == d && adjacent p q see).foldl (fun a (p, _) => a + (acc.lookup p).getD 0) 0)]) []
  (cnt.lookup t).getD 0

def breakWalls (n : Nat) (s t : Pos) (see : Pos → List Nat) : Nat := go 100 0 (region s see)
where
  go : Nat → Nat → List Pos → Nat
  | 0, k, _ => k
  | f + 1, k, seen =>
    if seen.contains t then k
    else go f (k + 1) ((seen.flatMap fun p => p :: (([0, 1, 2, 3].map (moveBy p ·)).filter (inBounds n ·)).flatMap (region · see)).eraseDups)

def cutCells (s t : Pos) (see : Pos → List Nat) : List Pos :=
  if (distTo s t see).isNone then []
  else (region s see).filter fun x => x != s && x != t && (distTo s t (sealCells [x] see)).isNone

def patrol (s t : Pos) (route : List Pos) (see : Pos → List Nat) : Option Nat := go (route.length * 40) 0 [s]
where
  go : Nat → Nat → List Pos → Option Nat
  | 0, _, _ => none
  | f + 1, tau, cur =>
    if cur.contains t then some tau
    else if cur.isEmpty then none
    else
      let g := route[(tau + 1) % route.length]!
      go f (tau + 1) (cur.flatMap (fun p => (if p == g then [] else [p]) ++ freshNbrs p [g] see) |>.eraseDups)

def farthestPair (s : Pos) (see : Pos → List Nat) : Pos × Pos × Nat :=
  (region s see).foldl (fun b a => (distMap a see).foldl (fun b x => if b.2.2 < x.2 then (a, x.1, x.2) else b) b) (s, s, 0)

def nested (s : Pos) (plan : List (List Pos)) (t : Pos) (see : Pos → List Nat) : Option Nat :=
  ((plan.foldl (fun acc g => acc.flatMap fun pre => (perms 5 g).map (pre ++ ·)) [[]]).filterMap fun p => legsTotal s (p ++ [t]) see).min?
where
  perms : Nat → List Pos → List (List Pos)
  | 0, _ => [[]]
  | f + 1, l => if l.isEmpty then [[]] else l.flatMap fun x => (perms f (l.erase x)).map (x :: ·)

end W

/-! ## Wrong answers a model plausibly gives -/

namespace Wrong
open Amorph.StudyRef Amorph.Curriculum

/-- Ignores the doors. -/
def keyPlain (s t : Pos) (_ _ : List Pos) (see : Pos → List Nat) : Option Nat := distTo s t see
/-- Treats every door as a wall. -/
def keyWalls (s t : Pos) (_ doors : List Pos) (see : Pos → List Nat) : Option Nat := distTo s t (sealCells doors see)
/-- One too many. -/
def keyOff (s t : Pos) (ks ds : List Pos) (see : Pos → List Nat) : Option Nat := (W.keyDoors s t ks ds see).map (· + 1)

/-- Goes to the goals in the order given. -/
def tourInOrder (s : Pos) (goals : List Pos) (see : Pos → List Nat) : Option Nat := legsTotal s goals see
/-- From cur, always to the nearest goal not yet visited: where it ends and how far it went. -/
def greedy (see : Pos → List Nat) : Nat → Pos → List Pos → Nat → Option (Pos × Nat)
  | 0, cur, _, n => some (cur, n)
  | f + 1, cur, todo, n =>
    match todo.filterMap fun g => (distTo cur g see).map (g, ·) with
    | [] => if todo.isEmpty then some (cur, n) else none
    | c :: cs => let b := cs.foldl (fun b x => if x.2 < b.2 then x else b) c; greedy see f b.1 (todo.erase b.1) (n + b.2)
/-- Always to the nearest goal not yet visited. -/
def tourGreedy (s : Pos) (goals : List Pos) (see : Pos → List Nat) : Option Nat := (greedy see 5 s goals 0).map (·.2)

/-- One path is assumed. -/
def countOne (s t : Pos) (see : Pos → List Nat) : Nat := if (distTo s t see).isSome then 1 else 0
/-- Counts the cells next to t that are one step nearer, not the paths. -/
def countLast (s t : Pos) (see : Pos → List Nat) : Nat :=
  match distTo s t see with
  | none => 0
  | some d => if d == 0 then 1 else ((region s see).filter fun p => distTo s p see == some (d - 1) && adjacent p t see).length

/-- Counts the walls on a shortest way of the open maze: always none. -/
def wallsOnPath (_ : Nat) (s t : Pos) (see : Pos → List Nat) : Nat := if (distTo s t see).isSome then 0 else 1
/-- Steps in the full grid, not walls. -/
def wallsSteps (n : Nat) (s t : Pos) (_ : Pos → List Nat) : Nat := (distTo s t (fun p => [0, 1, 2, 3].filter fun d => inBounds n (moveBy p d) && (d != 2 || 0 < p.2) && (d != 3 || 0 < p.1))).getD 0

/-- Every cell of one shortest way. -/
def cutOnPath (s t : Pos) (see : Pos → List Nat) : List Pos :=
  match pathBetween s t see with
  | some p => p
  | none => []
/-- Cells whose removal disconnects, tested only against the first shortest way, and s and t kept out. -/
def cutNone (_ _ : Pos) (_ : Pos → List Nat) : List Pos := []

/-- Waits for nobody. -/
def patrolPlain (s t : Pos) (_ : List Pos) (see : Pos → List Nat) : Option Nat := distTo s t see
/-- Takes the guard to stand still where it begins. -/
def patrolStill (s t : Pos) (route : List Pos) (see : Pos → List Nat) : Option Nat := distTo s t (sealCells (route.take 1) see)

/-- The farthest cell from s, and s. -/
def pairFromS (s : Pos) (see : Pos → List Nat) : Pos × Pos × Nat :=
  (distMap s see).foldl (fun b x => if b.2.2 < x.2 then (s, x.1, x.2) else b) (s, s, 0)
/-- Two sweeps: the farthest from s, then the farthest from that. -/
def pairSweep (s : Pos) (see : Pos → List Nat) : Pos × Pos × Nat :=
  let a := (pairFromS s see).2.1
  (distMap a see).foldl (fun b x => if b.2.2 < x.2 then (a, x.1, x.2) else b) (a, a, 0)

/-- Errands in the order given, goals inside each in the order given. -/
def nestedInOrder (s : Pos) (plan : List (List Pos)) (t : Pos) (see : Pos → List Nat) : Option Nat := legsTotal s (plan.flatten ++ [t]) see
/-- Each errand nearest goal first. -/
def nestedGreedy (s : Pos) (plan : List (List Pos)) (t : Pos) (see : Pos → List Nat) : Option Nat :=
  ((plan ++ [[t]]).foldl (fun (a : Option (Pos × Nat)) g => a.bind fun (cur, n) => (greedy see 5 cur g n)) (some (s, 0))).map (·.2)
end Wrong

/-! ## Golden: each claim accepts both references and rejects what plausible wrong answers give -/

def taskNames : List String := ["keyDoors", "tourAny", "countShortest", "breakWalls", "cutCells", "patrol", "farthestPair", "nested"]

open Amorph.Frontier in
/-- Task i alone: its claim accepts both references and rejects each wrong answer. One at a time, because a claim takes seconds. -/
def verdictOf (i : Nat) (k : String) : Bool :=
  match i with
  | 0 => keyDoorsClaim keyDoors k && keyDoorsClaim W.keyDoors k && !keyDoorsClaim Wrong.keyPlain k && !keyDoorsClaim Wrong.keyWalls k && !keyDoorsClaim Wrong.keyOff k
  | 1 => tourAnyClaim tourAny k && tourAnyClaim W.tourAny k && !tourAnyClaim Wrong.tourInOrder k && !tourAnyClaim Wrong.tourGreedy k
  | 2 => countShortestClaim countShortest k && countShortestClaim W.countShortest k && !countShortestClaim Wrong.countOne k && !countShortestClaim Wrong.countLast k
  | 3 => breakWallsClaim breakWalls k && breakWallsClaim W.breakWalls k && !breakWallsClaim Wrong.wallsOnPath k && !breakWallsClaim Wrong.wallsSteps k
  | 4 => cutCellsClaim cutCells k && cutCellsClaim W.cutCells k && !cutCellsClaim Wrong.cutOnPath k && !cutCellsClaim Wrong.cutNone k
  | 5 => patrolClaim patrol k && patrolClaim W.patrol k && !patrolClaim Wrong.patrolPlain k && !patrolClaim Wrong.patrolStill k
  | 6 => farthestPairClaim farthestPair k && farthestPairClaim W.farthestPair k && !farthestPairClaim Wrong.pairFromS k && !farthestPairClaim Wrong.pairSweep k
  | _ => nestedClaim nested k && nestedClaim W.nested k && !nestedClaim Wrong.nestedInOrder k && !nestedClaim Wrong.nestedGreedy k

def verdicts (k : String) : List (String × Bool) := (List.range taskNames.length).map fun i => (taskNames[i]!, verdictOf i k)

end Amorph.FrontierRef
