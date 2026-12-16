/-
Copyright (c) 2026 Gaëtan Serré. All rights reserved.
Released under Apache 2.0 license as described in the file LICENSE.
Authors: Gaëtan Serré

This file contains code translated to Lean from NumPy 2.5.5 and modified. The original code is in
`numpy/random/src/pcg64/pcg64.h`, which these notices cover:
Copyright 2014 Melissa O'Neill <oneill@pcg-random.org>
Copyright 2015 Robert Kern <robert.kern@gmail.com>
Copyright (c) 2019 Kevin Sheppard. All rights reserved.
Copyright (c) 2005-2025, NumPy Developers. All rights reserved.
Its licenses (Apache 2.0, MIT and BSD 3-Clause) are reproduced in the files LICENSE and
LICENSES/NumPy.md.
-/
module

public import PCG64.SeedSequence

/-!
# The PCG-64 pseudo-random number generator

This file implements the `PCG-XSL-RR 128/64` variant of the permuted congruential generator family
of O'Neill, i.e. the generator known as `pcg64` in the reference C implementation and as
`numpy.random.PCG64` in NumPy, together with NumPy's uniform sampler on `[0, 1)`.

The generator is a linear congruential generator on 128 bits,
`state ← state * multiplier + increment`, whose state is scrambled down to 64 bits by the
`XSL-RR` output permutation (xor the two halves together, then rotate by the top 6 bits of the
state). The 128-bit arithmetic is emulated with pairs of `UInt64`, so every operation compiles to
native machine arithmetic.

## Main definitions

* `PCG64`: the generator state
* `PCG64.seed`: seeding from a natural number through NumPy's `SeedSequence`, as
  `numpy.random.PCG64(n)`
* `PCG64.nextUInt64` / `PCG64.nextUInt32`: the 64-bit output, and NumPy's 32-bit output, which
  hands out the two halves of a 64-bit output in turn
* `PCG64.uniform`: the next `Float` in `[0, 1)`, as `numpy.random.Generator.random`

## References

* M. E. O'Neill, *PCG: A Family of Simple Fast Space-Efficient Statistically Good Algorithms for
  Random Number Generation*, 2014. <https://www.pcg-random.org/paper.html>
* The reference implementation: <https://github.com/imneme/pcg-c>
* NumPy's vendored copy, in
  <https://github.com/numpy/numpy/blob/v2.5.5/numpy/random/src/pcg64/pcg64.h>
-/

@[expose] public section

/-- The state of a PCG-64 generator: a 128-bit LCG state and a 128-bit increment (which selects the
stream and must be odd), each stored as a pair of 64-bit words, together with the one-word buffer
NumPy keeps for its 32-bit outputs, see `nextUInt32`. -/
structure PCG64 where
  /-- High 64 bits of the LCG state. -/
  stateHi : UInt64
  /-- Low 64 bits of the LCG state. -/
  stateLo : UInt64
  /-- High 64 bits of the increment. -/
  incHi : UInt64
  /-- Low 64 bits of the increment; it is odd for any generator built by `seedWords`. -/
  incLo : UInt64
  /-- Whether `uinteger` holds the unused upper half of the last output drawn through `nextUInt32`,
  as the `has_uint32` field of NumPy's `pcg64_state`. -/
  hasUInt32 : Bool := false
  /-- The upper 32 bits of the last output drawn through `nextUInt32`, meaningful only while
  `hasUInt32` is set, as the `uinteger` field of NumPy's `pcg64_state`. -/
  uinteger : UInt32 := 0
  deriving Repr, DecidableEq

namespace PCG64

/-- High 64 bits of the PCG-64 multiplier `0x2360ED051FC65DA44385DF649FCCF645`. -/
def multHi : UInt64 := 0x2360ED051FC65DA4

/-- Low 64 bits of the PCG-64 multiplier `0x2360ED051FC65DA44385DF649FCCF645`. -/
def multLo : UInt64 := 0x4385DF649FCCF645

/-- The high 64 bits of the 128-bit product `a * b`, obtained from the four 32-bit limb products. -/
@[inline] def mulHi (a b : UInt64) : UInt64 :=
  let mask : UInt64 := 0xFFFFFFFF
  let a₀ := a &&& mask
  let a₁ := a >>> 32
  let b₀ := b &&& mask
  let b₁ := b >>> 32
  let t := a₁ * b₀ + (a₀ * b₀) >>> 32
  a₁ * b₁ + t >>> 32 + (a₀ * b₁ + (t &&& mask)) >>> 32

/-- The sum modulo `2 ^ 128` of the 128-bit numbers `aHi:aLo` and `bHi:bLo`, as a high and a low
word. Unsigned addition wraps, so the low half carried exactly when its sum is below `aLo`. -/
@[inline] def add128 (aHi aLo bHi bLo : UInt64) : UInt64 × UInt64 :=
  let lo := aLo + bLo
  (aHi + bHi + if lo < aLo then 1 else 0, lo)

/-- Rotate the 64-bit word `x` right by `r` bits. Only the low 6 bits of `r` are used. -/
@[inline] def rotateRight (x r : UInt64) : UInt64 := (x >>> r) ||| (x <<< (64 - r))

/-- One step of the underlying 128-bit LCG, `state ← state * multiplier + increment`. -/
@[inline] def step (g : PCG64) : PCG64 :=
  let lo := g.stateLo * multLo
  let hi := mulHi g.stateLo multLo + g.stateLo * multHi + g.stateHi * multLo
  let (hi, lo) := add128 hi lo g.incHi g.incLo
  { g with stateHi := hi, stateLo := lo }

/-- The `XSL-RR` output permutation: fold the 128-bit state onto 64 bits by xoring its two halves,
then rotate the result right by the 6 most significant bits of the state. -/
@[inline] def output (g : PCG64) : UInt64 :=
  rotateRight (g.stateHi ^^^ g.stateLo) (g.stateHi >>> 58)

/-- The next 64-bit output, together with the advanced generator. As in the reference
implementation, the state is stepped before the output permutation is applied. -/
@[inline] def nextUInt64 (g : PCG64) : UInt64 × PCG64 :=
  let g := g.step
  (g.output, g)

/-- The next 32-bit output, together with the advanced generator, as NumPy's `pcg64_next32`: a
64-bit output is drawn and its low half returned, its high half being kept to be returned by the
next call, which then does not step the generator. The kept half survives intermediate
`nextUInt64` calls, as in NumPy. -/
@[inline] def nextUInt32 (g : PCG64) : UInt32 × PCG64 :=
  if g.hasUInt32 then
    (g.uinteger, { g with hasUInt32 := false })
  else
    let (x, g) := g.nextUInt64
    (x.toUInt32, { g with hasUInt32 := true, uinteger := (x >>> 32).toUInt32 })

/-- `2 ^ (-53)`, given by its IEEE 754 encoding, so that `uniform` multiplies by a constant instead
of calling `Float.scaleB` on every draw. -/
def twoPowNeg53 : Float := Float.ofBits 0x3CA0000000000000

/-- The next `Float` uniform on `[0, 1)`, together with the advanced generator, as NumPy's
`next_double`: the top 53 bits of a 64-bit output, multiplied by `2 ^ (-53)`. A natural number
below `2 ^ 53` converts to a `Float` exactly, and the product by a power of two is exact too. -/
@[inline] def uniform (g : PCG64) : Float × PCG64 :=
  let (x, g) := g.nextUInt64
  ((x >>> 11).toFloat * twoPowNeg53, g)

/-- Seed a generator from four 64-bit words, as the reference `pcg_setseq_128_srandom_r`:
`stateHi:stateLo` is the initial state and `seqHi:seqLo` selects the stream, whose increment is
`2 * seq + 1`. The reference steps from the zero state, which lands on the increment, adds the
initial state, and steps again. -/
def seedWords (stateHi stateLo seqHi seqLo : UInt64) : PCG64 :=
  let incHi := (seqHi <<< 1) ||| (seqLo >>> 63)
  let incLo := (seqLo <<< 1) ||| 1
  let (hi, lo) := add128 incHi incLo stateHi stateLo
  step { stateHi := hi, stateLo := lo, incHi, incLo }

/-- Seed a generator from a natural number as NumPy's `PCG64(n)` does: the first two words drawn
from `SeedSequence.ofNat n` give the initial state and the next two the stream. -/
def seed (n : Nat) : PCG64 :=
  let w := (SeedSequence.ofNat n).generateState 4
  seedWords w[0]! w[1]! w[2]! w[3]!

end PCG64
