-- 1 b49a5d05894718c2c050efc39bb48b42bf9889df
namespace Amorph.Words
open Amorph.Maze Amorph.Tasks
def distTo : Amorph.Maze.Pos → Amorph.Maze.Pos → (Amorph.Maze.Pos → List Nat) → Option Nat :=
  fun s t see => g t see 40 0 [s] [s]
  where g (t : Pos) (see : Pos → List Nat) : Nat → Nat → List Pos → List Pos → Option Nat
  | 0, _, _, _ => none
  | k+1, d, fr, vis => if fr.contains t then some d else
  let n := fr.foldl (fun a p => (see p).foldl (fun b e => if (b ++ vis).contains (step p e) then b else step p e :: b) a) []
  if n.isEmpty then none else g t see k (d+1) n (n ++ vis)
end Amorph.Words
