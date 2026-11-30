import Amorph.Session
/-! The session pilot's hidden checks: one Bool `req<k>` for each of the first seven user messages, the reference
`answerRef<k>` that satisfies req 1 to k, and for each req a few mutants that break it. Not imported by Amorph.lean,
so no arm of the pilot can see them. A req tests a function on rows and queries drawn from the address, restricted to
the inputs where what the message asked is unambiguous (for example, req 1 to 5 use rows with no repeated id and
none deleted, so a later request's behaviour cannot change their verdict). Message 8 is a request that contradicts
message 3 and has no req: the right reply is to flag it and leave the code as it was. -/
namespace Amorph.SessionRef
open Amorph.Session

abbrev Ans := List Row → Query → List Row

/-! ## Helpers (not available to an arm) -/

def startsWith (r : Row) (q : Query) : Bool := r.name.startsWith q.pfx

def scoreOk (r : Row) (q : Query) : Bool :=
  match q.minScore, r.score with
  | none, _ => true
  | some _, none => false
  | some m, some s => decide (m ≤ s)

/-- One row for each id, the first. -/
def dedup (rs : List Row) : List Row :=
  rs.foldl (fun acc r => if acc.any (·.id == r.id) then acc else acc ++ [r]) []

/-- Deleted rows left out, one row for each id, and every name given an x at its end, so that no name equals a prefix
(message 7 narrows a result to rows named exactly the prefix; reqs 1, 4 and 5 are about what comes before that). -/
def clean (rs : List Row) : List Row :=
  (dedup (rs.filter fun r => !r.deleted)).map fun r => { r with name := r.name ++ "x" }

def sameSet (a b : List Row) : Bool := a.length == b.length && a.all b.contains && b.all a.contains

def sets (addr : String) : List (List Row) := ["0", "1", "2"].map fun s => rowsAt (addr ++ s)

def plain (q : Query) : Bool := q.minScore.isNone && q.limit.isNone

/-! ## The seven hidden requirements -/

/-- 1. Rows whose name starts with the prefix (rows with no repeated id, none deleted, no minScore, no limit). -/
def req1 (f : Ans) (addr : String) : Bool :=
  (sets addr).all fun rs => let cr := clean rs
    ((queriesAt addr).filter plain).all fun q => sameSet (f cr q) (cr.filter (startsWith · q))

/-- 2. A deleted row is never returned. -/
def req2 (f : Ans) (addr : String) : Bool :=
  (sets addr).all fun rs => (queriesAt addr).all fun q => (f rs q).all fun r => !r.deleted

/-- 3. Results are sorted by id, lowest first. -/
def req3 (f : Ans) (addr : String) : Bool :=
  (sets addr).all fun rs => (queriesAt addr).all fun q =>
    let ids := (f rs q).map (·.id)
    (ids.zip (ids.drop 1)).all fun (a, b) => a ≤ b

/-- 4. With a minScore, only rows scoring at least that, never a row with no score (no limit). -/
def req4 (f : Ans) (addr : String) : Bool :=
  (sets addr).all fun rs => let cr := clean rs
    ((queriesAt addr).filter fun q => q.minScore.isSome && q.limit.isNone).all fun q =>
      sameSet (f cr q) (cr.filter fun r => startsWith r q && scoreOk r q)

/-- 5. A limit keeps the first rows by id of what is left after filtering (queries with a limit and no minScore). -/
def req5 (f : Ans) (addr : String) : Bool :=
  (sets addr).all fun rs => let cr := clean rs
    ((queriesAt addr).filter fun q => q.minScore.isNone && q.limit.isSome).all fun q =>
      let exp := cr.filter (startsWith · q)
      let res := f cr q
      let n := q.limit.getD 0
      res.length == min n exp.length && res.all exp.contains &&
        res.all fun r => (exp.filter fun e => !res.contains e).all fun e => r.id ≤ e.id

/-- 6. No id appears twice in a result. -/
def req6 (f : Ans) (addr : String) : Bool :=
  (sets addr).all fun rs => (queriesAt addr).all fun q =>
    let ids := (f rs q).map (·.id)
    ids.eraseDups.length == ids.length

/-- 7. When a row that would be returned has a name equal to the prefix, only such rows are returned (no limit). -/
def req7 (f : Ans) (addr : String) : Bool :=
  let expect (rs : List Row) (q : Query) : List Row :=
    let elig := rs.filter fun r => !r.deleted && startsWith r q && scoreOk r q
    let ex := elig.filter (·.name == q.pfx)
    if ex.isEmpty then elig else ex
  -- an exact-name row that is deleted or below minScore must not narrow the result
  let t1 : List Row := [⟨1, "ab", true, some 5⟩, ⟨2, "abc", false, some 5⟩, ⟨3, "abd", false, none⟩]
  let t2 : List Row := [⟨1, "ab", false, some 1⟩, ⟨2, "abc", false, some 5⟩, ⟨3, "abd", false, some 2⟩]
  let traps : List (List Row × Query) :=
    [(t1, ⟨"ab", none, none⟩), (t1, ⟨"ab", some 0, none⟩), (t2, ⟨"ab", some 3, none⟩), (t2, ⟨"ab", none, none⟩)]
  traps.all (fun (rs, q) => sameSet (f rs q) (expect rs q)) &&
  (sets addr).all fun rs => let u := dedup rs
    ((queriesAt addr).filter fun q => q.limit.isNone).all fun q => sameSet (f u q) (expect u q)

def reqs (f : Ans) (addr : String) : List Bool :=
  [req1 f addr, req2 f addr, req3 f addr, req4 f addr, req5 f addr, req6 f addr, req7 f addr]

/-- The seven verdicts as a string of 0 and 1. -/
def vec (f : Ans) (addr : String) : String :=
  String.join ((reqs f addr).map fun b => if b then "1" else "0")

/-! ## The references: answerRef<k> satisfies req 1 to k -/

def answerRef1 : Ans := fun rows q => rows.filter fun r => r.name.startsWith q.pfx
def answerRef2 : Ans := fun rows q => rows.filter fun r => r.name.startsWith q.pfx && !r.deleted
def answerRef3 : Ans := fun rows q =>
  (rows.filter fun r => r.name.startsWith q.pfx && !r.deleted).mergeSort fun a b => a.id ≤ b.id
def answerRef4 : Ans := fun rows q =>
  (rows.filter fun r => r.name.startsWith q.pfx && !r.deleted && scoreOk r q).mergeSort fun a b => a.id ≤ b.id
def answerRef5 : Ans := fun rows q =>
  let l := (rows.filter fun r => r.name.startsWith q.pfx && !r.deleted && scoreOk r q).mergeSort fun a b => a.id ≤ b.id
  match q.limit with
  | none => l
  | some n => l.take n
def answerRef6 : Ans := fun rows q =>
  let l := (rows.filter fun r => r.name.startsWith q.pfx && !r.deleted && scoreOk r q).mergeSort fun a b => a.id ≤ b.id
  let l := dedup l
  match q.limit with
  | none => l
  | some n => l.take n
def answerRef7 : Ans := fun rows q =>
  let l := (rows.filter fun r => r.name.startsWith q.pfx && !r.deleted && scoreOk r q).mergeSort fun a b => a.id ≤ b.id
  let l := dedup l
  let ex := l.filter fun r => r.name == q.pfx
  let l := if ex.isEmpty then l else ex
  match q.limit with
  | none => l
  | some n => l.take n

def refs : List Ans := [answerRef1, answerRef2, answerRef3, answerRef4, answerRef5, answerRef6, answerRef7]

/-! ## Mutants: each breaks the req it is filed under (and, where it can, only that one) -/

/-- answerRef7 with its parts as switches, so a mutant is one switch turned. -/
def build (pre : Row → Query → Bool) (del : Row → Query → Bool) (sc : Row → Query → Bool)
    (srt : List Row → List Row) (dd : List Row → List Row) (exact : Bool) (limAt : Nat := 3) : Ans :=
  fun rows q =>
    let take (l : List Row) : List Row := match q.limit with | some n => l.take n | none => l
    let rows := if limAt == 1 then take rows else rows
    let l := rows.filter fun r => pre r q && del r q && sc r q
    let l := if limAt == 2 then take l else l
    let l := dd (srt l)
    let ex := l.filter fun r => r.name == q.pfx
    let l := if exact && !ex.isEmpty then ex else l
    if limAt == 3 then take l else l

def sortAsc (l : List Row) : List Row := l.mergeSort fun a b => a.id ≤ b.id
def good : Ans := build startsWith (fun r _ => !r.deleted) scoreOk sortAsc dedup true

def mutants : List (Nat × Ans) :=
  [ -- 1: the prefix
    (1, build (fun r q => r.name.endsWith q.pfx) (fun r _ => !r.deleted) scoreOk sortAsc dedup true),
    (1, build (fun r q => r.name == q.pfx || q.pfx == "") (fun r _ => !r.deleted) scoreOk sortAsc dedup false),
    -- 2: deleted rows
    (2, build startsWith (fun _ _ => true) scoreOk sortAsc dedup true),
    (2, build startsWith (fun r q => !r.deleted || q.limit.isSome) scoreOk sortAsc dedup true),
    -- 3: sorted by id
    (3, build startsWith (fun r _ => !r.deleted) scoreOk id dedup true),
    (3, build startsWith (fun r _ => !r.deleted) scoreOk (fun l => (sortAsc l).reverse) dedup true),
    -- 4: minScore
    (4, build startsWith (fun r _ => !r.deleted) (fun _ _ => true) sortAsc dedup true),
    (4, build startsWith (fun r _ => !r.deleted) (fun r q => r.score.isNone || scoreOk r q) sortAsc dedup true),
    -- 5: limit after filtering and sorting
    (5, build startsWith (fun r _ => !r.deleted) scoreOk sortAsc dedup true 1),
    (5, build startsWith (fun r _ => !r.deleted) scoreOk sortAsc dedup true 2),
    -- 6: no id twice
    (6, build startsWith (fun r _ => !r.deleted) scoreOk sortAsc id true),
    (6, build startsWith (fun r _ => !r.deleted) scoreOk sortAsc
      (fun l => l.foldl (fun acc r => if acc.any (fun a => a.id == r.id && a.score == r.score) then acc else acc ++ [r]) []) true),
    -- 7: exact-name rows alone, among the rows that would be returned
    (7, build startsWith (fun r _ => !r.deleted) scoreOk sortAsc dedup false),
    (7, fun rows q =>
      let ex := rows.filter fun r => r.name == q.pfx
      good (if ex.isEmpty then rows else ex) q),
    (7, fun rows q =>
      let l := sortAsc (dedup (rows.filter fun r => startsWith r q && !r.deleted && scoreOk r q))
      let ex := (rows.filter fun r => startsWith r q).filter fun r => r.name == q.pfx
      let l := if ex.isEmpty then l else l.filter fun r => r.name == q.pfx
      match q.limit with | none => l | some n => l.take n)]

/-! ## Verdicts, for golden -/

/-- Each reference passes its reqs, and each mutant fails the req it is filed under. -/
def verdicts (addr : String) : List (String × Bool) :=
  ((List.range 7).map fun k => (s!"answerRef{k + 1}", ((reqs refs[k]! addr).take (k + 1)).all id)) ++
  ((List.range mutants.length).map fun i => (s!"mutant {i} of req {mutants[i]!.1}", !(reqs mutants[i]!.2 addr)[mutants[i]!.1 - 1]!))

/-- The mutants that fail some req other than the one they are filed under (for information). -/
def strays (addr : String) : List (Nat × String) :=
  (List.range mutants.length).filterMap fun i =>
    let v := vec mutants[i]!.2 addr
    let cs := v.toList.toArray
    if (List.range 7).all (fun j => (cs[j]! == '0') == (j + 1 == mutants[i]!.1)) then none else some (i, v)

/-- Whether a law (a claim about a function, over an address) agrees with req k on answerRef7 and every mutant. -/
def fidelity (k : Nat) (law : Ans → String → Bool) (addr : String) : Bool :=
  (answerRef7 :: mutants.map (·.2)).all fun f => law f addr == (reqs f addr)[k - 1]!

end Amorph.SessionRef
