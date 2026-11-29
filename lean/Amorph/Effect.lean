/-- An effect is a value; a runner applies all of a step's effects or none. -/
inductive Effect where
  | put (path : String) (content : String)
  | remove (path : String)
  deriving Repr

structure Step where
  effects : List Effect
  deriving Repr
