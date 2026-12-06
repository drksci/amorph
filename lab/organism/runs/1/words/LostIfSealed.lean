-- 16 d7310bde0400a2146e21999c9ad3225958bf601b
namespace Amorph.Words
open Amorph.Maze Amorph.Tasks
def lostIfSealed : Amorph.Maze.Pos → Amorph.Maze.Pos → (Amorph.Maze.Pos → List Nat) → Nat :=
  fun s x see => let sealed := sealCells [x] see; let cut := (match distTo s x see with | some _ => 1 | none => 0); regionSize s see - regionSize s sealed - (if s == x then 0 else cut)
end Amorph.Words
