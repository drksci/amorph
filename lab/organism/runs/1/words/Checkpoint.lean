-- 20 526ebb515081e2ee0c5cb3ca74f2e596c4ddee11
namespace Amorph.Words
open Amorph.Maze Amorph.Tasks
def checkpoint : Amorph.Maze.Pos → Amorph.Maze.Pos → Amorph.Maze.Pos → (Amorph.Maze.Pos → List Nat) → Option (List Amorph.Maze.Pos) :=
  fun s c t see => match pathBetween s c see, pathBetween c t see with
    | some a, some b => some (joinPaths a b)
    | _, _ => none
end Amorph.Words
