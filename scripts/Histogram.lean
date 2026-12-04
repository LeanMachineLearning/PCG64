/-
Copyright (c) 2026 Gaëtan Serré. All rights reserved.
Released under Apache 2.0 license as described in the file LICENSE.
Authors: Gaëtan Serré
-/
module

import PCG64

/-!
# Counts for the histogram of the README

`lake exe histogram <seed> <n> <k>` draws `n` disjoint pairs `(u₀, u₁), (u₂, u₃), …` from
`PCG64.uniform`, bins them on the `k × k` grid of `[0, 1) ^ 2`, and prints the `k * k` counts, one
per line, row by row. `scripts/histogram.py` draws `assets/histogram.svg` from them.
-/

/-- The bin of `[0, 1)` cut into `k` equal parts that holds `u`. -/
def bin (k : Nat) (u : Float) : Nat := (u * k.toFloat).toUInt64.toNat

/-- The counts of `n` disjoint pairs of draws from `g` on the `k × k` grid, row by row. -/
def counts (g : PCG64) (n k : Nat) : Array Nat := Id.run do
  let mut g := g
  let mut c := Array.replicate (k * k) 0
  for _ in [:n] do
    let (u, g') := g.uniform
    let (v, g'') := g'.uniform
    g := g''
    c := c.modify (k * bin k u + bin k v) (· + 1)
  return c

/-- Print the counts for the seed, the number of pairs and the grid size given as arguments. -/
public def main (args : List String) : IO UInt32 := do
  match args with
  | [seed, n, k] =>
    for c in counts (PCG64.seed seed.toNat!) n.toNat! k.toNat! do
      IO.println c
    return 0
  | _ =>
    IO.eprintln "usage: histogram <seed> <n> <k>"
    return 1
