# SPDX-License-Identifier: MIT
{
  pkgs,
  nativeSpec,
  prefix,
  src,
}:
let
  wrongOwner = nativeSpec // {
    archives = map (archive: archive // { owner = "hello"; }) nativeSpec.archives;
  };
  spec = pkgs.writeText "wrong-native-archive-owner.json" (builtins.toJSON wrongOwner);
in
pkgs.runCommand "opam-native-archive-owner-control" { } ''
  if ${pkgs.python3}/bin/python3 ${../pkgs/build-opam-project/native-library.py} \
      ${src} ${prefix} ${spec} "$TMPDIR/rejected" > log 2>&1; then
    echo "Accepted another package's archive" >&2
    exit 1
  fi
  cat log
  grep -F 'Archive is not installed by hello: lib/fmt/fmt.cmxa' log
  mkdir "$out"
  cp log "$out/"
''
