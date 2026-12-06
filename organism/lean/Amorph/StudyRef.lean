import Amorph.Study
/-! Reference implementations for the study tasks, and the golden verdicts. Not imported by Amorph.lean, so no
arm of the study can see them. The twenty grow references use only the maze primitives (`step`, and `see` as a
function); each held-out reference is written by calling grow references. All are total: a search counts down
a fuel Nat. The size of each is measured by the study harness's report, not here. -/
namespace Amorph.StudyRef
open Amorph.Maze

/-! ## Grow -/

def moveBy (p : Pos) (d : Nat) : Pos := step p d

def inBounds (n : Nat) (p : Pos) : Bool := p.1 < n && p.2 < n

def openCount (p : Pos) (see : Pos → List Nat) : Nat := (see p).length

def isDeadEnd (p : Pos) (see : Pos → List Nat) : Bool := (see p).length == 1

def isJunction (p : Pos) (see : Pos → List Nat) : Bool := 3 ≤ (see p).length

def adjacent (p q : Pos) (see : Pos → List Nat) : Bool := (see p).any fun d => step p d == q

def joinPaths (a b : List Pos) : List Pos := a ++ b.tail

def freshNbrs (p : Pos) (seen : List Pos) (see : Pos → List Nat) : List Pos :=
  ((see p).map (step p)).filter fun q => !seen.contains q

def spread (front seen : List Pos) (see : Pos → List Nat) : List Pos :=
  front.foldl (fun acc p => (freshNbrs p seen see).foldl (fun acc q => if acc.contains q then acc else acc ++ [q]) acc) []

def distMap (s : Pos) (see : Pos → List Nat) : List (Pos × Nat) := go 100 0 [s] [s] []
where
  go : Nat → Nat → List Pos → List Pos → List (Pos × Nat) → List (Pos × Nat)
  | 0, _, _, _, acc => acc
  | f + 1, d, seen, front, acc =>
    if front.isEmpty then acc
    else let nxt := spread front seen see
      go f (d + 1) (seen ++ nxt) nxt (acc ++ front.map fun p => (p, d))

def region (s : Pos) (see : Pos → List Nat) : List Pos := (distMap s see).map (·.1)

def regionSize (s : Pos) (see : Pos → List Nat) : Nat := (region s see).length

def distTo (s t : Pos) (see : Pos → List Nat) : Option Nat := (distMap s see).lookup t

def pathBetween (s t : Pos) (see : Pos → List Nat) : Option (List Pos) := go 100 [s] [[s]]
where
  go : Nat → List Pos → List (List Pos) → Option (List Pos)
  | 0, _, _ => none
  | f + 1, seen, front =>
    match front.find? fun p => p.head? == some t with
    | some p => some p.reverse
    | none =>
      if front.isEmpty then none
      else
        let nxt := front.foldl (fun (a : List Pos × List (List Pos)) p =>
          match p with
          | [] => a
          | c :: _ => (freshNbrs c a.1 see).foldl (fun a q => (a.1 ++ [q], a.2 ++ [q :: p])) a) (seen, [])
        go f nxt.1 nxt.2

def sealCells (xs : List Pos) (see : Pos → List Nat) : Pos → List Nat :=
  fun p => (see p).filter fun d => !xs.contains (step p d)

def pathToNearest (s : Pos) (goals : List Pos) (see : Pos → List Nat) : Option (List Pos) :=
  match goals.filterMap fun g => (distTo s g see).map (g, ·) with
  | [] => none
  | c :: cs => pathBetween s (cs.foldl (fun b x => if x.2 < b.2 then x else b) c).1 see

def deadEndCells (s : Pos) (see : Pos → List Nat) : List Pos := (region s see).filter fun p => isDeadEnd p see

def components (n : Nat) (see : Pos → List Nat) : List (List Pos) :=
  go (n * n) ((List.range n).flatMap fun x => (List.range n).map fun y => (x, y))
where
  go : Nat → List Pos → List (List Pos)
  | 0, _ => []
  | _, [] => []
  | f + 1, c :: cs => let r := region c see; r :: go f (cs.filter fun q => !r.contains q)

def legsTotal (s : Pos) (goals : List Pos) (see : Pos → List Nat) : Option Nat :=
  ((s :: goals).zip goals).foldl (fun a (p, q) => do let u ← a; let v ← distTo p q see; pure (u + v)) (some 0)

def lostIfSealed (s x : Pos) (see : Pos → List Nat) : Nat :=
  let after := region s (sealCells [x] see)
  ((region s see).filter fun p => p != x && !after.contains p).length

/-! ## Held out -/

def errand (s : Pos) (goals : List Pos) (t : Pos) (see : Pos → List Nat) : List Pos :=
  ((s :: goals).zip (goals ++ [t])).foldl (fun acc (a, b) =>
    match pathBetween a b see with
    | some p => joinPaths acc p
    | none => acc) [s]

def avoidSet (s t : Pos) (xs : List Pos) (see : Pos → List Nat) : Option (List Pos) :=
  pathBetween s t (sealCells xs see)

def farthestCell (s : Pos) (see : Pos → List Nat) : Pos × Nat :=
  (distMap s see).foldl (fun b x => if b.2 < x.2 then x else b) (s, 0)

def withinSteps (k : Nat) (s : Pos) (see : Pos → List Nat) : Nat :=
  ((distMap s see).filter fun (_, d) => d ≤ k).length

def checkpoint (s c t : Pos) (see : Pos → List Nat) : Option (List Pos) :=
  do let a ← pathBetween s c see; let b ← pathBetween c t see; pure (joinPaths a b)

def sweep (s : Pos) (see : Pos → List Nat) : List Pos :=
  go (regionSize s see) s [s] ((deadEndCells s see).filter (· != s))
where
  go : Nat → Pos → List Pos → List Pos → List Pos
  | 0, _, acc, _ => acc
  | f + 1, cur, acc, todo =>
    match pathToNearest cur todo see with
    | none => acc
    | some p => let e := p.getLast!; go f e (joinPaths acc p) (todo.filter (· != e))

/-! ## Golden: each claim accepts its reference and rejects every trivial wrong answer given for it -/

open Amorph.Study in
def verdicts (k : String) : List (String × Bool) :=
  [("moveBy", moveByClaim moveBy k && !moveByClaim (fun p _ => p) k),
   ("inBounds", inBoundsClaim inBounds k && !inBoundsClaim (fun _ _ => true) k && !inBoundsClaim (fun _ _ => false) k),
   ("openCount", openCountClaim openCount k && !openCountClaim (fun _ _ => 0) k),
   ("isDeadEnd", isDeadEndClaim isDeadEnd k && !isDeadEndClaim (fun _ _ => true) k && !isDeadEndClaim (fun _ _ => false) k),
   ("isJunction", isJunctionClaim isJunction k && !isJunctionClaim (fun _ _ => true) k && !isJunctionClaim (fun _ _ => false) k),
   ("adjacent", adjacentClaim adjacent k && !adjacentClaim (fun _ _ _ => true) k && !adjacentClaim (fun _ _ _ => false) k),
   ("joinPaths", joinPathsClaim joinPaths k && !joinPathsClaim (fun a b => a ++ b) k),
   ("freshNbrs", freshNbrsClaim freshNbrs k && !freshNbrsClaim (fun p _ see => (see p).map (step p)) k),
   ("spread", spreadClaim spread k && !spreadClaim (fun _ _ _ => []) k),
   ("region", regionClaim region k && !regionClaim (fun s _ => [s]) k),
   ("regionSize", regionSizeClaim regionSize k && !regionSizeClaim (fun _ _ => 1) k),
   ("distMap", distMapClaim distMap k && !distMapClaim (fun s _ => [(s, 0)]) k),
   ("distTo", distToClaim distTo k && !distToClaim (fun _ _ _ => some 0) k),
   ("pathBetween", pathBetweenClaim pathBetween k && !pathBetweenClaim (fun s t _ => some [s, t]) k),
   ("sealCells", sealCellsClaim sealCells k && !sealCellsClaim (fun _ see => see) k),
   ("pathToNearest", pathToNearestClaim pathToNearest k && !pathToNearestClaim (fun s _ _ => some [s]) k),
   ("deadEndCells", deadEndCellsClaim deadEndCells k && !deadEndCellsClaim (fun _ _ => []) k),
   ("components", componentsClaim components k && !componentsClaim (fun n _ => [(List.range n).flatMap fun x => (List.range n).map fun y => (x, y)]) k),
   ("legsTotal", legsTotalClaim legsTotal k && !legsTotalClaim (fun _ _ _ => some 0) k),
   ("lostIfSealed", lostIfSealedClaim lostIfSealed k && !lostIfSealedClaim (fun _ _ _ => 0) k),
   ("errand", errandClaim errand k && !errandClaim (fun s _ t _ => [s, t]) k),
   ("avoidSet", avoidSetClaim avoidSet k && !avoidSetClaim (fun s t _ _ => some [s, t]) k),
   ("farthestCell", farthestCellClaim farthestCell k && !farthestCellClaim (fun s _ => (s, 0)) k),
   ("withinSteps", withinStepsClaim withinSteps k && !withinStepsClaim (fun _ _ _ => 1) k),
   ("checkpoint", checkpointClaim checkpoint k && !checkpointClaim (fun s c t _ => some [s, c, t]) k),
   ("sweep", sweepClaim sweep k && !sweepClaim (fun s _ => [s]) k)]

end Amorph.StudyRef
