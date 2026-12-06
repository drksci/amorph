-- 9 8d26f10f90fc75fd752a765350c4019be3949dc5
namespace Amorph.Words
open Amorph.Maze Amorph.Tasks
def openCount : Amorph.Maze.Pos → (Amorph.Maze.Pos → List Nat) → Nat :=
  fun p see => (see p).length
end Amorph.Words
