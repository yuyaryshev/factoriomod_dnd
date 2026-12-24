"""Run one mod in a fresh, version-specific, local Factorio profile."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import time

ROOT = Path(__file__).resolve().parents[1]


def prepare(exe, version, mode, scale, packed=False):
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
    if packed:
        mods.mkdir()
        revision = json.loads((src/'info.json').read_text(encoding='utf8'))['version']
        shutil.copy2(ROOT/'.lab'/'dist'/f'{name}_{revision}.zip', mods)
    else:
        shutil.copytree(src, mods/name)
        if mode!='probe':
            shutil.copytree(ROOT/'lib'/'dnd', mods/name/'dnd')
    if mode=='check':
        shutil.copyfile(ROOT/'tests'/'check.lua', mods/name/'control.lua')
    entries = [{'name': m, 'enabled': m in ('base', name)} for m in
               ['base', 'quality', 'elevated-rails', 'space-age', name]]
    (mods/'mod-list.json').write_text(json.dumps({'mods': entries}), encoding='utf8')
    return profile, [exe, '--config', cfg, '--mod-directory', mods, '--disable-audio',
                     '--window-size', '1280x900', '--load-scenario', 'dnd']


def check(folder, command):
    # A GUI player is required. Stop only the process created for this run.
    output = folder / 'check.log'
    with output.open('wb') as stream:
        proc = subprocess.Popen(command, cwd=folder, stdout=stream, stderr=subprocess.STDOUT)
        try:
            deadline = time.monotonic() + 120
            while time.monotonic() < deadline:
                log = output.read_text(encoding='utf8', errors='replace')
                if 'DND-CHECK PASS' in log:
                    print(next(line for line in log.splitlines() if 'DND-CHECK PASS' in line))
                    return
                if proc.poll() is not None or 'Error ' in log or 'Failed to load' in log:
                    break
                time.sleep(0.25)
            raise SystemExit(f'Check failed or timed out. See {output}')
        finally:
            if proc.poll() is None:
                proc.terminate()
                proc.wait()


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('exe', type=Path)
    parser.add_argument('mode', choices=['probe', 'example', 'check'])
    parser.add_argument('--version', default='2.1.38')
    parser.add_argument('--scale', type=float, default=1)
    parser.add_argument('--zip', action='store_true', help='Use archives built by package.py')
    args = parser.parse_args()
    if args.zip and args.mode=='check':
        parser.error('check requires the unpacked test harness')
    folder, command = prepare(args.exe.resolve(), args.version, args.mode, args.scale, args.zip)
    if args.mode == 'check':
        check(folder, command)
    else:
        raise SystemExit(subprocess.call(command, cwd=folder))
