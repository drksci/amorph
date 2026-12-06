-- 21 31c9b7b3ec1eab91de8f548772fb369d68776602
namespace Amorph.Words
open Amorph.Maze Amorph.Tasks
def components : Nat → (Amorph.Maze.Pos → List Nat) → List (List Amorph.Maze.Pos) :=
  fun n see => (List.foldl (fun (st : List Amorph.Maze.Pos × List (List Amorph.Maze.Pos)) (c : Amorph.Maze.Pos) => if st.1.contains c then st else let r := Amorph.Words.region c see; (st.1 ++ r, st.2 ++ [r])) (([] : List Amorph.Maze.Pos), ([] : List (List Amorph.Maze.Pos))) ((List.range (n*n)).map (fun i => (i % n, i / n)))).2
end Amorph.Words
