-- 18 02dc0c685d93f016cd93c89d3753f9b4b7582587
namespace Amorph.Words
open Amorph.Maze Amorph.Tasks
def distMap : Amorph.Maze.Pos → (Amorph.Maze.Pos → List Nat) → List (Amorph.Maze.Pos × Nat) :=
  fun s see => go see (region s see).length [s] [s] 0
  where go (see : Amorph.Maze.Pos → List Nat) : Nat → List Amorph.Maze.Pos → List Amorph.Maze.Pos → Nat → List (Amorph.Maze.Pos × Nat)
    | 0, _, _, _ => []
    | k+1, front, seen, d => match front with
      | [] => []
      | _ => let nx := spread front seen see; front.map (fun c => (c, d)) ++ go see k nx (seen ++ nx) (d+1)
end Amorph.Words
