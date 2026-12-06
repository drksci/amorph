/-! Mazes drawn from a seed: nothing is stored, every wall is decided where it is looked at.
Port of maze.am, braid.am, look.am, goal.am, maze/carve.am, maze/far.am, maze/walks.am. -/
namespace Amorph.Maze

abbrev Pos := Nat × Nat

/-- A maze is only a seed, a size and whether it has loops. The start is (0,0), the bottom left. -/
structure Maze where
  seed : String
  size : Nat
  loops : Bool := false
  deriving Repr

/-- FNV-1a, 32 bit, over the UTF-8 bytes of a string. -/
def fnv (s : String) : Nat :=
  s.toUTF8.foldl (fun h b => ((h ^^^ b.toNat) * 16777619) % 4294967296) 2166136261

/-- Directions: 0 north, 1 east, 2 south, 3 west. -/
def step (p : Pos) (d : Nat) : Pos :=
  match d with
  | 0 => (p.1, p.2 + 1)
  | 1 => (p.1 + 1, p.2)
  | 2 => (p.1, p.2 - 1)
  | _ => (p.1 - 1, p.2)

/-- Which walls cell (x,y) opens: 0 north, 1 east, 2 both, -1 none. The top row opens east,
the right column north, the top right corner neither; otherwise one of the two from its hash,
and in a braid some cells open both. -/
def carve (m : Maze) (x y : Nat) : Int :=
  let s := m.size
  if y + 1 == s then (if x + 1 == s then -1 else 1)
  else if x + 1 == s then 0
  else
    let h := fnv (m.seed ++ " " ++ toString x ++ " " ++ toString y)
    let h := h ^^^ (h >>> 15)
    if m.loops && (h / 16) % 16 < 5 then 2
    else if h % 16 > 7 then 0 else 1

/-- The open ways out of p: all a walker in the maze can see. -/
def look (m : Maze) (p : Pos) : List Nat :=
  let n (c : Int) := c == 0 || c == 2
  let e (c : Int) := c == 1 || c == 2
  let c := carve m p.1 p.2
  [0, 1, 2, 3].filter fun d =>
    match d with
    | 0 => n c
    | 1 => e c
    | 2 => if 0 < p.2 then n (carve m p.1 (p.2 - 1)) else false
    | _ => if 0 < p.1 then e (carve m (p.1 - 1) p.2) else false

/-- The cell a walker looks for, from the hash of the seed; never (0,0). -/
def goal (m : Maze) : Pos :=
  let h := fnv ("goal " ++ m.seed)
  let s := m.size
  let g : Pos := ((h / 256) % s, ((h / 65536) % s))
  if g == (0, 0) then (s - 1, s - 1) else g

/-- Breadth first rounds, with fuel. -/
def ring (m : Maze) (g : Pos) : Nat → List Pos → List Pos → Nat → Nat
  | 0, _, _, n => n
  | fuel + 1, seen, front, n =>
    if front.contains g then n
    else
      let next := front.foldl (fun a p =>
        (look m p).foldl (fun (a : List Pos × List Pos) d =>
          let q := step p d
          if a.1.contains q then a else (q :: a.1, q :: a.2)) a) (seen, [])
      ring m g fuel next.1 next.2 (n + 1)

/-- Steps on the shortest path from (0,0) to the goal. -/
def far (m : Maze) : Nat :=
  ring m (goal m) (m.size * m.size + 1) [(0, 0)] [(0, 0)] 0

/-- Whether path goes from (0,0) to the goal, each step one open move. -/
def walks (m : Maze) (path : List Pos) : Bool :=
  match path with
  | [] => false
  | p0 :: rest =>
    p0 == (0, 0) &&
    (rest.foldl (fun a q =>
      match a with
      | none => none
      | some a => if (look m a).any (fun d => step a d == q) then some q else none)
      (some p0)) == some (goal m)

end Amorph.Maze
