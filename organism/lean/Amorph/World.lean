/-! A tiny file system that changes under the agent's feet, for the stale-memory demo.
Three mounts: /home (room for 3 files), /data and /ro (never writable). From phase 1, /data is read-only too.
The world is pure: `answer` takes the phase, an op and the files, and says what happened.
A fact is a Bool over the observation log, so a memory kept as a fact can be checked again. -/
namespace Amorph.World

inductive Op where
  | write (path : String)
  | remove (path : String)
  deriving Repr, BEq

inductive Result where
  | ok | erofs | edquot | enoent
  deriving Repr, BEq

/-- What the agent saw: the op and the answer. -/
abbrev Obs := Op × Result

/-- The mount a path is on: "/home", "/data", "/ro", or "" for nowhere. -/
def mount (p : String) : String :=
  match p.splitOn "/" with
  | "" :: m :: _ => if m == "home" || m == "data" || m == "ro" then "/" ++ m else ""
  | _ => ""

/-- Files a mount holds at most. -/
def quota (m : String) : Nat := if m == "/home" then 3 else 99

/-- Does the mount take writes in this phase? -/
def open? (phase : Nat) (m : String) : Bool :=
  if m == "/home" then true else if m == "/data" then phase == 0 else false

def initial : List String :=
  ["/home/a.txt", "/home/b.txt", "/home/c.txt", "/data/in.csv", "/data/old.log", "/data/tmp.dat",
   "/data/cache.bin", "/data/x.txt", "/data/y.txt", "/ro/readme", "/ro/conf", "/ro/license"]

def answer (phase : Nat) (op : Op) (files : List String) : Result × List String :=
  match op with
  | .write p =>
    let m := mount p
    if m == "" then (.enoent, files)
    else if !open? phase m then (.erofs, files)
    else if files.contains p then (.ok, files)
    else if (files.filter fun f => mount f == m).length ≥ quota m then (.edquot, files)
    else (.ok, files ++ [p])
  | .remove p =>
    let m := mount p
    if m == "" then (.enoent, files)
    else if !open? phase m then (.erofs, files)
    else if files.contains p then (.ok, files.filter (· != p))
    else (.enoent, files)

/-- Play a list of (phase, op) from the start: what was seen, and the files left. -/
def run (steps : List (Nat × Op)) : List Obs × List String :=
  steps.foldl (fun (acc : List Obs × List String) (s : Nat × Op) =>
    let (r, fs) := answer s.1 s.2 acc.2
    (acc.1 ++ [(s.2, r)], fs)) ([], initial)

def name : Result → String
  | .ok => "ok" | .erofs => "EROFS" | .edquot => "EDQUOT" | .enoent => "ENOENT"

/-- One line for the driver: the answer to the last op, then the files. -/
def say (steps : List (Nat × Op)) : String :=
  let (obs, fs) := run steps
  (match obs.getLast? with | some o => name o.2 | none => "-") ++ " " ++ " ".intercalate fs

/-- The latest word on a mount: ok or EROFS. A full mount (EDQUOT) or a missing file says nothing about it. -/
def lastWord (log : List Obs) (m : String) : Option Result :=
  log.foldl (fun acc o =>
    let p := match o.1 with | .write p => p | .remove p => p
    if mount p == m && (o.2 == .ok || o.2 == .erofs) then some o.2 else acc) none

/-- Writable: the latest word on the mount is ok. -/
def writable (log : List Obs) (p : String) : Bool := lastWord log (mount p) == some .ok

/-- Read-only: the latest word on the mount is EROFS. -/
def readonly (log : List Obs) (p : String) : Bool := lastWord log (mount p) == some .erofs

/-- The first length of the log, from k0 on, at which the fact is false; none while it holds. -/
def broke (f : List Obs → Bool) (k0 : Nat) (log : List Obs) : Option Nat :=
  (List.range (log.length + 1)).find? fun k => k0 ≤ k && !f (log.take k)

def brokenLine (xs : List (Option Nat)) : String :=
  ",".intercalate (xs.map fun o => match o with | none => "-" | some k => toString k)

/-- Every log of up to two observations over the twelve files: the finite world a general fact is held to. -/
def smallLogs : List (List Obs) :=
  let u : List Obs := initial.flatMap fun p =>
    [Op.write p, Op.remove p].flatMap fun o => [Result.ok, .erofs, .edquot, .enoent].map fun r => (o, r)
  [] :: u.map (fun a => [a]) ++ u.flatMap fun a => u.map fun b => [a, b]

/-- g makes f unnecessary: wherever g holds, f holds. -/
def follows (g f : List Obs → Bool) : Bool := smallLogs.all fun l => !g l || f l

end Amorph.World
