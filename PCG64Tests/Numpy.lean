/-
Copyright (c) 2026 Gaëtan Serré. All rights reserved.
Released under Apache 2.0 license as described in the file LICENSE.
Authors: Gaëtan Serré
-/
import PCG64

/-!
# Tests against NumPy

Each expected value is what NumPy 2.5.5 gives for the seed `42`, the floats being compared through
their bits. `scripts/check_numpy.py` compares many more draws, for several seeds.
-/

/-- The first `n` values drawn by `next` from `g`. -/
def draws {α : Type} (next : PCG64 → α × PCG64) (g : PCG64) (n : Nat) : List α :=
  match n with
  | 0 => []
  | n + 1 => let (x, g) := next g; x :: draws next g n

/-- info: #[11465652750463011511, 15382171918060459190, 9018504550953525431, 3703499796004394495] -/
#guard_msgs in
#eval (PCG64.SeedSequence.ofNat 42).generateState 4

/-- info: [14276969152011380360, 8095878257575067585, 15838336090824644132] -/
#guard_msgs in
#eval draws PCG64.nextUInt64 (PCG64.seed 42) 3

/-- info: [383329928, 3324115917, 2811363265] -/
#guard_msgs in
#eval draws PCG64.nextUInt32 (PCG64.seed 42) 3

/-- info: [4605146395889031972, 4601577751028819070, 4605908782089624386] -/
#guard_msgs in
#eval (draws PCG64.uniform (PCG64.seed 42) 3).map Float.toBits

-- A seed spanning four 32-bit words of entropy in `SeedSequence`.
/-- info: [1204997375016922528, 1915797790937793275, 263536130769448583] -/
#guard_msgs in
#eval draws PCG64.nextUInt64 (PCG64.seed (2 ^ 100 + 7)) 3

-- `uniform` multiplies by this constant, which must be exactly `2 ^ (-53)`.
#guard PCG64.twoPowNeg53.toBits == ((1 : Float).scaleB (-53)).toBits
