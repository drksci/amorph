import Amorph.Curriculum
/-! The study tasks: twenty graded ones to grow a library on, and six held-out ones that are harder and
most naturally built from several of the twenty. Each is a Bool claim like those in Curriculum.lean: `k`
stands for the candidate's own address, so the mazes are drawn from the reply and no reply can know them.
A candidate sees a maze only through `see`. The reference implementations are not here (see StudyRef.lean,
which no arm can see). -/
namespace Amorph.Study
open Amorph.Maze Amorph.Curriculum

/-- `see` with cell x closed both ways: nothing enters it and nothing leaves it. -/
def cutAt (x : Pos) (see : See) : See := fun p => if p == x then [] else blockAt x see p

/-- The mazes' own `see`, with a cell walled off, and, where there is one, a cell on a shortest way sealed. -/
def cuts (m : Maze) : List See :=
  [look m, cutAt (pick m "cut") (look m)] ++
    (match onWay (look m) (0, 0) (goal m) (cells m) with | some x => [cutAt x (look m)] | none => [])

def sumOpt (l : List (Option Nat)) : Option Nat :=
  l.foldl (fun a x => do let u ← a; let v ← x; pure (u + v)) (some 0)

/-! ## Twenty to grow on, easy first -/

/-- 1. (moveBy p d): the cell one step from p in direction d. -/
def moveByClaim (w : Pos → Nat → Pos) (k : String) : Bool :=
  (mazes k).all fun m => (cells m).all fun p => [0, 1, 2, 3].all fun d => w p d == step p d

/-- 2. (inBounds n p): whether p lies inside an n by n maze. -/
def inBoundsClaim (w : Nat → Pos → Bool) (k : String) : Bool :=
  (mazes k).all fun m => (List.range (m.size + 3)).all fun x => (List.range (m.size + 3)).all fun y =>
    w m.size (x, y) == (decide (x < m.size) && decide (y < m.size))

/-- 3. (openCount p see): how many ways out of p are open. -/
def openCountClaim (w : Pos → See → Nat) (k : String) : Bool :=
  (mazes k).all fun m => (sees m).all fun see => (cells m).all fun p => w p see == (see p).length

/-- 4. (isDeadEnd p see): whether p has exactly one open way. -/
def isDeadEndClaim (w : Pos → See → Bool) (k : String) : Bool :=
  (mazes k ++ trees k).all fun m => (sees m).all fun see => (cells m).all fun p => w p see == ((see p).length == 1)

/-- 5. (isJunction p see): whether p has three or more open ways. -/
def isJunctionClaim (w : Pos → See → Bool) (k : String) : Bool :=
  (mazes k).all fun m => (sees m).all fun see => (cells m).all fun p => w p see == decide (3 ≤ (see p).length)

/-- 6. (adjacent p q see): whether q is one open move from p. -/
def adjacentClaim (w : Pos → Pos → See → Bool) (k : String) : Bool :=
  (mazes k).all fun m => (sees m).all fun see => (cells m).all fun p => (cells m).all fun q =>
    w p q see == (see p).any fun d => step p d == q

/-- 7. (joinPaths a b): two paths where a ends at the cell b starts at, as one path, that cell once. -/
def joinPathsClaim (w : List Pos → List Pos → List Pos) (k : String) : Bool :=
  (mazes k).all fun m =>
    let p := pick m "a"; let q := pick m "b"; let r := pick m "c"
    [([p, q], [q, r]), ([p], [p, q, r]), ([p, q, r], [r]), ([p, q], [q])].all fun (a, b) => w a b == a ++ b.tail

/-- 8. (freshNbrs p seen see): the cells one open step from p that are not in seen, in the order of see. -/
def freshNbrsClaim (w : Pos → List Pos → See → List Pos) (k : String) : Bool :=
  (mazes k).all fun m => (sees m).all fun see => (cells m).all fun p =>
    [[], (nbrs see p).take 1, (nbrs see p).take 2 ++ [p], pick m "a" :: (nbrs see p).drop 1].all fun seen =>
      w p seen see == (nbrs see p).filter fun q => !seen.contains q

/-- 9. (spread front seen see): the cells one open step from some cell of front that are not in seen,
each once, in any order. -/
def spreadClaim (w : List Pos → List Pos → See → List Pos) (k : String) : Bool :=
  (mazes k).all fun m => (sees m).all fun see =>
    [([(0, 0)], [(0, 0)]), ([(0, 0), goal m], [(0, 0), goal m]), (cells m |>.take 4, []),
     ([pick m "a", pick m "b"], [pick m "a"] ++ nbrs see (pick m "b"))].all fun (front, seen) =>
      let r := w front seen see
      let ref := (front.flatMap (nbrs see)).filter (fun q => !seen.contains q) |>.eraseDups
      r.length == ref.length && ref.all r.contains && r.eraseDups.length == r.length

/-- 10. (region s see): every cell reachable from s, s included, each once, in any order. -/
def regionClaim (w : Pos → See → List Pos) (k : String) : Bool :=
  (mazes k).all fun m => (sees m).all fun see => [(0, 0), goal m].all fun s =>
    let r := w s see
    let ref := (dists see s).map (·.1)
    r.length == ref.length && ref.all r.contains && r.eraseDups.length == r.length

/-- 11. (regionSize s see): how many cells are reachable from s, s included. -/
def regionSizeClaim (w : Pos → See → Nat) (k : String) : Bool :=
  (mazes k ++ trees k).all fun m => (cuts m).all fun see => [(0, 0), goal m].all fun s =>
    w s see == (dists see s).length

/-- 12. (distMap s see): every cell reachable from s with its distance from s, each cell once, in any order. -/
def distMapClaim (w : Pos → See → List (Pos × Nat)) (k : String) : Bool :=
  (mazes k).all fun m => (sees m).all fun see => [(0, 0), goal m].all fun s =>
    let r := w s see
    let ref := dists see s
    r.length == ref.length && ref.all r.contains && (r.map (·.1)).eraseDups.length == r.length

/-- 13. (distTo s t see): the number of steps of the shortest way from s to t, none if t cannot be reached. -/
def distToClaim (w : Pos → Pos → See → Option Nat) (k : String) : Bool :=
  (mazes k).all fun m => (sees m).all fun see => [(0, 0), goal m].all fun s =>
    (cells m).all fun t => w s t see == distRef see s t

/-- 14. (pathBetween s t see): a shortest path from s to t, s first and t last, none if t cannot be reached. -/
def pathBetweenClaim (w : Pos → Pos → See → Option (List Pos)) (k : String) : Bool :=
  (mazes k).all fun m => (sees m).all fun see =>
    ((pairs m) ++ [((0, 0), pick m "cut"), (goal m, goal m), (pick m "a", pick m "b")]).all fun (s, t) =>
      let ref := distRef see s t
      match w s t see with
      | none => ref == none
      | some p => validPath see p && p.head? == some s && p.getLast? == some t && some (p.length - 1) == ref

/-- 15. (sealCells xs see): `see` with every way into a cell of xs closed; the order of the ways is kept. -/
def sealCellsClaim (w : List Pos → See → See) (k : String) : Bool :=
  (mazes k).all fun m => (sees m).all fun see =>
    [[], [pick m "a"], [pick m "a", pick m "b", pick m "c"]].all fun xs =>
      (cells m).all fun p => w xs see p == (see p).filter fun d => !xs.contains (step p d)

/-- 16. (pathToNearest s goals see): a shortest path from s to whichever of goals is nearest, none if no goal is reachable. -/
def pathToNearestClaim (w : Pos → List Pos → See → Option (List Pos)) (k : String) : Bool :=
  (mazes k).all fun m => (sees m).all fun see =>
    [[], [pick m "cut"], [pick m "a", pick m "b", pick m "cut"], [pick m "a", pick m "b", pick m "c"], [(0, 0), pick m "a"]].all fun gs =>
      let ref := (gs.filterMap (distRef see (0, 0))).min?
      match w (0, 0) gs see with
      | none => ref == none
      | some p => validPath see p && p.head? == some (0, 0) && (p.getLast?.map gs.contains) == some true &&
          some (p.length - 1) == ref

/-- 17. (deadEndCells s see): the cells reachable from s (s included) that have exactly one open way, each once, in any order. -/
def deadEndCellsClaim (w : Pos → See → List Pos) (k : String) : Bool :=
  (mazes k ++ trees k).all fun m => (sees m).all fun see => [(0, 0), goal m].all fun s =>
    let r := w s see
    let ref := ((dists see s).filter fun (p, _) => (see p).length == 1).map (·.1)
    r.length == ref.length && ref.all r.contains && r.eraseDups.length == r.length

/-- 18. (components n see): the connected pieces of an n by n maze, each a list of its cells, every cell in exactly one. -/
def componentsClaim (w : Nat → See → List (List Pos)) (k : String) : Bool :=
  (mazes k ++ trees k).all fun m => (cuts m).all fun see =>
    let r := w m.size see
    let all := r.flatten
    all.length == m.size * m.size && (cells m).all all.contains && all.eraseDups.length == all.length &&
      r.all fun c => match c with
        | [] => false
        | h :: _ => let g := (dists see h).map (·.1); g.length == c.length && g.all c.contains

/-- 19. (legsTotal s goals see): the total number of steps of the shortest ways s to the first goal, that to the next, and so on; none if a leg cannot be walked. -/
def legsTotalClaim (w : Pos → List Pos → See → Option Nat) (k : String) : Bool :=
  (mazes k).all fun m => (sees m).all fun see =>
    [[], [pick m "a"], [pick m "a", pick m "b", pick m "c"], [pick m "a", pick m "b", pick m "cut"], [goal m, (0, 0)]].all fun gs =>
      w (0, 0) gs see == sumOpt (((0, 0) :: gs).zip gs |>.map fun (a, b) => distRef see a b)

/-- 20. (lostIfSealed s x see): how many of the cells reachable from s other than x stop being reachable once every way into x is closed. -/
def lostIfSealedClaim (w : Pos → Pos → See → Nat) (k : String) : Bool :=
  (mazes k ++ trees k).all fun m =>
    (cells m).all fun x => x == (0, 0) ||
      let see := look m
      let after := (dists (blockAt x see) (0, 0)).map (·.1)
      w (0, 0) x see == (((dists see (0, 0)).map (·.1)).filter fun p => p != x && !after.contains p).length

/-! ## Six held out -/

/-- A. (errand s goals t see): a shortest walk from s that passes through the goals in order and ends at t. -/
def errandClaim (w : Pos → List Pos → Pos → See → List Pos) (k : String) : Bool :=
  (mazes k).all fun m =>
    let see := look m
    [([], goal m), ([pick m "a"], goal m), ([pick m "a", pick m "b"], goal m), ([pick m "a", pick m "b", pick m "c"], (0, 0))].all fun (gs, t) =>
      let p := w (0, 0) gs t see
      validPath see p && p.head? == some (0, 0) && p.getLast? == some t && visits p gs &&
        some (p.length - 1) == sumOpt (((0, 0) :: gs).zip (gs ++ [t]) |>.map fun (a, b) => distRef see a b)

/-- B. (avoidSet s t xs see): a shortest path from s to t that enters no cell of xs, none if there is none. xs holds neither s nor t. -/
def avoidSetClaim (w : Pos → Pos → List Pos → See → Option (List Pos)) (k : String) : Bool :=
  (mazes k ++ trees k).all fun m =>
    let s : Pos := (0, 0); let t := goal m; let see := look m
    [[], [pick m "avoid"], [pick m "avoid", pick m "a", pick m "b"], ([onWay see s t (cells m), some (pick m "c")].filterMap id)].all fun xs0 =>
      let xs := xs0.filter fun x => x != s && x != t
      let ref := distRef (xs.foldl (fun sv x => blockAt x sv) see) s t
      match w s t xs see with
      | none => ref == none
      | some p => validPath see p && p.head? == some s && p.getLast? == some t && !(xs.any p.contains) &&
          some (p.length - 1) == ref

/-- C. (farthestCell s see): a reachable cell as far from s as any, with its distance. -/
def farthestCellClaim (w : Pos → See → Pos × Nat) (k : String) : Bool :=
  (mazes k ++ trees k).all fun m => (cuts m).all fun see => [(0, 0), goal m].all fun s =>
    let r := w s see
    r.2 == (dists see s).foldl (fun a (_, d) => max a d) 0 && distRef see s r.1 == some r.2

/-- D. (withinSteps k s see): how many cells, s included, are reachable from s in k steps or fewer. -/
def withinStepsClaim (w : Nat → Pos → See → Nat) (k : String) : Bool :=
  (mazes k ++ trees k).all fun m => (cuts m).all fun see => [(0, 0), goal m].all fun s =>
    [0, 1, 3, 7, 100].all fun n => w n s see == ((dists see s).filter fun (_, d) => d ≤ n).length

/-- E. (checkpoint s c t see): a shortest path from s to t that passes through c, none if there is none. -/
def checkpointClaim (w : Pos → Pos → Pos → See → Option (List Pos)) (k : String) : Bool :=
  (mazes k).all fun m => (sees m).all fun see =>
    (pairs m).all fun (s, t) => [pick m "via", pick m "cut"].all fun c =>
      let ref := do let a ← distRef see s c; let b ← distRef see c t; pure (a + b)
      match w s c t see with
      | none => ref == none
      | some p => validPath see p && p.head? == some s && p.getLast? == some t && p.contains c &&
          some (p.length - 1) == ref

/-- F. (sweep s see): a walk from s that goes to the nearest dead end (other than s) reachable from s, from there to the nearest one it has not been to, and so on until it has been to all of them; no wandering. -/
def sweepClaim (w : Pos → See → List Pos) (k : String) : Bool :=
  (mazes k ++ trees k).all fun m => (cuts m).all fun see => [(0, 0), goal m].all fun s =>
    let ends := ((dists see s).filter fun (p, _) => (see p).length == 1 && p != s).map (·.1)
    let p := w s see
    let order := (p.filter ends.contains).eraseDups
    let from_ := s :: order
    validPath see p && p.head? == some s && order.length == ends.length && ends.all order.contains &&
      (List.range order.length).all (fun i =>
        distRef see from_[i]! order[i]! == ((order.drop i).filterMap (distRef see from_[i]!)).min?) &&
      some (p.length - 1) == sumOpt (from_.zip order |>.map fun (a, b) => distRef see a b)

end Amorph.Study
