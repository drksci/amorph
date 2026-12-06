-- 14 31d6d808462a1bdd79f64d2a53ea5c9b2fcead1d
namespace Amorph.Words
open Amorph.Maze Amorph.Tasks
def deadEndCells : Amorph.Maze.Pos → (Amorph.Maze.Pos → List Nat) → List Amorph.Maze.Pos :=
  fun s see => ((go 64 [s] [s] see).filter fun p => isDeadEnd p see)
  where go : Nat → List Amorph.Maze.Pos → List Amorph.Maze.Pos → (Amorph.Maze.Pos → List Nat) → List Amorph.Maze.Pos
    | 0, _, seen, _ => seen
    | n+1, front, seen, see => let nw := spread front seen see; if nw.isEmpty then seen else go n nw (seen ++ nw) see
end Amorph.Words
