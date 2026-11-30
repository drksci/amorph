-- 11 c64c493b11b921a5ae898e364f360d46241f95bb
namespace Amorph.Words
open Amorph.Maze Amorph.Tasks
def distMap : Amorph.Maze.Pos → (Amorph.Maze.Pos → List Nat) → List (Amorph.Maze.Pos × Nat) :=
  fun s see => go see 1024 0 [s] []
  where
    nbrs (sees : Amorph.Maze.Pos → List Nat) (p : Amorph.Maze.Pos) : List Amorph.Maze.Pos :=
      (sees p).map (fun d => moveBy p d)
    expand (sees : Amorph.Maze.Pos → List Nat) (fr : List Amorph.Maze.Pos) (acc : List (Amorph.Maze.Pos × Nat)) : List Amorph.Maze.Pos :=
      fr.foldl (fun out p => out ++ ((nbrs sees p).filter (fun q => !(acc.any (fun e => e.1 == q)) && !(out.contains q)))) []
    go : (Amorph.Maze.Pos → List Nat) → Nat → Nat → List Amorph.Maze.Pos → List (Amorph.Maze.Pos × Nat) → List (Amorph.Maze.Pos × Nat)
    | _, 0, _, _, acc => acc
    | sees, f+1, d, fr, acc =>
      if fr.isEmpty then acc
      else
        let acc' := acc ++ fr.map (fun p => (p, d))
        go sees f (d+1) (expand sees fr acc') acc'
end Amorph.Words
