-- 15 bde78d9f3f664e19b4bfe0f838b114a881a67a31
namespace Amorph.Words
open Amorph.Maze Amorph.Tasks
def farthestCell : Amorph.Maze.Pos → (Amorph.Maze.Pos → List Nat) → Amorph.Maze.Pos × Nat :=
  fun s see => go see 40 [s] [s] 0 (s, 0)
  where
    go (see : Amorph.Maze.Pos → List Nat) : Nat → List Amorph.Maze.Pos → List Amorph.Maze.Pos → Nat → Amorph.Maze.Pos × Nat → Amorph.Maze.Pos × Nat
    | 0, _, _, _, b => b
    | k+1, f, sn, d, b => match spread f sn see with
      | [] => b
      | c :: cs => go see k (c :: cs) ((c :: cs) ++ sn) (d+1) (c, d+1)
end Amorph.Words
