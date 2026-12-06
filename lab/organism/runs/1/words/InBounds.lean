-- 3 effc5617fd53a8c6cab406015009c40828fe266f
namespace Amorph.Words
open Amorph.Maze Amorph.Tasks
def inBounds : Nat → Amorph.Maze.Pos → Bool :=
  fun n p => decide (p.1 < n) && decide (p.2 < n)
end Amorph.Words
