#include <assert.h>
#include <limits.h>
#include "native.h"

int main(void) {
  assert(native_init() == 0);
  for (int i = 0; i < 1000; i++)
    assert(native_answer(i) == i + 11);
  assert(native_answer(INT_MAX) == -1);
  return 0;
}
