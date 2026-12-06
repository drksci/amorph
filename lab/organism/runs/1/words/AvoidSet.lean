-- 25 02afe45b3635531a50cf9ef73378117f19cff0b0
namespace Amorph.Words
open Amorph.Maze Amorph.Tasks
def avoidSet : Amorph.Maze.Pos → Amorph.Maze.Pos → List Amorph.Maze.Pos → (Amorph.Maze.Pos → List Nat) → Option (List Amorph.Maze.Pos) :=
  fun s t xs see => pathBetween s t (sealCells xs see)
end Amorph.Words
