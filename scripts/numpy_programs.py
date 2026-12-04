"""The programs of `NumpyPrograms.lean`, written with numpy.

Each program of `PROGRAMS` takes a seed and a number of draws, and returns the lines that its Lean
counterpart prints.
"""

import numpy as np


def raw(seed, n):
    """The outputs of `PCG64.nextUInt64`."""
    return [str(x) for x in np.random.PCG64(seed).random_raw(n)]


def raw32(seed, n):
    """The outputs of `PCG64.nextUInt32`, through numpy's `next_uint32`."""
    bitgen = np.random.PCG64(seed)
    next32, state = bitgen.ctypes.next_uint32, bitgen.ctypes.state
    return [str(next32(state)) for _ in range(n)]


def mixed(seed, n):
    """The outputs of `nextUInt32`, `nextUInt64` and `nextUInt32` in turn."""
    bitgen = np.random.PCG64(seed)
    c = bitgen.ctypes
    return [str(c.next_uint64(c.state) if i % 3 == 1 else c.next_uint32(c.state))
            for i in range(n)]


def uniform(seed, n):
    """The outputs of `PCG64.uniform`, as the bits that Lean's `Float.toBits` prints."""
    draws = np.random.Generator(np.random.PCG64(seed)).random(n)
    return [str(x) for x in draws.view(np.uint64)]


PROGRAMS = {"raw": raw, "raw32": raw32, "mixed": mixed, "uniform": uniform}
