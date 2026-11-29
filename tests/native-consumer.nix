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
  ${python}/bin/python3 - "$library" <<'PY'
  import hashlib, json, sys
  from pathlib import Path
  library = Path(sys.argv[1])
  metadata = json.loads((library.parent.parent / 'native-library.json').read_text())
  assert hashlib.sha256(library.read_bytes()).hexdigest() == metadata['librarySHA256']
  assert {'Greeting', 'Fmt'} <= {unit for units in metadata['archiveUnits'].values() for unit in units}
  for name, expected in metadata['inputs'].items():
      assert hashlib.sha256(Path(name).read_bytes()).hexdigest() == expected
  PY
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
