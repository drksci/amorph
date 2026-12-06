-- 5 d04798958b491dda7dafd8ec674bada4d79387de
namespace Amorph.Words
open Amorph.Maze Amorph.Tasks
def isJunction : Amorph.Maze.Pos → (Amorph.Maze.Pos → List Nat) → Bool :=
  fun p see => decide (3 ≤ (see p).length)
end Amorph.Words
