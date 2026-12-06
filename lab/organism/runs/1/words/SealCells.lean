-- 11 beb2fda645b618cfe5cdce4fcbd70db56861a0c7
namespace Amorph.Words
open Amorph.Maze Amorph.Tasks
def sealCells : List Amorph.Maze.Pos → (Amorph.Maze.Pos → List Nat) → Amorph.Maze.Pos → List Nat :=
  fun xs see pos => (see pos).filter (fun d => !(xs.contains (match d with | 0 => (pos.1, pos.2 + 1) | 1 => (pos.1 + 1, pos.2) | 2 => (pos.1, pos.2 - 1) | _ => (pos.1 - 1, pos.2))))
end Amorph.Words
