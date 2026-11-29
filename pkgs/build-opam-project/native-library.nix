# SPDX-License-Identifier: MIT
{
  pkgs,
  project,
  prefix,
  spec,
  lockedPackages,
  nativeBuildInputs,
  buildInputs,
}:
let
  inherit (pkgs) lib;
  relative =
    value:
    builtins.isString value
    && value != ""
    && builtins.all (part: part != "" && part != "." && part != "..") (lib.splitString "/" value);
  symbol = value: builtins.isString value && builtins.match "[A-Za-z_][A-Za-z0-9_]*" value != null;
  specification = pkgs.writeText "opam-native-library.json" (builtins.toJSON spec);
in
assert lib.assertMsg (pkgs.stdenv.hostPlatform.isLinux
) "OPAM nativeLibrary currently supports Linux";
assert lib.assertMsg (
  builtins.attrNames spec == [
    "archives"
    "bridge"
    "exports"
    "header"
    "initialize"
    "registration"
  ]
  && builtins.all relative [
    spec.bridge
    spec.header
    spec.registration
  ]
  && spec.archives != [ ]
  && builtins.all (
    archive:
    builtins.attrNames archive == [
      "owner"
      "path"
    ]
    && builtins.elem archive.owner lockedPackages
    && relative archive.path
    && lib.hasPrefix "lib/" archive.path
    && lib.hasSuffix ".cmxa" archive.path
  ) spec.archives
  && builtins.all symbol spec.exports
  && builtins.elem spec.initialize spec.exports
  && lib.unique spec.exports == spec.exports
) "Invalid OPAM nativeLibrary declaration";
pkgs.runCommandCC "opam-native-library"
  {
    nativeBuildInputs = [ pkgs.python3 ] ++ nativeBuildInputs;
    inherit buildInputs;
  }
  ''
    python3 ${./native-library.py} ${project} ${prefix} ${specification} "$out"
  ''
