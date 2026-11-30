-- 13 9be8b2b27ea5be16638b886be6a92645a8e372b9
namespace Amorph.Words
open Amorph.Maze Amorph.Tasks
def pathBetween : Amorph.Maze.Pos → Amorph.Maze.Pos → (Amorph.Maze.Pos → List Nat) → Option (List Amorph.Maze.Pos) :=
  fun s t see => go 4096 t see [[s]] [s]
  where
    nbr (p : Pos) (d : Nat) : Pos :=
      match d with
      | 0 => (p.1, p.2 + 1)
      | 1 => (p.1 + 1, p.2)
      | 2 => (p.1, p.2 - 1)
      | _ => (p.1 - 1, p.2)
    go : Nat → Pos → (Pos → List Nat) → List (List Pos) → List Pos → Option (List Pos)
      | 0, _, _, _, _ => none
      | _, _, _, [], _ => none
      | fuel + 1, t, see, [] :: rest, seen => go fuel t see rest seen
      | fuel + 1, t, see, (c :: back) :: rest, seen =>
        if c = t then some (c :: back).reverse
        else
          let nexts := ((see c).map (fun d => nbr c d)).filter (fun q => !seen.contains q)
          go fuel t see (rest ++ nexts.map (fun q => q :: c :: back)) (seen ++ nexts)
end Amorph.Words
