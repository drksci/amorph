-- 19 ef0716df448f65c21881370eb78f710ab23a4d2e
namespace Amorph.Words
open Amorph.Maze Amorph.Tasks
def lostIfSealed : Amorph.Maze.Pos → Amorph.Maze.Pos → (Amorph.Maze.Pos → List Nat) → Nat :=
  fun s x see =>
    let inX := (distTo s x see).isSome
    let before := regionSize s see
    if s == x then before - 1
    else
      let see' := fun p => if p == x then [] else (see p).filter (fun d => step p d != x)
      before - (if inX then 1 else 0) - regionSize s see'
end Amorph.Words
