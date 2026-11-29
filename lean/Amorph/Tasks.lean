import Amorph.Maze
/-! The maze tasks as Bool claims. k stands for the walker's own address, so the mazes are
held out. A walker sees the maze only through `see`. -/
namespace Amorph.Tasks
open Amorph.Maze

/-- (walk start goal see): the cells passed through, start first. -/
abbrev Walker := Pos → Pos → (Pos → List Nat) → List Pos

private def sizeFor (lo span : Nat) (seed : String) : Nat := lo + fnv seed % span

/-- Four perfect mazes of 3 to 6 cells a side; the walker must find the goal of each. -/
def walkClaim (w : Walker) (k : String) : Bool :=
  [0, 1, 2, 3].all fun i =>
    let seed := k ++ toString i
    let m : Maze := { seed, size := sizeFor 3 4 seed }
    walks m (w (0, 0) (goal m) (look m))

/-- Three braids of 4 to 6 cells a side; the path must be a shortest one. -/
def routeClaim (w : Walker) (k : String) : Bool :=
  [0, 1, 2].all fun i =>
    let seed := k ++ toString i
    let m : Maze := { seed, size := sizeFor 4 3 seed, loops := true }
    let p := w (0, 0) (goal m) (look m)
    walks m p && p.length == far m + 1

/-- Three braids; steps must equal the length of the shortest path. -/
def stepsClaim (s : Pos → Pos → (Pos → List Nat) → Nat) (k : String) : Bool :=
  [0, 1, 2].all fun i =>
    let seed := k ++ toString i
    let m : Maze := { seed, size := sizeFor 4 3 seed, loops := true }
    s (0, 0) (goal m) (look m) == far m

end Amorph.Tasks
