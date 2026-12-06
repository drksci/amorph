-- 18 a6af2e6126b16628906325a82a5fd8bc245c94ce
namespace Amorph.Words
open Amorph.Maze Amorph.Tasks
def legsTotal : Amorph.Maze.Pos → List Amorph.Maze.Pos → (Amorph.Maze.Pos → List Nat) → Option Nat :=
  fun s goals see => legs see s goals
  where
    legs (see : Amorph.Maze.Pos → List Nat) (p : Amorph.Maze.Pos) : List Amorph.Maze.Pos → Option Nat
      | [] => some 0
      | g :: gs => (distTo p g see).bind fun d => (legs see g gs).map fun t => d + t
end Amorph.Words
