-- 6 cad8179874819799a9302068ae005ac147b77592
namespace Amorph.Words
open Amorph.Maze Amorph.Tasks
def joinPaths : List Amorph.Maze.Pos → List Amorph.Maze.Pos → List Amorph.Maze.Pos :=
  fun a b => a ++ b.tail
end Amorph.Words
