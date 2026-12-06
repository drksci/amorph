-- 10 0dc95aa63c326f962380c10acc261ad8ec461515
namespace Amorph.Words
open Amorph.Maze Amorph.Tasks
def regionSize : Amorph.Maze.Pos → (Amorph.Maze.Pos → List Nat) → Nat :=
  fun s see => go 64 [s] [s] see
  where go : Nat → List Amorph.Maze.Pos → List Amorph.Maze.Pos → (Amorph.Maze.Pos → List Nat) → Nat
    | 0, _, vis, _ => vis.length
    | _+1, [], vis, _ => vis.length
    | n+1, q :: rest, vis, see => let f := freshNbrs q vis see; go n (rest ++ f) (vis ++ f) see
end Amorph.Words
