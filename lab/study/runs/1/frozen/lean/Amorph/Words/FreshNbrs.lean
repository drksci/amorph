-- 7 4b1d5d4f0875563e0cb132c8ce48775c42508570
namespace Amorph.Words
open Amorph.Maze Amorph.Tasks
def freshNbrs : Amorph.Maze.Pos → List Amorph.Maze.Pos → (Amorph.Maze.Pos → List Nat) → List Amorph.Maze.Pos :=
  fun p seen see => (see p).filterMap fun d => let q := step p d; if seen.contains q then none else some q
end Amorph.Words
