#!/usr/bin/env python3
"""Uses the Android demo on a device or emulator and looks at what it draws.

    demo_test.py app.apk [--serial SERIAL] [--out DIR]
"""
import argparse, os, re, shutil, subprocess, sys, time

parser = argparse.ArgumentParser()
parser.add_argument("apk")
parser.add_argument("--serial")
parser.add_argument("--out", default="demo-test")
options = parser.parse_args()
os.makedirs(options.out, exist_ok=True)
ADB = shutil.which("adb") or os.path.join(os.environ["ANDROID_HOME"], "platform-tools", "adb")
APP = "com.example.gpu_demo"
failures = 0


def adb(*command, binary=False, timeout=120):
    full = [ADB] + (["-s", options.serial] if options.serial else []) + list(command)
    result = subprocess.run(full, stdout=subprocess.PIPE, stderr=subprocess.STDOUT if not binary else subprocess.PIPE, timeout=timeout).stdout
    return result if binary else result.decode(errors="replace").replace("\r", "")


def check(what, passed, found=""):
    global failures
    print(f"ok    {what}" if passed else f"FAIL  {what}: {found}", flush=True)
    if not passed:
        failures += 1
        with open(os.path.join(options.out, re.sub(r"\W+", "-", what) + ".png"), "wb") as file:
            file.write(adb("exec-out", "screencap", "-p", binary=True))


def triangle():
    """The middle of the red, green and blue corner on screen, or None for each that isn't there."""
    data = adb("exec-out", "screencap", binary=True)
    width, height = int.from_bytes(data[:4], "little"), int.from_bytes(data[4:8], "little")
    data = data[len(data) - width * height * 4:]
    step = 6
    corners = []
    for channel in range(3):
        found = []
        for y in range(0, height, step):
            row = data[y * width * 4:(y + 1) * width * 4]
            strong, others = row[channel::4 * step], [row[c::4 * step] for c in range(3) if c != channel]
            found += [(x * step, y) for x, v in enumerate(strong) if v > 200 and others[0][x] < 45 and others[1][x] < 45]
        corners.append((sum(x for x, _ in found) // len(found), sum(y for _, y in found) // len(found)) if len(found) > 3 else None)
    return corners


def wait(passes, seconds=20):
    end = time.time() + seconds
    while True:
        found = triangle()
        if passes(found) or time.time() > end:
            return found
        time.sleep(0.5)


def moved(before, after):
    return all(before) and all(after) and any(abs(a - b) > 8 for p, q in zip(before, after) for a, b in zip(p, q))


def turns(what):
    first = wait(all)
    after = wait(lambda now: moved(first, now))
    check(what, moved(first, after), (first, after))


def control(kind):
    for _ in range(10):
        adb("shell", "uiautomator dump /sdcard/gpu.xml")
        node = re.search(r'<node[^>]*' + kind + r'[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', adb("shell", "cat /sdcard/gpu.xml; rm /sdcard/gpu.xml"))
        if node:
            left, top, right, bottom = map(int, node.groups())
            return (left + right) // 2, (top + bottom) // 2
        time.sleep(1)
    raise RuntimeError(f"no {kind} on screen")


def start():
    adb("shell", f"am start -n {APP}/.MainActivity")


installed = adb("install", "-r", options.apk, timeout=360)
if "Success" not in installed:
    sys.exit("The phone doesn't install it. Is there one with another signature? " + installed)
adb("shell", f"am force-stop {APP}")
adb("logcat", "-c")
start()
time.sleep(3)
process = adb("shell", f"pidof {APP}").strip()
if not process:
    print(adb("logcat", "-d", "-b", "crash")[-6000:])
    sys.exit("FAIL  the app didn't start, or stopped")
turns("a triangle in three colors turns")
x, y = control('checkable="true"')
adb("shell", f"input tap {x} {y}")
time.sleep(1)
still, later = triangle(), triangle()
check("it stands still when switched off", all(still) and still == later, (still, later))
adb("shell", "input keyevent HOME")
time.sleep(1)
start()
again = wait(lambda now: now == still)
check("it is drawn again after leaving, even while it stands still", again == still, (still, again))
adb("shell", f"input tap {x} {y}")
turns("it turns again when switched on")
rotates, rotation = (adb("shell", f"settings get system {name}").strip() for name in ("accelerometer_rotation", "user_rotation"))
try:
    adb("shell", "settings put system accelerometer_rotation 0; settings put system user_rotation 1")
    time.sleep(2)
    # The screen is too low for all of it now.
    first = wait(any)
    check("it turns after the screen has turned", any(first) and wait(lambda now: now != first) != first, first)
finally:
    adb("shell", f"settings put system user_rotation {rotation if rotation.isdigit() else 0}; settings put system accelerometer_rotation {rotates}")
time.sleep(2)
for _ in range(6):
    adb("shell", "input keyevent HOME")
    time.sleep(0.5)
    start()
    time.sleep(0.6)
turns("it turns after leaving six times")
check("the app never stopped", process and adb("shell", f"pidof {APP}").strip() == process, adb("logcat", "-d", "-b", "crash")[-2000:])
print(re.sub(r"^.*?I GPUView\s*:", "      ", "\n".join(l for l in adb("logcat", "-d", "-s", "GPUView:*").splitlines() if "GPUView" in l), flags=re.M))
print("all passed" if not failures else f"{failures} failed")
sys.exit(bool(failures))
