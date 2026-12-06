-- 5 07c0a303d1ffa4383971cf1914e3472c48ce0f95
namespace Amorph.Words
open Amorph.Maze Amorph.Tasks
def adjacent : Amorph.Maze.Pos → Amorph.Maze.Pos → (Amorph.Maze.Pos → List Nat) → Bool :=
  fun p q see => (see p).any fun d => decide (step p d = q)
end Amorph.Words
