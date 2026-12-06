-- 10 ca881cb3465f7799368f8c991829265618dc1dbe
namespace Amorph.Words
open Amorph.Maze Amorph.Tasks
def regionSize : Amorph.Maze.Pos → (Amorph.Maze.Pos → List Nat) → Nat :=
  fun s see => go see 1000 [s] [s]
  where
    go (see : Pos → List Nat) : Nat → List Pos → List Pos → Nat
    | 0, _, seen => seen.length
    | _, [], seen => seen.length
    | n + 1, p :: todo, seen =>
      let fresh := ((see p).map (fun d => step p d)).filter (fun q => !seen.contains q)
      go see n (todo ++ fresh) (seen ++ fresh)
end Amorph.Words
