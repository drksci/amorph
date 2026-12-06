-- 17 99c2b33b6f8eac890563d88d5c97b4677c1cb3b0
namespace Amorph.Words
open Amorph.Maze Amorph.Tasks
def region : Amorph.Maze.Pos → (Amorph.Maze.Pos → List Nat) → List Amorph.Maze.Pos :=
  fun s see => go see 64 [s] [s]
  where go (see : Amorph.Maze.Pos → List Nat) : Nat → List Amorph.Maze.Pos → List Amorph.Maze.Pos → List Amorph.Maze.Pos
    | 0, _, seen => seen
    | n+1, front, seen => let new := spread front seen see; go see n new (seen ++ new)
end Amorph.Words
