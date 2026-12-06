-- 23 5d530c0f6e572db86d05253b71497c8d2b73602a
namespace Amorph.Words
open Amorph.Maze Amorph.Tasks
def pathToNearest : Amorph.Maze.Pos → List Amorph.Maze.Pos → (Amorph.Maze.Pos → List Nat) → Option (List Amorph.Maze.Pos) :=
  fun s goals see => match goals.foldl (fun (acc : Option (Nat × Amorph.Maze.Pos)) g => match distTo s g see, acc with | some n, none => some (n, g) | some n, some (m, _) => if n < m then some (n, g) else acc | none, _ => acc) none with | none => none | some (_, g) => pathBetween s g see
end Amorph.Words
