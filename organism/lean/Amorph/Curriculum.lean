import Amorph.Maze
/-! A curriculum of twelve related maze tasks, each a Bool claim like those in Tasks.lean. `k` stands for
the candidate's own address, so the mazes are held out. A candidate sees a maze only through `see`
(the open ways out of a cell: 0 north, 1 east, 2 south, 3 west), never the maze itself. Some claims hand
the candidate a `see` with one cell walled off, so that not everything is reachable. The reference
implementations are here, in namespace Amorph.Curriculum, which a candidate does not open. -/
namespace Amorph.Curriculum
open Amorph.Maze

abbrev See := Pos → List Nat

/-! ## Reference -/

/-- The cells one step away, in the order of `see`. -/
def nbrs (see : See) (p : Pos) : List Pos := (see p).map (step p)

/-- Breadth first rounds, with fuel: every reachable cell with its distance from the start. -/
def rounds (see : See) : Nat → Nat → List Pos → List Pos → List (Pos × Nat) → List (Pos × Nat)
  | 0, _, _, _, acc => acc
  | fuel + 1, d, seen, front, acc =>
    if front.isEmpty then acc
    else
      let acc := acc ++ front.map (fun p => (p, d))
      let next := front.foldl (fun (a : List Pos × List Pos) p =>
        (nbrs see p).foldl (fun (a : List Pos × List Pos) q =>
          if a.1.contains q then a else (q :: a.1, q :: a.2)) a) (seen, [])
      rounds see fuel (d + 1) next.1 next.2 acc

def dists (see : See) (s : Pos) : List (Pos × Nat) := rounds see 100 0 [s] [s] []

def distRef (see : See) (s t : Pos) : Option Nat := (dists see s).lookup t

/-- `see` with every way into x closed. -/
def blockAt (x : Pos) (see : See) : See := fun p => (see p).filter fun d => step p d != x

/-- Whether each step of p is one open move. -/
def validPath (see : See) (p : List Pos) : Bool :=
  !p.isEmpty && (p.zip p.tail).all fun (a, b) => (see a).any fun d => step a d == b

/-- Whether the goals are met in order along p (a cell may serve two goals in a row). -/
def visits (p : List Pos) (gs : List Pos) : Bool :=
  (gs.foldl (fun (a : Option (List Pos)) g =>
    a.bind fun r => let r' := r.dropWhile (· != g); if r'.isEmpty then none else some r') (some p)).isSome

/-! ## Held-out mazes -/

def sizeFor (seed : String) : Nat := 4 + fnv seed % 3

/-- Three braids of 4 to 6 cells a side. -/
def mazes (k : String) : List Maze :=
  [0, 1, 2].map fun i => let seed := k ++ toString i; { seed, size := sizeFor seed, loops := true }

/-- The same three, but perfect (no loops). -/
def trees (k : String) : List Maze := (mazes k).map fun m => { m with loops := false }

def cells (m : Maze) : List Pos :=
  (List.range m.size).flatMap fun x => (List.range m.size).map fun y => (x, y)

/-- A cell picked by a label, never the start. -/
def pick (m : Maze) (label : String) : Pos :=
  let cs := cells m
  cs[1 + fnv (label ++ m.seed) % (cs.length - 1)]!

/-- The maze's own `see`, and the same with a cell walled off. -/
def sees (m : Maze) : List See := [look m, blockAt (pick m "cut") (look m)]

/-- Pairs of cells to go between. -/
def pairs (m : Maze) : List (Pos × Pos) :=
  [((0, 0), goal m), (goal m, (0, 0)), ((m.size - 1, 0), (0, m.size - 1))]

/-! ## The twelve claims -/

/-- 1. (neighbours p see): the cells one step from p, in the order of see. -/
def neighboursClaim (w : Pos → See → List Pos) (k : String) : Bool :=
  (mazes k).all fun m => (cells m).all fun p => w p (look m) == nbrs (look m) p

/-- 2. (reachable s see): every cell reachable from s, s included, once each, in any order. -/
def reachableClaim (w : Pos → See → List Pos) (k : String) : Bool :=
  (mazes k).all fun m => (sees m).all fun see => [(0, 0), goal m].all fun s =>
    let r := w s see
    let ref := (dists see s).map (·.1)
    r.length == ref.length && ref.all r.contains && r.eraseDups.length == r.length

/-- 3. (dist s t see): the number of steps of the shortest way from s to t, none if t is unreachable. -/
def distClaim (w : Pos → Pos → See → Option Nat) (k : String) : Bool :=
  (mazes k).all fun m => (sees m).all fun see => [(0, 0), goal m].all fun s =>
    (cells m).all fun t => w s t see == distRef see s t

/-- 4. (shortest s t see): a shortest path, the cells passed through, s first and t last. -/
def shortestClaim (w : Pos → Pos → See → List Pos) (k : String) : Bool :=
  (mazes k).all fun m => (pairs m).all fun (s, t) =>
    let p := w s t (look m)
    validPath (look m) p && p.head? == some s && p.getLast? == some t &&
      some (p.length - 1) == distRef (look m) s t

/-- 5. (hops s t see): the number of steps of the shortest path. -/
def hopsClaim (w : Pos → Pos → See → Nat) (k : String) : Bool :=
  (mazes k).all fun m => (pairs m).all fun (s, t) => some (w s t (look m)) == distRef (look m) s t

/-- 6. (deadEnds s see): how many of the cells reachable from s (s included) have exactly one open way. -/
def deadEndsClaim (w : Pos → See → Nat) (k : String) : Bool :=
  (mazes k ++ trees k).all fun m => (sees m).all fun see => [(0, 0), goal m].all fun s =>
    w s see == ((dists see s).filter fun (p, _) => (see p).length == 1).length

/-- 7. (via s v t see): a shortest path from s to t that passes through v. -/
def viaClaim (w : Pos → Pos → Pos → See → List Pos) (k : String) : Bool :=
  (mazes k).all fun m => (pairs m).all fun (s, t) =>
    let v := pick m "via"
    let p := w s v t (look m)
    validPath (look m) p && p.head? == some s && p.getLast? == some t && p.contains v &&
      some (p.length - 1) == (do let a ← distRef (look m) s v; let b ← distRef (look m) v t; pure (a + b))

/-- 8. (far2 s see): the distance of the cell farthest from s among those reachable. -/
def far2Claim (w : Pos → See → Nat) (k : String) : Bool :=
  (mazes k ++ trees k).all fun m => (sees m).all fun see => [(0, 0), goal m].all fun s =>
    w s see == (dists see s).foldl (fun a (_, d) => max a d) 0

/-- 9. (nearest s goals see): the fewest steps from s to any of the goals, none if no goal is reachable. -/
def nearestClaim (w : Pos → List Pos → See → Option Nat) (k : String) : Bool :=
  (mazes k).all fun m => (sees m).all fun see =>
    [[], [pick m "cut"], [pick m "a", pick m "b", pick m "cut"], [pick m "a", pick m "b", pick m "c"]].all fun gs =>
      w (0, 0) gs see == (gs.filterMap (distRef see (0, 0))).min?

/-- The cell to avoid: the first one, other than s and t, on a shortest way from s to t. -/
def onWay (see : See) (s t : Pos) (cs : List Pos) : Option Pos :=
  cs.find? fun c => c != s && c != t && (do let a ← distRef see s c; let b ← distRef see c t; pure (a + b)) == distRef see s t

/-- 10. (avoid s t x see): a shortest path from s to t that never enters x, none if there is none. -/
def avoidClaim (w : Pos → Pos → Pos → See → Option (List Pos)) (k : String) : Bool :=
  (mazes k ++ trees k).all fun m =>
    let s : Pos := (0, 0); let t := goal m; let see := look m
    ([onWay see s t (cells m), some (pick m "avoid")].filterMap id).filter (fun x => x != s && x != t) |>.all fun x =>
      let ref := distRef (blockAt x see) s t
      match w s t x see with
      | none => ref == none
      | some p => validPath see p && p.head? == some s && p.getLast? == some t && !p.contains x &&
          some (p.length - 1) == ref

/-- 11. (allReach n s see): whether every cell of an n by n maze is reachable from s. -/
def allReachClaim (w : Nat → Pos → See → Bool) (k : String) : Bool :=
  (mazes k).all fun m => (sees m).all fun see => [(0, 0), goal m].all fun s =>
    w m.size s see == ((dists see s).length == m.size * m.size)

/-- 12. (tour s goals see): a shortest walk from s that visits the goals in order. -/
def tourClaim (w : Pos → List Pos → See → List Pos) (k : String) : Bool :=
  (mazes k).all fun m =>
    let see := look m
    let gs := [pick m "a", pick m "b", pick m "c"]
    let p := w (0, 0) gs see
    let legs := ((0, 0) :: gs).zip gs |>.map fun (a, b) => distRef see a b
    validPath see p && p.head? == some (0, 0) && visits p gs &&
      some (p.length - 1) == legs.foldl (fun a l => do let x ← a; let y ← l; pure (x + y)) (some 0)

end Amorph.Curriculum
