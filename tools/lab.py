"""Run one mod in a fresh, version-specific, local Factorio profile."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]


def prepare(exe, version, mode, scale):
    install = exe.parents[2]
    data = install / 'data'
    build = subprocess.check_output([exe, '--version'], text=True).splitlines()[0]
    print(build, flush=True)
    if not build.startswith('Version: ' + version + ' ('):
        raise SystemExit('Unexpected executable version')
    for f, key in [('data/base/info.json', 'version'), ('doc-html/runtime-api.json', 'application_version')]:
        if json.loads((install/f).read_text(encoding='utf8'))[key] != version:
            raise SystemExit(f'Mismatch in {f}')
    lab = ROOT / '.lab' / version
    lab.mkdir(parents=True, exist_ok=True)
    profile = Path(tempfile.mkdtemp(prefix=mode+'-', dir=lab))
    print(profile, flush=True)
    cfg = profile/'config.ini'
    cfg.write_text(f"""[path]
read-data={data.as_posix()}
write-data={profile.as_posix()}
[other]
check-updates=false
[interface]
ui-scale-mode=manual-pixels
custom-ui-scale={scale}
show-tips-and-tricks-notifications=false
[graphics]
full-screen=false
""", encoding='utf8')
    scenario = profile/'scenarios'/'dnd'
    scenario.mkdir(parents=True)
    (scenario/'control.lua').write_text('-- Blank test map\n', encoding='utf8')
    mods = profile/'mods'
    name = 'dnd-probe' if mode=='probe' else 'dnd-example'
    src = ROOT/('research' if mode=='probe' else 'example')/name
    shutil.copytree(src, mods/name)
    if mode!='probe':
        shutil.copytree(ROOT/'lib'/'dnd', mods/name/'dnd')
    entries = [{'name': m, 'enabled': m in ('base', name)} for m in
               ['base', 'quality', 'elevated-rails', 'space-age', name]]
    (mods/'mod-list.json').write_text(json.dumps({'mods': entries}), encoding='utf8')
    return profile, [exe, '--config', cfg, '--mod-directory', mods, '--disable-audio',
                     '--window-size', '1280x900', '--load-scenario', 'dnd']


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('exe', type=Path)
    parser.add_argument('mode', choices=['probe', 'example'])
    parser.add_argument('--version', default='2.1.38')
    parser.add_argument('--scale', type=float, default=1)
    args = parser.parse_args()
    folder, command = prepare(args.exe.resolve(), args.version, args.mode, args.scale)
    raise SystemExit(subprocess.call(command, cwd=folder))
