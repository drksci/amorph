-- 2 eaeb4b91233e4dcc3b42e18b22c12c31b4575de0
namespace Amorph.Words
open Amorph.Maze Amorph.Tasks
def freshNbrs : Amorph.Maze.Pos → List Amorph.Maze.Pos → (Amorph.Maze.Pos → List Nat) → List Amorph.Maze.Pos :=
  fun p seen see => ((see p).map (fun d => step p d)).filter (fun q => !(seen.contains q))
end Amorph.Words
