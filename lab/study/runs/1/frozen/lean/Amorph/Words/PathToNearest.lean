-- 15 81802a6644fb897fe218b4e90682064483c3a993
namespace Amorph.Words
open Amorph.Maze Amorph.Tasks
def pathToNearest : Amorph.Maze.Pos → List Amorph.Maze.Pos → (Amorph.Maze.Pos → List Nat) → Option (List Amorph.Maze.Pos) :=
  fun s goals see =>
    match goals.filterMap (fun g => pathBetween s g see) with
    | [] => none
    | p :: ps => some (ps.foldl (fun best q => if q.length < best.length then q else best) p)
end Amorph.Words
