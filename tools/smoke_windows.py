"""Synthetic messages to this run's Factorio window only. No physical mouse claims."""
import argparse
import ctypes as c
from pathlib import Path
import subprocess
import time

from lab import prepare


def window(pid):
    handles = []

    @c.WINFUNCTYPE(c.c_int, c.c_void_p, c.c_void_p)
    def visit(hwnd, _):
        owner = c.c_ulong()
        user.GetWindowThreadProcessId(c.c_void_p(hwnd), c.byref(owner))
        if owner.value == pid:
            title = c.create_unicode_buffer(256)
            user.GetWindowTextW(c.c_void_p(hwnd), title, len(title))
            if title.value.startswith("Factorio "):
                handles.append(hwnd)
        return 1

    user.EnumWindows(visit, 0)
    if len(handles) != 1:
        raise RuntimeError("Expected one Factorio window for the test PID")
    return c.c_void_p(handles[0])


def exercise(proc, log, mode, scale):
    def read():
        return log.read_text(encoding="utf8", errors="replace")

    deadline = time.monotonic() + 120
    while "LAB ready" not in read():
        if proc.poll() is not None or time.monotonic() > deadline or "Error " in read():
            raise RuntimeError(f"Game startup failed. See {log}")
        time.sleep(.2)
    hwnd = window(proc.pid)
    if f'LAB ready scale={scale:g} width=1280' not in read():
        raise RuntimeError("Unexpected scale or resolution")

    def send(msg, x, y, buttons=0):
        if proc.poll() is not None or not user.PostMessageW(hwnd, msg, buttons, x + (y << 16)):
            raise RuntimeError("Could not post to the test window")

    def click(x, y):
        send(512, x, y)
        send(513, x, y, 1)
        send(514, x, y)
        time.sleep(.4)

    def drag(x, y, a, b, *, cancel=False, extra=None):
        before = len(read())
        send(512, x, y)
        send(513, x, y, 1)
        for i in range(1, 11):
            send(512, x+(a-x)*i//10, y+(b-y)*i//10, 1)
        if extra:
            time.sleep(.35)
            send(512, *extra, 1)
            a, b = extra
        if cancel:
            time.sleep(.3)
            send(516, a, b, 3)
            send(517, a, b, 1)
        time.sleep(.85)
        held = read()[before:]
        send(514, a, b)
        time.sleep(.5)
        print(f"({x},{y}) -> ({a},{b}) pre-up candidates={held.count(' candidate ')} "
              f"pre-up moves={held.count('DND move ')}", flush=True)
        if "DND move " in held:
            raise RuntimeError("Move before synthetic release")

    if mode == "probe":
        click(210, 213)  # Through the screen overlay
        drag(223, 234, 310, 328)
        click(220, 168)  # Pulse on
        drag(223, 234, 310, 328)
        drag(223, 234, 710, 408)
        drag(221, 296, 312, 330)  # Label
        drag(220, 234, 310, 263, extra=(310, 328))
        click(511, 168)  # Single on
        click(300, 267)
        click(315, 327)
        drag(220, 234, 315, 327)
        click(425, 168)  # Scroll to bottom
        click(300, 251)
        click(425, 168)
        click(300, 267)
        drag(260, 145, 340, 200)  # Native title
        if 'candidate zone3' not in read() or ' single ' not in read():
            raise RuntimeError("Probe did not hit expected controls")
    elif scale != 1:
        first, last, top, bottom = {
            .75: (196, 316, 176, 336),
            1.25: (239, 396, 213, 425),
        }[scale]
        drag(207, first, 320, bottom)
        drag(207, last, 320, top)
        if (read().count('DND move') != 2 or '1 queue 1 -> queue 4' not in read()
                or '2 queue 4 -> queue 1' not in read()):
            raise RuntimeError("Scaled first/last moves failed")
    else:
        click(210, 215)
        drag(210, 260, 321, 238)
        drag(210, 260, 321, 281)
        drag(210, 217, 670, 310)
        drag(210, 217, 321, 259)
        drag(210, 217, 321, 324, cancel=True)
        drag(210, 217, 325, 281, extra=(320, 324))
        if 'DND move' in read():
            raise RuntimeError("Unexpected move on cancellation or adjacent drop")
        for n, (start, x, y, expected) in enumerate([
            (217, 546, 371, 'queue 1 -> queue 4'),
            (346, 194, 191, 'queue 4 -> queue 1'),
            (260, 300, 413, 'queue 2 -> reserve 1'),
            (390, 340, 238, 'reserve 1 -> queue 2'),
        ], 1):
            drag(210, start, x, y)
            if read().count('DND move') != n or f'DND move {n} {expected}' not in read():
                raise RuntimeError(f"Expected exactly one {expected}")
    if 'Error ' in read():
        raise RuntimeError(f"Check log {log}")
    print("Completed", mode)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("exe", type=Path)
    parser.add_argument("mode", choices=["probe", "example"])
    parser.add_argument("--version", default="2.1.38")
    parser.add_argument("--scale", type=float, choices=[.75, 1, 1.25], default=1)
    args = parser.parse_args()
    if args.mode == "probe" and args.scale != 1:
        parser.error("Probe message coordinates require scale 1")
    user = c.windll.user32
    folder, cmd = prepare(args.exe.resolve(), args.version, args.mode, args.scale, packed=True)
    (folder/"scenarios/dnd/control.lua").write_text("""
script.on_event(defines.events.on_tick, function(e)
  if e.tick==60 then
    local p=game.get_player(1)
    log("LAB ready scale="..p.display_scale.." width="..p.display_resolution.width)
  end
end)
""", encoding="utf8")
    output = folder/"smoke.log"
    with output.open("wb") as stream:
        proc = subprocess.Popen(cmd, cwd=folder, stdout=stream, stderr=subprocess.STDOUT)
        try:
            exercise(proc, output, args.mode, args.scale)
        finally:
            if proc.poll() is None:
                proc.terminate()
                proc.wait()
