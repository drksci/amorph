-- 22 0255946f8cfab52d86cd65c9a3ca10f9c76e4708
namespace Amorph.Words
open Amorph.Maze Amorph.Tasks
def errand : Amorph.Maze.Pos → List Amorph.Maze.Pos → Amorph.Maze.Pos → (Amorph.Maze.Pos → List Nat) → List Amorph.Maze.Pos :=
  fun s gs t see => walk s gs t see
  where
  walk (s : Amorph.Maze.Pos) (gs : List Amorph.Maze.Pos) (t : Amorph.Maze.Pos) (see : Amorph.Maze.Pos → List Nat) : List Amorph.Maze.Pos :=
    match gs with
    | [] => (pathBetween s t see).getD []
    | g :: rest => (match pathBetween s g see with
      | some a => (match walk g rest t see with | [] => [] | b => joinPaths a b)
      | none => [])
end Amorph.Words
