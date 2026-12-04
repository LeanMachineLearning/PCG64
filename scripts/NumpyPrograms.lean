/-
Copyright (c) 2026 Gaëtan Serré. All rights reserved.
Released under Apache 2.0 license as described in the file LICENSE.
Authors: Gaëtan Serré
-/
module

import PCG64

/-!
# Programs compared with numpy

`lake exe numpy-programs <program> <seed> <n>` prints the first `n` draws of `PCG64.seed seed`, one
per line. `scripts/numpy_programs.py` holds the same programs written with numpy, and
`scripts/check_numpy.py` compares the two.

* `raw` prints the outputs of `nextUInt64`.
* `raw32` prints the outputs of `nextUInt32`.
* `mixed` prints the outputs of `nextUInt32`, `nextUInt64` and `nextUInt32` in turn, so that the
  half kept by `nextUInt32` must survive a `nextUInt64` call.
* `uniform` prints the outputs of `uniform`, as their bits.
-/

/-- Print the first `n` values drawn by `next` from `g`, through `toBits`. -/
def printDraws {α : Type} (next : PCG64 → α × PCG64) (toBits : α → UInt64) (g : PCG64)
    (n : Nat) : IO Unit := do
  let out ← IO.getStdout
  let mut g := g
  for _ in [:n] do
    let (x, g') := next g
    g := g'
    out.putStrLn (toString (toBits x))

/-- Print the first `n` values of the `mixed` program from `g`. -/
def printMixed (g : PCG64) (n : Nat) : IO Unit := do
  let out ← IO.getStdout
  let mut g := g
  for i in [:n] do
    if i % 3 == 1 then
      let (x, g') := g.nextUInt64
      g := g'
      out.putStrLn (toString x)
    else
      let (x, g') := g.nextUInt32
      g := g'
      out.putStrLn (toString x)

/-- Run the program named by the first argument, with the seed and the number of draws that
follow. -/
public def main (args : List String) : IO UInt32 := do
  match args with
  | [program, seed, n] =>
    let (g, n) := (PCG64.seed seed.toNat!, n.toNat!)
    match program with
    | "raw" => printDraws PCG64.nextUInt64 id g n
    | "raw32" => printDraws PCG64.nextUInt32 UInt32.toUInt64 g n
    | "mixed" => printMixed g n
    | "uniform" => printDraws PCG64.uniform Float.toBits g n
    | _ =>
      IO.eprintln s!"unknown program {program}"
      return 1
    return 0
  | _ =>
    IO.eprintln "usage: numpy-programs (raw | raw32 | mixed | uniform) <seed> <n>"
    return 1
