-- 7 b3a9d8df0914ba5afbffb0f123cc23ed728df24a
namespace Amorph.Words
open Amorph.Maze Amorph.Tasks
def legsTotal : Amorph.Maze.Pos → List Amorph.Maze.Pos → (Amorph.Maze.Pos → List Nat) → Option Nat :=
  fun s goals see => loop s goals see
  where
    loop : Amorph.Maze.Pos → List Amorph.Maze.Pos → (Amorph.Maze.Pos → List Nat) → Option Nat
      | _, [], _ => some 0
      | p, g :: gs, see => (distTo p g see).bind fun n => ((loop g gs see).map fun m => n + m)
end Amorph.Words
