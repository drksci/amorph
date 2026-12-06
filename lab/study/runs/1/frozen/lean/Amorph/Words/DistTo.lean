-- 12 a5912d2d8a0bfb956162c57db7e42f2b20db8959
namespace Amorph.Words
open Amorph.Maze Amorph.Tasks
def distTo : Amorph.Maze.Pos → Amorph.Maze.Pos → (Amorph.Maze.Pos → List Nat) → Option Nat :=
  fun s t see => bfsGo 64 see t [s] [s] 0
  
  where
  bfsGo : Nat → (Amorph.Maze.Pos → List Nat) → Amorph.Maze.Pos → List Amorph.Maze.Pos → List Amorph.Maze.Pos → Nat → Option Nat
    | 0, _, _, _, _, _ => none
    | f + 1, see, t, front, seen, d =>
      if front.contains t then some d
      else
        let cand := front.flatMap (fun p => (see p).map (fun k => step p k))
        let nxt := (cand.filter (fun q => !seen.contains q)).eraseDups
        if nxt.isEmpty then none
        else bfsGo f see t nxt (seen ++ nxt) (d + 1)
end Amorph.Words
