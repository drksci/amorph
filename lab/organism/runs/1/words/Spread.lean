-- 12 d415638ba3c56d09aaf6334289624c13c660e8f8
namespace Amorph.Words
open Amorph.Maze Amorph.Tasks
def spread : List Amorph.Maze.Pos → List Amorph.Maze.Pos → (Amorph.Maze.Pos → List Nat) → List Amorph.Maze.Pos :=
  fun front seen see => front.foldl (fun acc p => (freshNbrs p seen see).foldl (fun a q => if a.contains q then a else a ++ [q]) acc) []
end Amorph.Words
