# SPDX-License-Identifier: MIT
{ pkgs, projections }:
let
  python = pkgs.python3.withPackages (p: [ p.cffi ]);
in
assert projections.python-ffi.drvPath == projections.native.drvPath;
assert projections.java-ffi.drvPath == projections.native.drvPath;
pkgs.runCommandCC "opam-native-consumer" { } ''
  catalog=${projections.native}/catalog.json
  library=$(${pkgs.jq}/bin/jq -er '.libraries.application' "$catalog")
  include=$(${pkgs.jq}/bin/jq -er '.includeDirectories[0]' "$catalog")
  cc -I"$include" ${./native-consumer.c} "$library" -Wl,-rpath,"$(dirname "$library")" -o test-native
  ./test-native
  ${python}/bin/python3 ${./native-consumer.py} "$library" ctypes
  ${python}/bin/python3 ${./native-consumer.py} "$library" cffi
  ${pkgs.jdk21}/bin/java --enable-preview --enable-native-access=ALL-UNNAMED \
    --source 21 ${./OpamNative.java} "$library"
  mkdir "$out"
  cp "$catalog" "$out/catalog.json"
''
