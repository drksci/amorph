-- 16 cbc06266fc4f62eeae553036db1244b610a982dc
namespace Amorph.Words
open Amorph.Maze Amorph.Tasks
def deadEndCells : Amorph.Maze.Pos → (Amorph.Maze.Pos → List Nat) → List Amorph.Maze.Pos :=
  fun s see =>
    (walk see 1024 [s] []).filter (fun p => (see p).length == 1)
  where
    walk (see : Amorph.Maze.Pos → List Nat) : Nat → List Amorph.Maze.Pos → List Amorph.Maze.Pos → List Amorph.Maze.Pos
      | 0, _, seen => seen
      | _ + 1, [], seen => seen
      | f + 1, p :: rest, seen =>
        if seen.contains p then walk see f rest seen
        else walk see f ((see p).map (step p) ++ rest) (p :: seen)
end Amorph.Words
