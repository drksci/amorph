-- 8 8a06c0f3694b3dad9990d413eeef1fda2b731c21
namespace Amorph.Words
open Amorph.Maze Amorph.Tasks
def moveBy : Amorph.Maze.Pos → Nat → Amorph.Maze.Pos :=
  fun p d => step p d
end Amorph.Words
