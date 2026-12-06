-- 13 a6afc2664ed56b7f969f6973f486a4728d952c73
namespace Amorph.Words
open Amorph.Maze Amorph.Tasks
def withinSteps : Nat → Amorph.Maze.Pos → (Amorph.Maze.Pos → List Nat) → Nat :=
  fun k s see => (go see k [s] [s]).length
  where
    go (see : Amorph.Maze.Pos → List Nat) : Nat → List Amorph.Maze.Pos → List Amorph.Maze.Pos → List Amorph.Maze.Pos
    | 0, _, seen => seen
    | n+1, front, seen => let nw := Amorph.Words.spread front seen see; go see n nw (seen ++ nw)
end Amorph.Words
