-- 9 72fbe8ddd179debca745791511d0756d0e5598e4
namespace Amorph.Words
open Amorph.Maze Amorph.Tasks
def region : Amorph.Maze.Pos → (Amorph.Maze.Pos → List Nat) → List Amorph.Maze.Pos :=
  fun s see => go see 1024 [s] [s]
  where
    mv (p : Amorph.Maze.Pos) (d : Nat) : Amorph.Maze.Pos :=
      match d with
      | 0 => (p.1, p.2 + 1)
      | 1 => (p.1 + 1, p.2)
      | 2 => (p.1, p.2 - 1)
      | _ => (p.1 - 1, p.2)
    go (see : Amorph.Maze.Pos → List Nat) : Nat → List Amorph.Maze.Pos → List Amorph.Maze.Pos → List Amorph.Maze.Pos
    | 0, _, seen => seen
    | _ + 1, [], seen => seen
    | n + 1, p :: rest, seen =>
      let new := ((see p).map (fun d => mv p d)).filter (fun q => !seen.contains q)
      go see n (rest ++ new) (seen ++ new)
end Amorph.Words
