/-
Copyright (c) 2026 Gaëtan Serré. All rights reserved.
Released under Apache 2.0 license as described in the file LICENSE.
Authors: Gaëtan Serré

This file contains code translated to Lean from NumPy 2.5.5 and modified. The original code is in
`numpy/random/bit_generator.pyx`, which these notices cover:
Copyright (c) 2015 Melissa E. O'Neill
Copyright (c) 2019 NumPy Developers
It is released under the MIT license, reproduced in the file LICENSES/NumPy.md.
-/
module

/-!
# The `SeedSequence` entropy mixer of NumPy

In NumPy, the user's seed goes through `SeedSequence`, an entropy mixer whose job is to turn a
small, structured seed (`0`, `1`, `2`, ...) into 128 well-distributed bits, so that consecutive
seeds yield unrelated streams. The algorithm is a two-stage avalanche on 32-bit words: a pool of
four words absorbs the entropy, every word is mixed into every other one, then the requested output
words are drawn from the pool through a second hash.

Only what seeding `PCG64` needs is implemented: no spawn keys and no child sequences.

## Main definitions

* `PCG64.SeedSequence`: the mixed pool, built by `SeedSequence.ofNat`
* `PCG64.SeedSequence.generateState`: draw 64-bit words from the pool

## References

* NumPy's implementation, in
  <https://github.com/numpy/numpy/blob/v2.5.5/numpy/random/bit_generator.pyx>
* The design it follows: M. E. O'Neill, *Developing a seed_seq Alternative*, 2015.
  <https://www.pcg-random.org/posts/developing-a-seed_seq-alternative.html>
-/

@[expose] public section

namespace PCG64

/-- The entropy mixer of NumPy, `numpy.random.SeedSequence`, reduced to the pool its seed is
absorbed into. -/
structure SeedSequence where
  /-- The mixed entropy, of length `SeedSequence.poolSize`. -/
  pool : Array UInt32
  deriving Repr

namespace SeedSequence

/-- Number of 32-bit words held in the mixing pool. -/
def poolSize : Nat := 4

/-- Amount by which a hashed word is xor-shifted, half of a word's width. -/
def xshift : UInt32 := 16

/-- Initial hash constant of the entropy-absorbing stage. -/
def initA : UInt32 := 0x43B0D7E5

/-- Multiplier of the entropy-absorbing stage. -/
def multA : UInt32 := 0x931E8875

/-- Initial hash constant of the output stage. -/
def initB : UInt32 := 0x8B51F9DD

/-- Multiplier of the output stage. -/
def multB : UInt32 := 0x58F38DED

/-- Left multiplier of the pool mixing function. -/
def mixMultL : UInt32 := 0xCA01F9DD

/-- Right multiplier of the pool mixing function. -/
def mixMultR : UInt32 := 0x4973F715

/-- Hash a word against the running hash constant, returning the hashed word and the advanced
constant. -/
@[inline] def hashMix (value hashConst : UInt32) : UInt32 × UInt32 :=
  let value := value ^^^ hashConst
  let hashConst := hashConst * multA
  let value := value * hashConst
  (value ^^^ (value >>> xshift), hashConst)

/-- Combine two pool words. -/
@[inline] def mix (x y : UInt32) : UInt32 :=
  let r := mixMultL * x - mixMultR * y
  r ^^^ (r >>> xshift)

/-- Auxiliary function for `toWords`, accumulating the 32-bit words of `n`. -/
def toWordsAux (n : Nat) (acc : Array UInt32) : Array UInt32 :=
  if n = 0 then acc
  else toWordsAux (n / UInt32.size) (acc.push (UInt32.ofNat n))
termination_by n
decreasing_by exact Nat.div_lt_self (by omega) (by decide)

/-- Split a natural number into 32-bit words, least significant first. Zero maps to `#[0]`, as in
NumPy's `_int_to_uint32_array`. -/
def toWords (n : Nat) : Array UInt32 := if n = 0 then #[0] else toWordsAux n #[]

/-- Absorb an entropy array into a pool of `poolSize` words: seed the pool, then mix every word
into every other one so that late bits influence early ones, and finally fold in whatever entropy
did not fit in the pool. -/
def mixEntropy (entropy : Array UInt32) : Array UInt32 := Id.run do
  let mut pool : Array UInt32 := Array.replicate poolSize 0
  let mut hashConst := initA
  for i in [:poolSize] do
    let (v, hc) := hashMix (entropy[i]?.getD 0) hashConst
    pool := pool.set! i v
    hashConst := hc
  for src in [:poolSize] do
    for dst in [:poolSize] do
      if src ≠ dst then
        let (h, hc) := hashMix pool[src]! hashConst
        pool := pool.set! dst (mix pool[dst]! h)
        hashConst := hc
  for src in [poolSize:entropy.size] do
    for dst in [:poolSize] do
      let (h, hc) := hashMix entropy[src]! hashConst
      pool := pool.set! dst (mix pool[dst]! h)
      hashConst := hc
  return pool

/-- The sequence NumPy builds from an integer seed, i.e. `numpy.random.SeedSequence(n)`. -/
def ofNat (n : Nat) : SeedSequence := ⟨mixEntropy (toWords n)⟩

/-- Draw `n` 64-bit words from the pool. Each is assembled from two consecutive 32-bit outputs,
least significant first, as NumPy does when asked for `dtype=np.uint64`. -/
def generateState (s : SeedSequence) (n : Nat) : Array UInt64 := Id.run do
  let mut hashConst := initB
  let mut out := Array.emptyWithCapacity n
  for i in [:n] do
    let mut word : UInt64 := 0
    for j in [:2] do
      let v := s.pool[(2 * i + j) % poolSize]! ^^^ hashConst
      hashConst := hashConst * multB
      let v := v * hashConst
      word := word ||| (v ^^^ (v >>> xshift)).toUInt64 <<< (32 * j).toUInt64
    out := out.push word
  return out

end SeedSequence

end PCG64
