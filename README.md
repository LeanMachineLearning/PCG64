# PCG64

A Lean 4 implementation of the PCG-64 pseudo-random number generator (`PCG-XSL-RR 128/64`), seeded
as in [NumPy](https://numpy.org/): `PCG64.seed n` draws exactly what [`numpy.random.PCG64(n)`](https://numpy.org/doc/stable/reference/random/bit_generators/pcg64.html#numpy.random.PCG64) draws, and
`PCG64.uniform` returns the same floats in `[0, 1)` as [`numpy.random.Generator.random`](https://numpy.org/doc/stable/reference/random/generated/numpy.random.Generator.random.html#numpy-random-generator-random), bit for bit.
These floats pass the SmallCrush battery of [TestU01](https://simul.iro.umontreal.ca/testu01/tu01.html).

The 128-bit state is stored as pairs of `UInt64`, so everything compiles to native machine
arithmetic. The only dependency is Batteries, used for linting.

## Verification

The CI checks the implementation on every push to `main` and every pull request, in two ways.

* **Statistical quality.** The draws of `PCG64.uniform` from the seed `42` go through SmallCrush,
  the quickest of the three main batteries of [TestU01](https://simul.iro.umontreal.ca/testu01/tu01.html), the standard library of statistical tests
  for random number generators. Every test passes.
* **Fidelity to NumPy.** `lake test` checks a few draws against NumPy 2.5.5, and
  `scripts/check_numpy.py` compares, bit for bit, the first million outputs of `nextUInt64`,
  `nextUInt32` and `uniform` with NumPy's, for three seeds.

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

`uniform-stream` writes the outputs of `uniform` to the standard output, each as the 8 bytes of its
IEEE 754 encoding, least significant first. It writes `n` outputs if given a second argument, and
otherwise until the reader closes the pipe. `scripts/testu01.c` reads them and runs a battery of
TestU01 on them: SmallCrush by default, Crush
or BigCrush with `crush` or `big`. Its exit status is 1 if a test gives a p-value outside
`[0.001, 0.999]`.

Make sure TestU01 1.2.3 is installed. Then, from the root of this repository:

```bash
lake build uniform-stream
cc -O2 -I"$TESTU01/include" scripts/testu01.c -L"$TESTU01/lib" \
  -ltestu01 -lprobdist -lmylib -lm -o .lake/build/bin/testu01
.lake/build/bin/uniform-stream 42 | .lake/build/bin/testu01 small
```

The CI runs these commands.

## References

* M. E. O'Neill, *PCG: A Family of Simple Fast Space-Efficient Statistically Good Algorithms for
  Random Number Generation*, 2014. <https://www.pcg-random.org/paper.html>
* P. L'Ecuyer and R. Simard, *TestU01: A C Library for Empirical Testing of Random Number
  Generators*, ACM Transactions on Mathematical Software 33(4), 2007.
  <https://simul.iro.umontreal.ca/testu01/tu01.html>
* NumPy's [`pcg64.h`](https://github.com/numpy/numpy/blob/v2.5.5/numpy/random/src/pcg64/pcg64.h)
  and [`SeedSequence`](https://github.com/numpy/numpy/blob/v2.5.5/numpy/random/bit_generator.pyx).

## License

PCG64 is released under the Apache License 2.0, see [LICENSE](LICENSE). The generator and its
seeding are translated from [NumPy](https://github.com/numpy/numpy), whose code is derived from that
of Melissa O'Neill, the author of [PCG](https://www.pcg-random.org). The headers of these files give
the copyright notices of the original code, and [LICENSES/NumPy.md](LICENSES/NumPy.md) reproduces
its licenses.
