import Amorph.Study
/-! The frontier tasks: eight maze tasks that go past what one reply usually gets right, each a Bool claim like those
in Study.lean (`k` stands for the candidate's own address, so the mazes are drawn from the reply; a candidate sees a maze
only through `see`). They are not part of the study's twenty-six: they ask whether a small model with its own library
closes the gap to a large model (lab/frontier/run.sh). Each claim computes its truth with a search over a state space
(`explore`) or a relaxation to a fixed point, which no reference in FrontierRef.lean shares. The references are not here. -/
namespace Amorph.Frontier
open Amorph.Maze Amorph.Curriculum Amorph.Study

/-! ## What the claims use -/

/-- Breadth first rounds over any state space, with fuel: every reachable state with its distance. -/
def search {σ : Type} [BEq σ] (nxt : σ → List σ) : Nat → Nat → List σ → List σ → List (σ × Nat) → List (σ × Nat)
  | 0, _, _, _, acc => acc
  | fuel + 1, d, seen, front, acc =>
    if front.isEmpty then acc
    else
      let acc := acc ++ front.map fun p => (p, d)
      let next := front.foldl (fun (a : List σ × List σ) p =>
        (nxt p).foldl (fun (a : List σ × List σ) q => if a.1.contains q then a else (q :: a.1, q :: a.2)) a) (seen, [])
      search nxt fuel (d + 1) next.1 next.2 acc

def explore {σ : Type} [BEq σ] (nxt : σ → List σ) (s : σ) : List (σ × Nat) := search nxt 3000 0 [s] [s] []

/-- The fewest steps to a state that satisfies ok. -/
def fewest {σ : Type} (l : List (σ × Nat)) (ok : σ → Bool) : Option Nat := (l.find? fun x => ok x.1).map (·.2)

/-- Bit i of m set. -/
def has (m i : Nat) : Bool := (m / 2 ^ i) % 2 == 1

/-- m with the bit of every index of l holding q set. -/
def mark (l : List Pos) (q : Pos) (m : Nat) : Nat :=
  (List.range l.length).foldl (fun m i => if l[i]! == q then m ||| (1 <<< i) else m) m

/-- Every move of the maze n by n: nothing is closed. -/
def full (n : Nat) : See := fun p =>
  [0, 1, 2, 3].filter fun d => (d != 2 || 0 < p.2) && (d != 3 || 0 < p.1) && (step p d).1 < n && (step p d).2 < n

/-- `look m` with about a third of its ways shut, each from both sides: a maze in pieces. -/
def thick (m : Maze) : See := fun p =>
  (look m p).filter fun d =>
    let q := step p d
    let (a, b) := if p.1 < q.1 || (p.1 == q.1 && p.2 < q.2) then (p, q) else (q, p)
    fnv (m.seed ++ "|" ++ toString a ++ toString b) % 3 != 0

/-- The cells on some shortest way from s to t, other than s and t. -/
def wayCells (see : See) (s t : Pos) (cs : List Pos) : List Pos :=
  cs.filter fun c => c != s && c != t && (do let a ← distRef see s c; let b ← distRef see c t; pure (a + b)) == distRef see s t

/-- A path found by walking down the distances to b. -/
def walkTo (see : See) (b : Pos) : Nat → Pos → List Pos
  | 0, p => [p]
  | f + 1, p =>
    if p == b then [p]
    else match distRef see p b with
      | some (d + 1) =>
        match (nbrs see p).find? fun q => distRef see q b == some d with
        | some q => p :: walkTo see b f q
        | none => [p]
      | _ => [p]

/-- A guard's round: from a to b and back, as a cycle. -/
def patrolRoute (see : See) (a b : Pos) : List Pos :=
  let p := walkTo see b 60 a
  p ++ (p.reverse.drop 1).dropLast

/-- Drop from groups the cells already used (and s, t), then the groups left empty. -/
def tidy (s t : Pos) (plan : List (List Pos)) : List (List Pos) :=
  (plan.foldl (fun (a : List Pos × List (List Pos)) g =>
    let g := (g.filter fun c => c != s && c != t && !a.1.contains c).eraseDups
    (a.1 ++ g, a.2 ++ [g])) ([], [])).2.filter fun g => !g.isEmpty

/-! ## 1. keyDoors -/

def keyNext (see : See) (keys doors : List Pos) (st : Pos × Nat) : List (Pos × Nat) :=
  (nbrs see st.1).filterMap fun q =>
    if (List.range doors.length).any (fun i => doors[i]! == q && !has st.2 i) then none else some (q, mark keys q st.2)

def keyTruth (see : See) (s t : Pos) (keys doors : List Pos) : Option Nat :=
  fewest (explore (keyNext see keys doors) (s, 0)) fun st => st.1 == t

/-- Pairs (key, door) kept while every cell is its own and none is s or t. -/
def keyPairs (s t : Pos) (ps : List (Pos × Pos)) : List Pos × List Pos :=
  let r := ps.foldl (fun (a : List Pos × List (Pos × Pos)) (k, d) =>
    if k == d || a.1.contains k || a.1.contains d || k == s || k == t || d == s || d == t then a
    else (k :: d :: a.1, a.2 ++ [(k, d)])) ([], [])
  (r.2.map (·.1), r.2.map (·.2))

/-- Key and door sets for a maze: doors on shortest ways, keys off to the side. -/
def keyCases (m : Maze) : List (List Pos × List Pos) :=
  let ways := wayCells (look m) (0, 0) (goal m) (cells m)
  let d1 := ways[ways.length / 2]?.getD (pick m "d1")
  let d2 := ways[ways.length / 3]?.getD (pick m "d2")
  [[(pick m "k1", d1)], [(pick m "k1", d1), (pick m "k2", d2)],
   [(pick m "k1", d1), (pick m "k2", d2), (pick m "k3", pick m "d3")]].map fun ps => keyPairs (0, 0) (goal m) ps

/-- 1. (keyDoors s t keys doors see): the fewest steps from s to t when key i opens door i: a door's cell can be entered only once its key's cell has been stepped on; none if t cannot be reached. -/
def keyDoorsClaim (w : Pos → Pos → List Pos → List Pos → See → Option Nat) (k : String) : Bool :=
  (mazes k).all (fun m => (sees m).all fun see => (keyCases m).all fun (ks, ds) =>
      [((0, 0), goal m), (goal m, (0, 0))].all fun (s, t) => w s t ks ds see == keyTruth see s t ks ds) &&
  (trees k).all fun m => (keyCases m).drop 1 |>.take 1 |>.all fun (ks, ds) =>
      w (0, 0) (goal m) ks ds (look m) == keyTruth (look m) (0, 0) (goal m) ks ds

/-! ## 2. tourAny -/

def tourNext (see : See) (gs : List Pos) (st : Pos × Nat) : List (Pos × Nat) :=
  (nbrs see st.1).map fun q => (q, mark gs q st.2)

def tourTruth (see : See) (s : Pos) (gs : List Pos) : Option Nat :=
  fewest (explore (tourNext see gs) (s, mark gs s 0)) fun st => st.2 == 2 ^ gs.length - 1

/-- Mazes of two draws, for the claims whose wrong answers can agree with the right one on a few. -/
def twice (f : String → List Maze) (k : String) : List Maze := f k ++ f (k ++ "+")

/-- Sets of goals for a maze. -/
def tourSets (m : Maze) : List (List Pos) :=
  let ps := fun (l : List String) => l.map (pick m)
  [[], ps ["a"], ps ["a", "b"], ps ["a", "b", "c"], ps ["a", "b", "c", "d"], (0, 0) :: ps ["a", "b"], [pick m "a", pick m "a", goal m],
   [pick m "c", pick m "b", pick m "cut"], ps ["e", "f", "g", "h"], ps ["i", "j", "k", "l"], ps ["m", "n", "o", "p"], goal m :: ps ["e", "b", "h"],
   ps ["q", "r", "s", "t"], ps ["u", "v", "w", "x"]]

/-- 2. (tourAny s goals see): the fewest steps of a walk from s that visits every one of the goals, in any order (at most four of them); none if some goal cannot be reached. -/
def tourAnyClaim (w : Pos → List Pos → See → Option Nat) (k : String) : Bool :=
  (twice mazes k).all (fun m => (sees m).all fun see => (tourSets m).all fun gs => w (0, 0) gs see == tourTruth see (0, 0) gs) &&
  (twice trees k).all fun m => (tourSets m).all fun gs => w (0, 0) gs (look m) == tourTruth (look m) (0, 0) gs

/-! ## 3. countShortest -/

/-- The shortest ways from p to t counted by walking down the distances to t. -/
def countFrom (see : See) (dt : List (Pos × Nat)) (t : Pos) : Nat → Pos → Nat
  | 0, _ => 0
  | f + 1, p =>
    if p == t then 1
    else match dt.lookup p with
      | none => 0
      | some d => if d == 0 then 0 else (nbrs see p).foldl (fun a q => if dt.lookup q == some (d - 1) then a + countFrom see dt t f q else a) 0

def countTruth (cs : List Pos) (see : See) (s t : Pos) : Nat :=
  if (distRef see s t).isNone then 0 else countFrom see (cs.filterMap fun c => (distRef see c t).map (c, ·)) t 80 s

/-- 3. (countShortest s t see): how many different shortest paths there are from s to t (0 if t cannot be reached; 1 if s is t). -/
def countShortestClaim (w : Pos → Pos → See → Nat) (k : String) : Bool :=
  (mazes k).all fun m =>
    (sees m).all (fun see => (pairs m ++ [((0, 0), (0, 0)), (pick m "a", pick m "b")]).all fun (s, t) => w s t see == countTruth (cells m) see s t) &&
    [((0, 0), (m.size - 1, m.size - 1)), ((0, m.size - 1), (m.size - 1, 0)), ((1, 0), (m.size - 2, m.size - 1))].all fun (s, t) =>
      w s t (full m.size) == countTruth (cells m) (full m.size) s t

/-! ## 4. breakWalls -/

def wallCost (see : See) (p q : Pos) : Nat := if (nbrs see p).contains q then 0 else 1

/-- The fewest walls on the way s to t: relax every cell from its four neighbours until nothing changes. -/
def wallTruth (n : Nat) (see : See) (s t : Pos) : Nat :=
  let cs := (List.range n).flatMap fun x => (List.range n).map fun y => (x, y)
  let init := cs.map fun c => (c, if c == s then 0 else 1000)
  let relax (cur : List (Pos × Nat)) := cs.map fun c =>
    (c, ([0, 1, 2, 3].map fun d => let q := step c d; (cur.lookup q).getD 1000 + wallCost see q c).foldl min ((cur.lookup c).getD 1000))
  (((List.range (n * n)).foldl (fun cur _ => relax cur) init).lookup t).getD 1000

/-- 4. (breakWalls n s t see): in a maze n by n, the fewest walls to break to get from s to t. Moving from a cell to a neighbour inside the maze that is not one of its open ways breaks one wall; moving along an open way breaks none. -/
def breakWallsClaim (w : Nat → Pos → Pos → See → Nat) (k : String) : Bool :=
  (mazes k ++ trees k).all fun m => [look m, thick m, blockAt (pick m "cut") (thick m)].all fun see =>
    (pairs m ++ [((0, 0), (0, 0)), (pick m "a", pick m "b")]).all fun (s, t) => w m.size s t see == wallTruth m.size see s t

/-! ## 5. cutCells -/

def cutTruth (cs : List Pos) (see : See) (s t : Pos) : List Pos :=
  if (distRef see s t).isNone then []
  else cs.filter fun x => x != s && x != t && (distRef (cutAt x see) s t).isNone

/-- 5. (cutCells s t see): the cells, other than s and t, that every way from s to t goes through, each once, in any order; none at all if t cannot be reached from s. -/
def cutCellsClaim (w : Pos → Pos → See → List Pos) (k : String) : Bool :=
  (mazes k ++ trees k).all fun m => (sees m).all fun see =>
    (pairs m).all fun (s, t) =>
      let r := w s t see
      let ref := cutTruth (cells m) see s t
      r.length == ref.length && ref.all r.contains && r.eraseDups.length == r.length

/-! ## 6. patrol -/

def patrolNext (see : See) (route : List Pos) (st : Pos × Nat) : List (Pos × Nat) :=
  let tau := (st.2 + 1) % route.length
  (st.1 :: nbrs see st.1).filterMap fun q => if q == route[tau]! then none else some (q, tau)

def patrolTruth (see : See) (s t : Pos) (route : List Pos) : Option Nat :=
  fewest (explore (patrolNext see route) (s, 0)) fun st => st.1 == t

/-- Guards for a maze: one that never moves, and two that go to and fro. -/
def patrolRoutes (m : Maze) : List (List Pos) :=
  let see := look m
  [[(wayCells see (0, 0) (goal m) (cells m)).head?.getD (pick m "g")], patrolRoute see (pick m "pa") (pick m "pb"),
   patrolRoute see (pick m "pc") (goal m), patrolRoute see (pick m "pd") (0, 0)].filter fun r => r.head? != some (0, 0)

/-- 6. (patrol s t route see): the fewest minutes to get from s to t past a guard, none if it cannot be done. A guard is on the first cell of route at minute 0, on the next cell of the list at minute 1, and so on, round and back to the first; you start on s at minute 0 (the guard is never there) and each minute either stay or take one open step; at the end of every minute you must not be on the guard's cell (passing it between minutes is allowed). -/
def patrolClaim (w : Pos → Pos → List Pos → See → Option Nat) (k : String) : Bool :=
  (mazes k ++ trees k).all fun m => (patrolRoutes m).all fun route =>
    [((0, 0), goal m), (goal m, (0, 0))].all fun (s, t) => route.head? == some s || w s t route (look m) == patrolTruth (look m) s t route

/-! ## 7. farthestPair -/

/-- 7. (farthestPair s see): two cells a and b reachable from s whose shortest way from a to b is as long as that between any two cells reachable from s, and its length: (a, b, steps). -/
def farthestPairClaim (w : Pos → See → Pos × Pos × Nat) (k : String) : Bool :=
  (twice mazes k ++ twice trees k).all fun m => (cuts m).all fun see => [(0, 0), goal m].all fun s =>
    let reg := (dists see s).map (·.1)
    let best := reg.foldl (fun b a => (dists see a).foldl (fun b x => max b x.2) b) 0
    let r := w s see
    r.2.2 == best && reg.contains r.1 && reg.contains r.2.1 && distRef see r.1 r.2.1 == some r.2.2

/-! ## 8. nested -/

def nestNext (see : See) (plan : List (List Pos)) (st : Pos × Nat × Nat) : List (Pos × Nat × Nat) :=
  (nbrs see st.1).map fun q =>
    match plan[st.2.1]? with
    | none => (q, st.2.1, 0)
    | some gs =>
      let m := mark gs q st.2.2
      if m == 2 ^ gs.length - 1 then (q, st.2.1 + 1, 0) else (q, st.2.1, m)

def nestTruth (see : See) (s t : Pos) (plan : List (List Pos)) : Option Nat :=
  fewest (explore (nestNext see plan) (s, 0, 0)) fun st => st.1 == t && st.2.1 == plan.length

def nestPlans (m : Maze) : List (List (List Pos)) :=
  let a := pick m "a"; let b := pick m "b"; let c := pick m "c"; let d := pick m "d"
  [[], [[a]], [[a, b], [c]], [[a], [b, c]], [[a, b], [c, d]], [[a, b, c]], [[pick m "cut"], [a, b]],
   [[pick m "e", pick m "f"], [pick m "g", pick m "h"]], [[pick m "i"], [pick m "j", pick m "k"], [pick m "l"]], [[pick m "m", pick m "n", pick m "o"], [pick m "p"]]].map (tidy (0, 0) (goal m))

/-- 8. (nested s plan t see): the fewest steps of a walk from s to t that does the errands of plan one after another: plan is a list of errands, each a list of cells (never s or t, never in two errands) that must all be visited, in any order, before the walk begins on the next errand; none if it cannot be done. -/
def nestedClaim (w : Pos → List (List Pos) → Pos → See → Option Nat) (k : String) : Bool :=
  (twice mazes k).all fun m => (sees m).all fun see => (nestPlans m).all fun plan =>
    w (0, 0) plan (goal m) see == nestTruth see (0, 0) (goal m) plan

end Amorph.Frontier
