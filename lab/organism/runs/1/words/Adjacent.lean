-- 0 1779c50eff1b7b428a67624754d20941e61d5631
namespace Amorph.Words
open Amorph.Maze Amorph.Tasks
def adjacent : Amorph.Maze.Pos → Amorph.Maze.Pos → (Amorph.Maze.Pos → List Nat) → Bool :=
  fun p q see => (List.range 4).any fun d => decide (step p d = q) && (see p).contains d
end Amorph.Words
