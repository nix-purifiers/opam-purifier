#include <limits.h>
#include <caml/alloc.h>
#include <caml/callback.h>
#include <caml/memory.h>
int native_init(void) {
  static char *argv[] = {"opam-embed", 0};
  return Is_exception_result(caml_startup_exn(argv)) ? -1 : 0;
}
int native_answer(int value_) {
  CAMLparam0();
  CAMLlocal2(arg, result);
  const value *fn = caml_named_value("opam_greet");
  if (!fn) CAMLreturnT(int, -1);
  arg = caml_copy_string("Nix");
  result = caml_callback_exn(*fn, arg);
  if (Is_exception_result(result)) CAMLreturnT(int, -1);
  mlsize_t length = caml_string_length(result);
  if (length > INT_MAX || value_ > INT_MAX - (int)length)
    CAMLreturnT(int, -1);
  CAMLreturnT(int, value_ + (int)length);
}
