-- 3 4e86fde0dfebc9886dde8751769531199eb0ac3b
namespace Amorph.Words
open Amorph.Maze Amorph.Tasks
def isDeadEnd : Amorph.Maze.Pos → (Amorph.Maze.Pos → List Nat) → Bool :=
  fun p see => (see p).length == 1
end Amorph.Words
