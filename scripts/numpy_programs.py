"""The programs of `NumpyPrograms.lean`, written with numpy.

Each program of `PROGRAMS` takes a seed and a number of draws, and returns the lines that its Lean
counterpart prints.
"""

import numpy as np


def raw(seed, n):
    """The outputs of `PCG64.nextUInt64`."""
    return [str(x) for x in np.random.PCG64(seed).random_raw(n)]


def uniform(seed, n):
    """The outputs of `PCG64.uniform`, as the bits that Lean's `Float.toBits` prints."""
    draws = np.random.Generator(np.random.PCG64(seed)).random(n)
    return [str(x) for x in draws.view(np.uint64)]


PROGRAMS = {"raw": raw, "uniform": uniform}
