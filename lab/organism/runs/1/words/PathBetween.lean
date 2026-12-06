-- 19 0f18184d00dd3758d9556e2917fea1a5d3acce8b
namespace Amorph.Words
open Amorph.Maze Amorph.Tasks
def pathBetween : Amorph.Maze.Pos → Amorph.Maze.Pos → (Amorph.Maze.Pos → List Nat) → Option (List Amorph.Maze.Pos) :=
  fun s t see => match distTo s t see with
  | none => none
  | some n => some (go t see n s)
  where
  go (t : Amorph.Maze.Pos) (see : Amorph.Maze.Pos → List Nat) : Nat → Amorph.Maze.Pos → List Amorph.Maze.Pos
  | 0, p => [p]
  | k+1, p => p :: go t see k (moveBy p (((see p).find? (fun d => distTo (moveBy p d) t see == some k)).getD 0))
end Amorph.Words
