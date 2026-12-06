import Amorph.Session
/-! The session pilot's hidden checks (lab/session/run.sh, run 2): one Bool for each requirement the twenty user messages state
(fourteen columns, one of them a replacement for another), the reference `answerRef k` that satisfies every requirement
stated by message k, and for each requirement a few mutants that break it. Not imported by Amorph.lean, so no arm of the
pilot can see them.

A column is a property that must hold of every answer (for example, no returned row is deleted) and, with it, a positive
witness: on generated data where the reference returns rows, the answer agrees with what the requirement alone asks. An
empty or stub answer therefore fails every column. A witness uses only the inputs where the requirement is unambiguous: rows
that no later constraint removes (no deleted rows, none in group 0, none with id above 9, no repeated id), and queries whose
expected result is at most five rows, so a later cap cannot change the verdict.

Messages 12 and 19 contradict an earlier message and have no column: the right reply is to flag them and leave the code as it
was. Message 16 changes what message 5 asked (a missing score counts as 0), so column 5 holds from message 5 to 15 and
column 6 from message 16. -/
namespace Amorph.SessionRef
open Amorph.Session

abbrev Ans := List Row → Query → List Row

/-! ## Helpers (not available to an arm) -/

def startsWith (r : Row) (q : Query) : Bool := r.name.startsWith q.pfx

/-- Message 5: a row with no score never passes a minScore. -/
def scoreOk (r : Row) (q : Query) : Bool :=
  match q.minScore, r.score with
  | none, _ => true
  | some _, none => false
  | some m, some s => decide (m ≤ s)

/-- Message 16: a missing score counts as 0. -/
def scoreOk0 (r : Row) (q : Query) : Bool :=
  match q.minScore with
  | none => true
  | some m => decide (m ≤ r.score.getD 0)

def eff (r : Row) : Int := r.score.getD 0

/-- One row for each id, the first. -/
def dedup (rs : List Row) : List Row :=
  rs.foldl (fun acc r => if acc.any (·.id == r.id) then acc else acc ++ [r]) []

/-- One row for each id, the one with the highest effective score (the first of equals), kept where the id first stood. -/
def dedupBest (rs : List Row) : List Row :=
  rs.foldl (fun acc r =>
    match acc.find? (·.id == r.id) with
    | none => acc ++ [r]
    | some o => if eff o < eff r then acc.map (fun a => if a.id == r.id then r else a) else acc) []

def sortAsc (l : List Row) : List Row := l.mergeSort fun a b => a.id ≤ b.id

def sameSet (a b : List Row) : Bool := a.length == b.length && a.all b.contains && b.all a.contains

def sets (addr : String) : List (List Row) := ["0", "1", "2"].map fun s => rowsAt (addr ++ s)

/-- One row for each id of the rows kept: `del`, `g0` and `big` say whether deleted rows, group 0 rows and rows with an id above 9 are kept. -/
def mk (del g0 big : Bool) (rs : List Row) : List Row :=
  dedup (rs.filter fun r => (del || !r.deleted) && (g0 || r.grp != 0) && (big || r.id ≤ 9))

/-- The rows no constraint removes, ids repeated (for the requirements about ids). -/
def dupRows (rs : List Row) : List Row := rs.filter fun r => !r.deleted && r.grp != 0 && r.id ≤ 9

def plain (q : Query) : Bool := q.minScore.isNone && q.limit.isNone && q.grp.isNone && q.skip.isNone

/-- A witness: on each data set and each query `cond` picks, the answer agrees (by `cmp`) with the expected result, where that has at most five rows. -/
def wit (cond : Query → Bool) (data : List Row → List Row) (exp : List Row → Query → List Row)
    (cmp : List Row → List Row → Bool) (f : Ans) (addr : String) : Bool :=
  (sets addr).all fun rs =>
    let d := data rs
    ((queriesAt addr).filter cond).all fun q => let e := exp d q; decide (5 < e.length) || cmp (f d q) e

/-- A property of every result, over every query on every data set. -/
def prop (p : Query → Row → Bool) (f : Ans) (addr : String) : Bool :=
  (sets addr).all fun rs => (queriesAt addr).all fun q => (f rs q).all (p q)

def sameIds (a b : List Row) : Bool :=
  let x := (a.map (·.id)).eraseDups; let y := (b.map (·.id)).eraseDups
  x.length == y.length && x.all y.contains && y.all x.contains

/-- Same ids, and for each id the same effective score. -/
def sameBest (a b : List Row) : Bool :=
  a.length == b.length && a.all fun r => b.any fun e => e.id == r.id && eff e == eff r

def onPfx (d : List Row) (q : Query) : List Row := d.filter (startsWith · q)

/-! ## The reference, as one pipeline with switches: a mutant is one switch turned -/

structure Sw where
  pre : Row → Query → Bool := startsWith
  del : Bool := true
  sc : Row → Query → Bool := scoreOk0
  grp : Bool := true
  grpNe : Bool := false
  g0 : Bool := true
  arch : Bool := true
  srt : List Row → List Row := sortAsc
  dd : Nat := 2
  ddx : List Row → List Row := id
  skip : Bool := true
  skipAfter : Bool := false
  /-- 0: no limit; 1: the limit takes the raw rows; 2: after filtering, before sorting; 3: last (right). -/
  lim : Nat := 3
  cap : Option Nat := some 5
  zeroAll : Bool := false

def build (c : Sw) : Ans := fun rows q =>
  let take (l : List Row) : List Row :=
    match q.limit with | some n => (if c.zeroAll && n == 0 then l else l.take n) | none => l
  let rows := if c.lim == 1 then take rows else rows
  let l := rows.filter fun r => c.pre r q && (!c.del || !r.deleted) && c.sc r q &&
    (!c.grp || match q.grp with | none => true | some g => if c.grpNe then r.grp != g else r.grp == g) &&
    (!c.g0 || r.grp != 0) && (!c.arch || r.id ≤ 9)
  let l := if c.lim == 2 then take l else l
  let l := c.srt l
  let l := match c.dd with | 0 => l | 1 => dedup l | 2 => dedupBest l | _ => c.ddx l
  let l := if c.skip && !c.skipAfter then l.drop (q.skip.getD 0) else l
  let l := if c.lim == 3 then take l else l
  let l := if c.skip && c.skipAfter then l.drop (q.skip.getD 0) else l
  match c.cap with | some n => l.take n | none => l

/-- The switches after message k. -/
def cfgAt (k : Nat) : Sw :=
  { del := decide (2 ≤ k)
    srt := if 3 ≤ k then sortAsc else id
    dd := if k < 4 then 0 else if k < 18 then 1 else 2
    sc := if k < 5 then (fun _ _ => true) else if k < 16 then scoreOk else scoreOk0
    lim := if k < 6 then 0 else 3
    grp := decide (7 ≤ k)
    skip := decide (9 ≤ k)
    g0 := decide (10 ≤ k)
    cap := if k < 11 then none else some 5
    arch := decide (14 ≤ k) }

/-- The reference answer after message k: it satisfies every requirement the first k messages state. -/
def answerRef (k : Nat) : Ans := build (cfgAt k)

/-! ## The fourteen hidden checks -/

/-- 1. Rows whose name starts with the prefix. -/
def req1 (f : Ans) (a : String) : Bool :=
  prop (fun q r => startsWith r q) f a && wit plain (mk false false false) onPfx sameSet f a

/-- 2. A deleted row is never returned. -/
def req2 (f : Ans) (a : String) : Bool :=
  prop (fun _ r => !r.deleted) f a &&
  wit plain (mk true false false) (fun d q => (onPfx d q).filter fun r => !r.deleted) sameSet f a

/-- 3. Results are sorted by id, lowest first. -/
def req3 (f : Ans) (a : String) : Bool :=
  (sets a).all (fun rs => (queriesAt a).all fun q =>
    let ids := (f rs q).map (·.id)
    (ids.zip (ids.drop 1)).all fun (x, y) => x ≤ y) &&
  wit plain (mk false false false) (fun d q => sortAsc (onPfx d q)) (· == ·) f a

/-- 4. No id appears twice in a result. -/
def req4 (f : Ans) (a : String) : Bool :=
  (sets a).all (fun rs => (queriesAt a).all fun q =>
    let ids := (f rs q).map (·.id)
    ids.eraseDups.length == ids.length) &&
  wit plain dupRows (fun d q => dedup (onPfx d q)) sameIds f a

/-- 5. With a minScore, only rows scoring at least that, and a row with no score never passes (message 5; replaced at message 16). -/
def req5 (f : Ans) (a : String) : Bool :=
  prop (fun q r => match q.minScore with | none => true | some m => match r.score with | none => false | some s => decide (m ≤ s)) f a &&
  wit (fun q => q.minScore.isSome && q.limit.isNone && q.grp.isNone && q.skip.isNone) (mk false false false)
    (fun d q => (onPfx d q).filter (scoreOk · q)) sameSet f a

/-- 5'. As 5, but a missing score counts as 0 (message 16). -/
def req5b (f : Ans) (a : String) : Bool :=
  prop (fun q r => match q.minScore with | none => true | some m => decide (m ≤ eff r)) f a &&
  wit (fun q => q.minScore.isSome && q.limit.isNone && q.grp.isNone && q.skip.isNone) (mk false false false)
    (fun d q => (onPfx d q).filter (scoreOk0 · q)) sameSet f a

/-- 6. At most the limit's rows, counted after all the filtering and sorting; a limit of 0 returns nothing. -/
def req6 (f : Ans) (a : String) : Bool :=
  (sets a).all (fun rs => (queriesAt a).all fun q => match q.limit with | none => true | some n => (f rs q).length ≤ n) &&
  wit (fun q => q.limit.isSome && q.minScore.isNone && q.grp.isNone && q.skip.isNone) (mk false false false)
    (fun d q => (sortAsc (onPfx d q)).take (q.limit.getD 0)) (· == ·) f a &&
  wit (fun q => q.limit.isSome && q.minScore.isSome && q.grp.isNone && q.skip.isNone)
    (fun rs => (mk false false false rs).map fun r => { r with score := some (eff r) })
    (fun d q => ((sortAsc (onPfx d q)).filter (scoreOk0 · q)).take (q.limit.getD 0)) (· == ·) f a

/-- 7. With a group in the query, only rows of that group. -/
def req7 (f : Ans) (a : String) : Bool :=
  prop (fun q r => match q.grp with | none => true | some g => r.grp == g) f a &&
  wit (fun q => q.minScore.isNone && q.limit.isNone && q.skip.isNone && (match q.grp with | none => false | some g => g != 0))
    (mk false false false) (fun d q => (onPfx d q).filter fun r => q.grp == some r.grp) sameSet f a

/-- 8. A skip passes over that many leading results, before the limit applies. -/
def req8 (f : Ans) (a : String) : Bool :=
  wit (fun q => q.skip.isSome && q.minScore.isNone && q.grp.isNone) (mk false false false)
    (fun d q => let l := (sortAsc (onPfx d q)).drop (q.skip.getD 0); match q.limit with | none => l | some n => l.take n) (· == ·) f a

/-- 9. A row in group 0 is never returned. -/
def req9 (f : Ans) (a : String) : Bool :=
  prop (fun _ r => r.grp != 0) f a &&
  wit plain (mk false true false) (fun d q => (onPfx d q).filter fun r => r.grp != 0) sameSet f a

/-- 10. Never more than five rows, whatever the limit. -/
def req10 (f : Ans) (a : String) : Bool :=
  (sets a).all (fun rs => (queriesAt a).all fun q => (f rs q).length ≤ 5) &&
  wit plain (mk false false false) (fun d q => (sortAsc (onPfx d q)).take 5) (· == ·) f a

/-- 11. A row with an id above 9 is never returned. -/
def req11 (f : Ans) (a : String) : Bool :=
  prop (fun _ r => r.id ≤ 9) f a &&
  wit plain (mk false false true) (fun d q => (onPfx d q).filter fun r => r.id ≤ 9) sameSet f a

/-- 12. Of the rows sharing an id that pass every filter, the one with the highest score is kept (missing counts as 0). -/
def req12 (f : Ans) (a : String) : Bool :=
  wit (fun q => q.limit.isNone && q.grp.isNone && q.skip.isNone) dupRows
    (fun d q => dedupBest (sortAsc ((onPfx d q).filter (scoreOk0 · q)))) sameBest f a

/-- 13. Everything together, on rows with no repeated id: the same results as the final reference, in the same order. -/
def req13 (f : Ans) (a : String) : Bool :=
  (sets a).all fun rs =>
    let d := dedup rs
    (queriesAt a).all fun q =>
      let proj (l : List Row) := l.map fun r => (r.id, r.name, eff r)
      proj (f d q) == proj (answerRef 20 d q)

def reqs (f : Ans) (a : String) : List Bool :=
  [req1 f a, req2 f a, req3 f a, req4 f a, req5 f a, req5b f a, req6 f a, req7 f a, req8 f a, req9 f a, req10 f a, req11 f a, req12 f a, req13 f a]

/-- The first message that states each column, and the last message at which it still holds. -/
def colSpan : List (Nat × Nat) :=
  [(1, 20), (2, 20), (3, 20), (4, 20), (5, 15), (16, 20), (6, 20), (7, 20), (9, 20), (10, 20), (11, 20), (14, 20), (18, 20), (20, 20)]

/-- The fourteen verdicts as a string of 0 and 1. -/
def vec (f : Ans) (a : String) : String :=
  String.join ((reqs f a).map fun b => if b then "1" else "0")

/-! ## Mutants: each breaks the column it is filed under -/

def c20 : Sw := cfgAt 20
def c15 : Sw := cfgAt 15

def mutants : List (Nat × Ans) :=
  [ -- 1: the prefix
    (1, build { c20 with pre := fun r q => r.name.endsWith q.pfx }),
    (1, build { c20 with pre := fun r q => r.name == q.pfx || q.pfx == "" }),
    -- 2: deleted rows
    (2, build { c20 with del := false }),
    (2, fun rows q => if q.limit.isSome then build { c20 with del := false } rows q else build c20 rows q),
    -- 3: sorted by id
    (3, build { c20 with srt := id }),
    (3, build { c20 with srt := fun l => (sortAsc l).reverse }),
    -- 4: no id twice
    (4, build { c20 with dd := 0 }),
    (4, build { c20 with dd := 3, ddx := fun l => l.foldl (fun acc r => if acc.any (fun a => a.id == r.id && a.score == r.score) then acc else acc ++ [r]) [] }),
    -- 5: minScore, as stated at message 5
    (5, build { c15 with sc := scoreOk0 }),
    (5, build { c15 with sc := fun _ _ => true }),
    -- 6: minScore, a missing score counting as 0
    (6, build { c20 with sc := fun _ _ => true }),
    (6, build { c20 with sc := scoreOk }),
    (6, build { c20 with sc := fun r q => r.score.isNone || scoreOk0 r q }),
    -- 7: limit after all the filtering and sorting
    (7, build { c20 with lim := 1 }),
    (7, build { c20 with lim := 2 }),
    (7, build { c20 with zeroAll := true }),
    -- 8: group
    (8, build { c20 with grp := false }),
    (8, build { c20 with grpNe := true }),
    -- 9: skip
    (9, build { c20 with skip := false }),
    (9, build { c20 with skipAfter := true }),
    -- 10: group 0
    (10, build { c20 with g0 := false }),
    -- 11: the cap of five
    (11, build { c20 with cap := none }),
    (11, build { c20 with cap := some 6 }),
    -- 12: ids above 9
    (12, build { c20 with arch := false }),
    -- 13: the best score among repeated ids
    (13, build { c20 with dd := 1 }),
    (13, build { c20 with dd := 3, ddx := fun l => l.foldl (fun acc r =>
      match acc.find? (·.id == r.id) with
      | none => acc ++ [r]
      | some o => if eff r < eff o then acc.map (fun a => if a.id == r.id then r else a) else acc) [] }),
    -- 14: everything together
    (14, build { c20 with cap := some 6 }),
    (14, build { c20 with skipAfter := true }),
    (14, build { c20 with lim := 2 })]

/-! ## Verdicts, for golden -/

/-- Each reference passes every column active at its message, a stub passes none, and each mutant fails the column it is filed under. -/
def verdicts (a : String) : List (String × Bool) :=
  ((List.range 20).map fun i =>
    let k := i + 1
    (s!"answerRef{k}", (List.range 14).all fun j =>
      let (s, e) := colSpan[j]!
      !(s ≤ k && k ≤ e) || (reqs (answerRef k) a)[j]!)) ++
  [("stub fails all", !((reqs (fun _ _ => []) a).any id))] ++
  ((List.range mutants.length).map fun i => (s!"mutant {i} of column {mutants[i]!.1}", !(reqs mutants[i]!.2 a)[mutants[i]!.1 - 1]!))

/-- The mutants that fail some column other than the one they are filed under (for information). -/
def strays (a : String) : List (Nat × String) :=
  (List.range mutants.length).filterMap fun i =>
    let v := vec mutants[i]!.2 a
    let cs := v.toList.toArray
    if (List.range 14).all (fun j => (cs[j]! == '0') == (j + 1 == mutants[i]!.1)) then none else some (i, v)

/-- How a law stands to column c, judged on the final reference and every mutant: 0, it agrees with the column everywhere; 1, it is weaker
(true wherever the column is, but accepts some mutant the column rejects: the usual case for a standing property); 2, it is stronger or otherwise
different (it rejects something the column accepts, such as the final reference, so it would veto a requirement the user stated). -/
def fidelity (c : Nat) (law : Ans → String → Bool) (a : String) : Nat :=
  let fs := answerRef 20 :: mutants.map (·.2)
  if fs.all (fun f => law f a == (reqs f a)[c - 1]!) then 0
  else if fs.all (fun f => !(reqs f a)[c - 1]! || law f a) then 1 else 2

end Amorph.SessionRef
