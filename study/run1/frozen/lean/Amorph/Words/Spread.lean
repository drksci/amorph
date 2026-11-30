-- 8 39bf587a61572b20fcfa28f4b661759faa9e3150
namespace Amorph.Words
open Amorph.Maze Amorph.Tasks
def spread : List Amorph.Maze.Pos → List Amorph.Maze.Pos → (Amorph.Maze.Pos → List Nat) → List Amorph.Maze.Pos :=
  fun front seen see =>
    dedup ((front.foldr (fun p acc => (see p).map (step p) ++ acc) []).filter (fun c => !seen.contains c)) []
  where
    dedup : List Pos → List Pos → List Pos
    | [], acc => acc
    | c :: cs, acc => if acc.contains c then dedup cs acc else dedup cs (c :: acc)
end Amorph.Words
