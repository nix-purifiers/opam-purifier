"""Exercise the installed OCaml bridge in fresh Python processes."""
import ctypes
import sys

library, backend = sys.argv[1:]
if backend == 'ctypes':
    bridge = ctypes.CDLL(library)
    bridge.native_answer.argtypes = [ctypes.c_int]
    bridge.native_answer.restype = ctypes.c_int
else:
    from cffi import FFI
    ffi = FFI()
    ffi.cdef('int native_init(void); int native_answer(int);')
    bridge = ffi.dlopen(library)

assert bridge.native_init() == 0
for index in range(1000):
    assert bridge.native_answer(index) == index + len('Hello, Nix!')
