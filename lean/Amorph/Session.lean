import Amorph.Maze
/-! The session pilot's domain (session.sh): a fixed, small one, so no type ever changes while requests pile
up. A model maintains one function, `answer : List Row → Query → List Row`, as a user's requests arrive one
message at a time. `rowsAt` and `queriesAt` draw rows and queries from a string, so a claim about `answer`
takes that string as its input, as the study's claims take theirs, and no reply can know the data in advance.
The hidden checks and the reference answers are in SessionRef.lean, which is not imported. -/
namespace Amorph.Session
open Amorph.Maze

/-- A row of the data. Ids may repeat; `deleted` marks a row that has been deleted; `score` may be missing. -/
structure Row where
  id : Nat
  name : String
  deleted : Bool
  score : Option Int
  deriving Repr, BEq, DecidableEq

/-- A search: `pfx` is the prefix to look for in names; `minScore` and `limit` may be absent. -/
structure Query where
  pfx : String
  minScore : Option Int
  limit : Option Nat
  deriving Repr, BEq, DecidableEq

/-- The names rows are given. -/
def nameList : List String := ["a", "ab", "abc", "abd", "b", "bc", "c"]

/-- The prefixes queries use: most of them are the exact name of some row. -/
def pfxList : List String := ["a", "ab", "abc", "b", "", "bc", "c"]

/-- Sixteen rows drawn from a string. Ids repeat (a repeated id has the same name), some rows are deleted, some have no score. -/
def rowsAt (addr : String) : List Row :=
  (List.range 16).map fun i =>
    let h := fnv (addr ++ "r" ++ toString i)
    let id := (h / 7) % 11
    { id := id, name := nameList[id % nameList.length]!, deleted := (h / 17) % 4 == 0,
      score := if (h / 3) % 5 == 0 then none else some ((((h / 29) % 13 : Nat) : Int) - 4) }

/-- Twenty-eight queries drawn from a string: each prefix plain, with a minScore, with a limit, and with both. -/
def queriesAt (addr : String) : List Query :=
  (List.range 28).map fun i =>
    let h := fnv (addr ++ "q" ++ toString i)
    let p := pfxList[i % pfxList.length]!
    let m : Option Int := some ((((h / 37) % 8 : Nat) : Int) - 2)
    let n : Option Nat := some ((h / 53) % 4 + 1)
    match i / 7 with
    | 0 => { pfx := p, minScore := none, limit := none }
    | 1 => { pfx := p, minScore := m, limit := none }
    | 2 => { pfx := p, minScore := none, limit := n }
    | _ => { pfx := p, minScore := m, limit := n }

end Amorph.Session
