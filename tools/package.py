"""Build installable ZIPs without a Factorio installation or third-party packages."""
import json
from pathlib import Path
import zipfile

from lab import ROOT


def package(src: Path):
    meta = json.loads((src/'info.json').read_text(encoding='utf8'))
    name = meta['name'] + '_' + meta['version']
    out = ROOT / '.lab' / 'dist'
    out.mkdir(parents=True, exist_ok=True)
    path = out / (name + '.zip')
    folders = [(src, name)]
    if meta['name']=='dnd-example':
        folders.append((ROOT/'lib'/'dnd', name+'/dnd'))
    with zipfile.ZipFile(path, 'w', zipfile.ZIP_DEFLATED) as z:
        for folder, dest in folders:
            for f in sorted(folder.rglob('*')):
                if f.is_file() and (f.suffix in ('.lua', '.cfg') or f.name=='info.json'):
                    z.write(f, dest+'/'+f.relative_to(folder).as_posix())
    with zipfile.ZipFile(path) as z:
        assert z.testzip() is None
    print(path)


if __name__ == '__main__':
    package(ROOT/'research'/'dnd-probe')
    package(ROOT/'example'/'dnd-example')
