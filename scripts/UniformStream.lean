/-
Copyright (c) 2026 Gaëtan Serré. All rights reserved.
Released under Apache 2.0 license as described in the file LICENSE.
Authors: Gaëtan Serré
-/
module

import PCG64

/-!
# The stream of uniform draws, for TestU01

`lake exe uniform-stream <seed> [<n>]` writes the outputs of `PCG64.uniform` from
`PCG64.seed seed` to the standard output as raw bytes, each `Float` as the 8 bytes of its IEEE 754
encoding, least significant first. It writes the first `n` outputs, or writes until the reader
closes the pipe if `n` is omitted. These are the bytes of
`numpy.random.Generator(numpy.random.PCG64(seed)).random(n)` on a little-endian machine.

The stream feeds the batteries of TestU01, through `scripts/testu01.c`, built as the README says:
```bash
lake build uniform-stream
.lake/build/bin/uniform-stream 42 | .lake/build/bin/testu01 small
```
-/

/-- Number of outputs written to the standard output at once. -/
def chunkSize : Nat := 8192

/-- The array `b` with its 8 bytes from the index `i` on set to those of `x`, least significant
first, the bytes past the end of `b` being dropped. `ByteArray.toUInt64LE!` reads them back. -/
@[inline] def ByteArray.setUInt64LE (b : ByteArray) (i : Nat) (x : UInt64) : ByteArray :=
  b.set! i x.toUInt8
    |>.set! (i + 1) (x >>> 8).toUInt8
    |>.set! (i + 2) (x >>> 16).toUInt8
    |>.set! (i + 3) (x >>> 24).toUInt8
    |>.set! (i + 4) (x >>> 32).toUInt8
    |>.set! (i + 5) (x >>> 40).toUInt8
    |>.set! (i + 6) (x >>> 48).toUInt8
    |>.set! (i + 7) (x >>> 56).toUInt8

/-- The buffer `b` with its first `8 * k` bytes overwritten by the encodings of the next `k`
outputs of `PCG64.uniform` from `g`, least significant byte first, together with the advanced
generator. The buffer must hold at least `8 * k` bytes. -/
def fill (b : ByteArray) (g : PCG64) (k : Nat) : ByteArray × PCG64 := Id.run do
  let mut b := b
  let mut g := g
  for i in [:k] do
    let (u, g') := g.uniform
    g := g'
    b := b.setUInt64LE (8 * i) u.toBits
  return (b, g)

/-- Write the first `n` outputs of `PCG64.uniform` from `g` to the standard output, or all of them
if `n` is `none`. Stop without error when the reader closes the pipe, as TestU01 does once its
battery is over. A single buffer of `chunkSize` outputs is filled and written again and again. -/
def writeStream (g : PCG64) (n : Option Nat) : IO Unit := do
  let out ← IO.getStdout
  try
    let mut b := ByteArray.mk (.replicate (8 * chunkSize) 0)
    let mut g := g
    let mut left := n
    while left != some 0 do
      let k := min chunkSize (left.getD chunkSize)
      (b, g) := fill b g k
      out.write (if k = chunkSize then b else b.extract 0 (8 * k))
      left := left.map (· - k)
    out.flush
  catch e =>
    if let .resourceVanished .. := e then pure () else throw e

/-- Write the stream for the seed, and the number of outputs if any, given as arguments. -/
public def main (args : List String) : IO UInt32 := do
  match args.map String.toNat? with
  | [some seed] => writeStream (PCG64.seed seed) none
  | [some seed, some n] => writeStream (PCG64.seed seed) (some n)
  | _ =>
    IO.eprintln "usage: uniform-stream <seed> [<n>]"
    return 1
  return 0
