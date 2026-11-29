"""Link an authored C bridge with the original locked OPAM switch."""
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess
import sys

project, prefix, specification, output = map(Path, sys.argv[1:])
spec = json.loads(specification.read_text())


def owned(root, name):
    path = (root / name).resolve(strict=True)
    if not path.is_relative_to(root.resolve()) or not path.is_file():
        raise ValueError(f'File outside owner: {name}')
    return path


def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


archives = []
archive_inputs = []
for selection in spec['archives']:
    manifest = owned(prefix, f".opam-switch/install/{selection['owner']}.changes")
    manifest_text = manifest.read_text()
    archive_inputs.append(manifest)
    for name in [selection['path'], str(Path(selection['path']).with_suffix('.a'))]:
        if not re.search(r'^  "' + re.escape(name) + r'" \{"F:', manifest_text, re.M):
            raise ValueError(f"Archive is not installed by {selection['owner']}: {name}")
        archive_inputs.append(owned(prefix, name))
    archive = owned(prefix, selection['path'])
    archives.append(archive)

ocamlopt = owned(prefix, 'bin/ocamlopt')
runtime = Path(subprocess.check_output([ocamlopt, '-where'], text=True).strip()).resolve()
if not runtime.is_relative_to(prefix.resolve()):
    raise ValueError('OCaml runtime escaped original switch')
pic_runtime = owned(runtime, 'libasmrun_pic.a')
headers = [owned(runtime, f'caml/{name}.h') for name in ('alloc', 'callback', 'memory')]
objinfo = owned(prefix, 'bin/ocamlobjinfo')
archive_units = {
    str(path): re.findall(r'^Name: (.+)$', subprocess.check_output(
        [objinfo, path], text=True), re.M)
    for path in archives
}
if not all(archive_units.values()):
    raise ValueError('Original OCaml SDK found an empty native archive')
bridge, header, registration = (owned(project, spec[key]) for key in
                                ('bridge', 'header', 'registration'))
shutil.copyfile(registration, 'registration.ml')
translation = Path('bridge-checked.c')
translation.write_text(f'#include {json.dumps(str(bridge))}\n#include {json.dumps(str(header))}\n')
with translation.open('a') as code:
    for name in spec['exports']:
        code.write(f'\nstatic __typeof__(&{name}) check_{name} = &{name};\n')
subprocess.run(['cc', '-fPIC', '-I', runtime, '-c', translation, '-o', 'bridge.o'], check=True)
includes = [arg for folder in dict.fromkeys(path.parent for path in archives)
            for arg in ('-I', str(folder))]
subprocess.run([ocamlopt, '-runtime-variant', '_pic', '-output-complete-obj',
                '-o', 'application.o', *includes, *archives, 'registration.ml'], check=True)

(output / 'lib').mkdir(parents=True)
(output / 'include').mkdir()
library = output / 'lib/libapplication.so'
export_map = Path('exports.map')
declarations = ''.join(f'    {name};\n' for name in spec['exports'])
export_map.write_text('{\n  global:\n' + declarations + '  local: *;\n};\n')
subprocess.run(['cc', '-shared', '-Wl,-z,defs', f'-Wl,--version-script,{export_map}',
                '-o', library, 'bridge.o', 'application.o', '-lm', '-lpthread', '-ldl'],
               check=True)
symbols = subprocess.check_output(['nm', '-D', '--defined-only', library], text=True)
defined = {parts[-1]: parts[-2] for line in symbols.splitlines()
           if len(parts := line.split()) >= 3}
if set(defined) != set(spec['exports']) or any(kind not in ('T', 'W') for kind in defined.values()):
    raise ValueError('Dynamic ABI symbols differ from declared function exports')
shutil.copyfile(header, output / 'include' / header.name)
inputs = [ocamlopt, objinfo, pic_runtime, *headers, bridge, header, registration,
          *archive_inputs]
(output / 'native-library.json').write_text(json.dumps({
    'compilerVersion': subprocess.check_output([ocamlopt, '-version'], text=True).strip(),
    'originalSwitch': str(prefix),
    'archiveUnits': archive_units,
    'inputs': {str(path): sha256(path) for path in inputs},
    'librarySHA256': sha256(library),
    'exports': spec['exports'],
}, sort_keys=True) + '\n')
