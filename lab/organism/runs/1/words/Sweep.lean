-- 24 9ba25d6b8df64b6e6e710c8c604f1c8674269040
namespace Amorph.Words
open Amorph.Maze Amorph.Tasks
def sweep : Amorph.Maze.Pos → (Amorph.Maze.Pos → List Nat) → List Amorph.Maze.Pos :=
  fun s see => s :: go 36 s ((deadEndCells s see).filter (· != s)) see
  where go (f : Nat) (c : Amorph.Maze.Pos) (gs : List Amorph.Maze.Pos) (see : Amorph.Maze.Pos → List Nat) : List Amorph.Maze.Pos :=
    match f with
    | 0 => []
    | f+1 => match pathToNearest c gs see with
      | none => []
      | some p => p.tail ++ go f (p.getLastD c) (gs.filter (· != p.getLastD c)) see
end Amorph.Words
