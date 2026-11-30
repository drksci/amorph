-- 14 6a7f8871702e3c1d16a10e6d6ca70a477838ce2b
namespace Amorph.Words
open Amorph.Maze Amorph.Tasks
def sealCells : List Amorph.Maze.Pos → (Amorph.Maze.Pos → List Nat) → Amorph.Maze.Pos → List Nat :=
  fun xs see p => (see p).filter (fun d => !(xs.contains (step p d)))
end Amorph.Words
