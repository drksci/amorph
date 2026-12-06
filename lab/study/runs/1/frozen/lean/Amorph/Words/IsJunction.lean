-- 4 fffc80bce4a50d381663a880f2a151d07941a2a1
namespace Amorph.Words
open Amorph.Maze Amorph.Tasks
def isJunction : Amorph.Maze.Pos → (Amorph.Maze.Pos → List Nat) → Bool :=
  fun p see => decide (3 ≤ ((List.range 4).filter (fun d => (see p).contains d)).length)
end Amorph.Words
