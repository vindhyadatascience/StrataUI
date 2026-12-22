#!/usr/bin/env python3
"""Drives the app of ContentView.swift on a device or emulator through adb.

    device_test.py app.apk [--serial SERIAL] [--out DIR]
"""
import argparse, os, re, shutil, subprocess, sys, time
import xml.etree.ElementTree as ET

parser = argparse.ArgumentParser()
parser.add_argument("apk")
parser.add_argument("--package", default="com.example.device_test")
parser.add_argument("--serial")
parser.add_argument("--out", default="device-test")
options = parser.parse_args()
os.makedirs(options.out, exist_ok=True)
ADB = shutil.which("adb") or os.path.join(os.environ["ANDROID_HOME"], "platform-tools", "adb")
PACKAGE = options.package
failures = []
SAVED = "/sdcard/Download/tepui-device-test.txt"


def adb(*command, check=True, binary=False):
    full = [ADB] + (["-s", options.serial] if options.serial else []) + list(command)
    result = subprocess.run(full, capture_output=True, timeout=120)
    if check and result.returncode:
        raise RuntimeError(f"{' '.join(command)}: {result.stderr.decode()}{result.stdout.decode()}")
    return result.stdout if binary else result.stdout.decode(errors="replace").replace("\r", "")


def shell(command, **more):
    return adb("shell", command, **more)


def nodes():
    """What is on screen, or nothing if it is still moving."""
    shell("rm -f /sdcard/tepui.xml; uiautomator dump /sdcard/tepui.xml", check=False)
    text = shell("cat /sdcard/tepui.xml", check=False)
    try:
        return list(ET.fromstring(text[text.index("<?xml"):]).iter("node"))
    except (ValueError, ET.ParseError):
        return []


def find(text, seconds=15):
    """The first view whose text, or description, is or matches `text`."""
    start, readings = time.time(), 0
    while True:
        screen = nodes()
        readings += bool(screen)
        for node in screen:
            if re.fullmatch(text, node.get("text") or "") or re.fullmatch(text, node.get("content-desc") or ""):
                return node
        # Reading the screen can take longer than all of `seconds` when the device is busy.
        waited = time.time() - start
        if waited > seconds and (readings >= 3 or waited > seconds + 60):
            return None


def seen_on_screen(name):
    """The texts on screen, for a message; also saves a screenshot."""
    name = re.sub(r"\W+", "-", name)
    with open(os.path.join(options.out, f"{name}.png"), "wb") as file:
        file.write(adb("exec-out", "screencap", "-p", binary=True))
    return [node.get("text") for node in nodes() if node.get("text")]


def expect(what, text):
    if find(text) is not None:
        print(f"ok    {what}", flush=True)
        return
    print(f"FAIL  {what}: no {text!r} among {seen_on_screen(what)}", flush=True)
    failures.append(what)


def tap(text):
    node = find(text)
    for _ in range(2):  # It may be below the edge of a small screen.
        if node is None:
            width, height = map(int, re.findall(r"(\d+)x(\d+)", shell("wm size"))[-1])
            shell(f"input swipe {width // 2} {height * 7 // 10} {width // 2} {height * 3 // 10} 300")
            node = find(text, seconds=5)
    if node is None:
        raise RuntimeError(f"nothing to tap called {text!r} among {seen_on_screen('tap ' + text)}")
    left, top, right, bottom = map(int, re.findall(r"\d+", node.get("bounds")))
    shell(f"input tap {(left + right) // 2} {(top + bottom) // 2}")


def back():
    shell("input keyevent BACK")


def start():
    shell(f"monkey --pct-syskeys 0 -p {PACKAGE} -c android.intent.category.LAUNCHER 1")


def follow(link):
    """What a browser does with a link that isn't a web page."""
    shell(f"am start -a android.intent.action.VIEW -c android.intent.category.BROWSABLE -d '{link}'")


def pid():
    return shell(f"pidof {PACKAGE}", check=False).strip()


def run():
    start()
    expect("the app starts", "taps 0")
    expect("async work comes back to the views", "task done")
    tap("Tap")
    tap("Tap")
    expect("a button changes @State", "taps 2")
    follow("tepuitest://signed-in?code=1&state=2")
    expect("a link reaches the running app", re.escape("links tepuitest://signed-in?code=1&state=2"))
    tap("Switch")
    expect("a toggle changes its binding", "switch true")

    tap("Name")
    # Keys go nowhere before the field has the focus, which takes a slow emulator a while.
    end = time.time() + 15
    while not any(node.get("focused") == "true" and "EditText" in node.get("class", "") for node in nodes()):
        if time.time() > end:
            raise RuntimeError("the text field didn't get the focus")
    typed = "Abcdefghijklmnopqrstuvwxyz0123456789"
    shell(f"input text {typed}")
    expect("every letter typed arrives", f"hello {typed}")
    # The field copies without Swift, as another app would. Older Androids can't press two keys.
    copies = int(shell("getprop ro.build.version.sdk")) >= 31
    if copies:
        shell("input keycombination CTRL_LEFT A")
        shell("input keycombination CTRL_LEFT C")
    if "mInputShown=true" in shell("dumpsys input_method"):
        back()

    if copies:
        tap("Paste")
        expect("text copied outside of Swift can be pasted", f"pasted {typed}")

    shell("cmd uimode night yes")
    expect("dark mode reaches the views", "scheme dark")
    shell("cmd uimode night no")
    expect("light mode reaches the views", "scheme light")
    # Not "taps": with the field in focus, the top of the page can be out of sight on a small screen.
    expect("@State outlives a change of mode", "switch true")

    shell("settings put system accelerometer_rotation 0; settings put system user_rotation 1")
    time.sleep(2)
    # The keyboard field may have scrolled the first lines away.
    expect("@State outlives rotation", "switch true")
    shell("settings put system user_rotation 0")
    time.sleep(2)

    # The system's own dialogs, which start in Downloads or in the last folder used.
    shell(f"rm -f {SAVED}")
    tap("Export")
    tap("(?i)save")
    expect("fileExporter saves through the system's dialog", "file saved")
    if (content := shell(f"cat {SAVED}", check=False)) != "from the app":
        print(f"FAIL  the saved file has {content!r}", flush=True)
        failures.append("saved file")
    tap("Import")
    tap(os.path.basename(SAVED))
    expect("fileImporter reads what the person chose", "file from the app")
    shell(f"rm -f {SAVED}")

    tap("Sheet")
    expect("a sheet opens", "in the sheet")
    expect("the app delegate is created and called", "delegate launched active")
    back()
    expect("Back closes the sheet", "file from the app")

    tap("Next")
    expect("a link opens a list", "row 0")
    for _ in range(3):
        shell("input swipe 300 1100 300 200 150")
    expect("the list scrolls", "row [2-9][0-9]|row 1[0-9][0-9]")
    back()
    expect("Back leaves the list", "file from the app")

    before = pid()
    shell("input keyevent HOME")
    # Does nothing until Android counts the app as in the background, which takes a slow emulator a while.
    end = time.time() + 30
    while pid():
        if time.time() > end:
            raise RuntimeError("Android didn't end the app")
        time.sleep(2)
        shell(f"am kill {PACKAGE}")
    start()
    expect("@SceneStorage and settings outlive the end of the process", "saved 2 2 2 2")
    expect("@State doesn't", "taps 0")
    expect("scenePhase was reported", "phases.* background.* active")
    assert before != pid()

    shell(f"am force-stop {PACKAGE}")
    start()
    expect("settings outlive a forced stop", r"saved \d 2 2 2")

    shell(f"am force-stop {PACKAGE}")
    follow("tepuitest://cold")
    expect("a link starts the app", "links tepuitest://cold")
    # Android recreates the activity for a new language, which isn't in its configChanges.
    shell(f"cmd locale set-app-locales {PACKAGE} --locales fr-FR", check=False)
    time.sleep(2)
    expect("a link is delivered once", "links tepuitest://cold")


if "mDreamingLockscreen=true" in shell("wm dismiss-keyguard; sleep 1; dumpsys window"):
    sys.exit("The device is locked. Unlock it and keep it awake, then run this again.")
rotation = shell("settings get system accelerometer_rotation; settings get system user_rotation").split()
night = shell("cmd uimode night").split(":")[-1].strip()
adb("uninstall", PACKAGE, check=False)
adb("install", "-r", options.apk)
adb("logcat", "-c", check=False)
try:
    run()
except Exception as error:
    print(f"FAIL  {error}", flush=True)
    failures.append(str(error))
finally:
    log = adb("logcat", "-d", check=False)
    with open(os.path.join(options.out, "logcat.txt"), "w") as file:
        file.write(log)
    if re.search(rf"Process: {re.escape(PACKAGE)}\b|>>> {re.escape(PACKAGE)} <<<", log):
        failures.append("the app crashed")
        print("FAIL  the app crashed:", *re.findall(r".*(?:FATAL|AndroidRuntime:|DEBUG +:).*", log)[:40], sep="\n")
    if len(rotation) == 2 and "null" not in rotation:
        shell(f"settings put system user_rotation {rotation[1]}; settings put system accelerometer_rotation {rotation[0]}")
    shell(f"cmd uimode night {night if night in ('yes', 'no', 'auto') else 'no'}", check=False)
    adb("uninstall", PACKAGE, check=False)
print(f"{len(failures)} failed" if failures else "all passed")
sys.exit(1 if failures else 0)
