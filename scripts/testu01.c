/*
Copyright (c) 2026 Gaëtan Serré. All rights reserved.
Released under Apache 2.0 license as described in the file LICENSE.
Authors: Gaëtan Serré

Run a battery of TestU01 on the doubles of the standard input.

Usage: uniform-stream <seed> | testu01 [small | crush | big]

The battery is SmallCrush (`small`, the default), Crush (`crush`) or BigCrush (`big`). Each double
is read as 8 raw bytes in the byte order of the machine, which is how `uniform-stream` writes them
on a little-endian machine. The program stops with status 2 if the input ends, or holds a value
outside [0, 1). Otherwise its status is 1 if TestU01 reports a test, i.e. a p-value outside
[0.001, 0.999], and 0 if not. The README says how to build it against TestU01.
*/

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "bbattery.h"
#include "gofw.h"
#include "unif01.h"

/* Number of doubles read from the standard input at once. */
#define CHUNK_SIZE 8192

static double chunk[CHUNK_SIZE];
static size_t next = 0, filled = 0;

/* The next double of the standard input. */
static double next_double(void) {
  if (next == filled) {
    filled = fread(chunk, sizeof(double), CHUNK_SIZE, stdin);
    next = 0;
    if (filled == 0) {
      fprintf(stderr, "error: the input ended\n");
      exit(2);
    }
  }
  double u = chunk[next++];
  if (!(0.0 <= u && u < 1.0)) {
    fprintf(stderr, "error: %.17g read, outside [0, 1)\n", u);
    exit(2);
  }
  return u;
}

int main(int argc, char **argv) {
  const char *battery = argc == 2 ? argv[1] : "small";
  if (argc > 2 || (strcmp(battery, "small") != 0 && strcmp(battery, "crush") != 0 &&
                   strcmp(battery, "big") != 0)) {
    fprintf(stderr, "usage: uniform-stream <seed> | testu01 [small | crush | big]\n");
    return 2;
  }
  unif01_Gen *gen = unif01_CreateExternGen01("stdin", next_double);
  if (strcmp(battery, "small") == 0) {
    bbattery_SmallCrush(gen);
  } else if (strcmp(battery, "crush") == 0) {
    bbattery_Crush(gen);
  } else {
    bbattery_BigCrush(gen);
  }
  unif01_DeleteExternGen01(gen);
  /* The tests that TestU01 reports in its summary; unused entries hold a negative p-value. */
  int reported = 0;
  for (int j = 0; j < bbattery_NTests; j++) {
    double p = bbattery_pVal[j];
    if (p >= 0.0 && (p < gofw_Suspectp || p > 1.0 - gofw_Suspectp)) {
      reported++;
    }
  }
  return reported > 0;
}
