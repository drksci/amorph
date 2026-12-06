-- 2 bcb208939eaf97ff90c51ab8f485de3c78872192
namespace Amorph.Words
open Amorph.Maze Amorph.Tasks
def openCount : Amorph.Maze.Pos → (Amorph.Maze.Pos → List Nat) → Nat :=
  fun p see => let l := see p; (if l.contains 0 then 1 else 0) + (if l.contains 1 then 1 else 0) + (if l.contains 2 then 1 else 0) + (if l.contains 3 then 1 else 0)
end Amorph.Words
