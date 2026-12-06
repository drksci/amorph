-- 17 504337ec5c148b2508398dc0e666257dd4d586ad
namespace Amorph.Words
open Amorph.Maze Amorph.Tasks
def components : Nat → (Amorph.Maze.Pos → List Nat) → List (List Amorph.Maze.Pos) :=
  fun n see => sweep see n (cells n) []
  where
    mv (p : Nat × Nat) (d : Nat) : Nat × Nat :=
      match d with
      | 0 => (p.1, p.2 + 1)
      | 1 => (p.1 + 1, p.2)
      | 2 => (p.1, p.2 - 1)
      | _ => (p.1 - 1, p.2)
    cells (n : Nat) : List (Nat × Nat) :=
      (List.range n).flatMap (fun x => (List.range n).map (fun y => (x, y)))
    nbrs (see : Nat × Nat → List Nat) (n : Nat) (p : Nat × Nat) : List (Nat × Nat) :=
      (see p).filterMap (fun d =>
        let q := mv p d
        if q.1 < n ∧ q.2 < n then some q else none)
    flood (see : Nat × Nat → List Nat) (n : Nat) : Nat → List (Nat × Nat) → List (Nat × Nat) → List (Nat × Nat)
      | 0, _, seen => seen
      | _ + 1, [], seen => seen
      | f + 1, p :: ps, seen =>
        if seen.contains p then flood see n f ps seen
        else flood see n f (ps ++ nbrs see n p) (p :: seen)
    sweep (see : Nat × Nat → List Nat) (n : Nat) : List (Nat × Nat) → List (Nat × Nat) → List (List (Nat × Nat))
      | [], _ => []
      | p :: ps, seen =>
        if seen.contains p then sweep see n ps seen
        else
          let c := flood see n (4 * n * n + 4) [p] []
          c :: sweep see n ps (c ++ seen)
end Amorph.Words
