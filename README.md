# PCG64

A Lean 4 implementation of the PCG-64 pseudo-random number generator (`PCG-XSL-RR 128/64`), seeded
as in [NumPy](https://numpy.org/): `PCG64.seed n` draws exactly what [`numpy.random.PCG64(n)`](https://numpy.org/doc/stable/reference/random/bit_generators/pcg64.html#numpy.random.PCG64) draws, and
`PCG64.uniform` returns the same floats in `[0, 1)` as [`numpy.random.Generator.random`](https://numpy.org/doc/stable/reference/random/generated/numpy.random.Generator.random.html#numpy-random-generator-random), bit for bit.

The 128-bit state is stored as pairs of `UInt64`, so everything compiles to native machine
arithmetic. The only dependency is Batteries, used for linting.

<p align="center">
  <img src="assets/histogram.svg" alt="3D histogram of 1,000,000 disjoint pairs of PCG64.uniform draws on a 10 × 10 grid: every bin holds about 10,000 pairs, chi-squared test p = 0.80" width="760">
</p>

## Usage

Add the package to your `lakefile.toml`:

```toml
[[require]]
name = "PCG64"
git = "https://github.com/LeanMachineLearning/PCG64"
rev = "main"
```

Then:

```lean
import PCG64

#eval
  let g := PCG64.seed 42
  let (x, g) := g.uniform      -- 0.773956...
  let (y, _) := g.uniform      -- 0.438878...
  (x, y)
```

The generator is a plain value: each draw returns the output together with the advanced generator.

| Function             | NumPy equivalent                                                   |
| -------------------- | ------------------------------------------------------------------ |
| `PCG64.seed n`       | `np.random.PCG64(n)`                                               |
| `PCG64.nextUInt64 g` | `PCG64(n).random_raw()`                                            |
| `PCG64.nextUInt32 g` | `np.random.Generator(PCG64(n)).integers(2 ** 32, dtype=np.uint32)` |
| `PCG64.uniform g`    | `np.random.Generator(PCG64(n)).random()`                           |

## Development

```bash
lake build   # the library
lake test    # spot checks against NumPy, see PCG64Tests/Numpy.lean
lake lint    # Batteries linters
```

`scripts/check_numpy.py` needs NumPy 2.5.5. It compares, bit for bit, the first million outputs of
`nextUInt64`, `nextUInt32` and `uniform` with NumPy's, for several seeds:

```bash
python3 scripts/check_numpy.py
```

## References

* M. E. O'Neill, *PCG: A Family of Simple Fast Space-Efficient Statistically Good Algorithms for
  Random Number Generation*, 2014. <https://www.pcg-random.org/paper.html>
* NumPy's [`pcg64.h`](https://github.com/numpy/numpy/blob/v2.5.5/numpy/random/src/pcg64/pcg64.h)
  and [`SeedSequence`](https://github.com/numpy/numpy/blob/v2.5.5/numpy/random/bit_generator.pyx).
