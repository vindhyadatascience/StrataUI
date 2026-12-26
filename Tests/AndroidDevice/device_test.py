#!/usr/bin/env python3
"""Drives the app of ContentView.swift on a device or emulator through adb.

    device_test.py app.apk [--serial SERIAL] [--out DIR] [--half 1|2]
"""
import argparse, inspect, os, re, shutil, subprocess, symtable, sys, threading, time
import xml.etree.ElementTree as ET

parser = argparse.ArgumentParser()
parser.add_argument("apk")
parser.add_argument("--package", default="com.example.device_test")
parser.add_argument("--serial")
parser.add_argument("--out", default="device-test")
parser.add_argument("--screens", action="store_true", help="only the screens of Screens.swift")
parser.add_argument("--half", type=int, choices=[1, 2], help="half of the checks, to run each on its own device at the same time")
options = parser.parse_args()

# A variable of a function hides the function of the same name in all of it, which shows only once it is called there.
with open(__file__) as source:
    table = symtable.symtable(source.read(), __file__, "exec")
functions = {child.get_name() for child in table.get_children() if child.get_type() == "function"}
for child in table.get_children():
    hidden = functions & {symbol.get_name() for symbol in child.get_symbols() if symbol.is_local() and not symbol.is_parameter()}
    assert not hidden, f"{child.get_name()}() has variables named like functions: {hidden}"

os.makedirs(options.out, exist_ok=True)
ADB = shutil.which("adb") or os.path.join(os.environ["ANDROID_HOME"], "platform-tools", "adb")
PACKAGE = options.package
failures = []
SAVED = "/sdcard/Download/tepui-device-test.txt"


def adb(*command, check=True, binary=False, timeout=120):
    full = [ADB] + (["-s", options.serial] if options.serial else []) + list(command)
    result = subprocess.run(full, capture_output=True, timeout=timeout)
    if check and result.returncode:
        raise RuntimeError(f"{' '.join(command)}: {result.stderr.decode()}{result.stdout.decode()}")
    return result.stdout if binary else result.stdout.decode(errors="replace").replace("\r", "")


def screenshot(*options):
    """The picture of the screen. An emulator can take forever over one, and make the next at once."""
    for _ in range(3):
        try:
            return adb("exec-out", "screencap", *options, binary=True, timeout=30)
        except subprocess.TimeoutExpired:
            print("      (a screenshot hung)", flush=True)
    raise RuntimeError("no screenshot in three tries")


#: The last reading of the screen, until something may have changed it. A reading takes seconds.
latest = []


def shell(command, **more):
    if re.match(r"input|am |cmd |monkey|settings", command):
        latest.clear()
    return adb("shell", command, **more)


#: "--windows" to see windows without the focus as well, such as suggestions. Not before Android 12.
which_windows = ""


def nodes():
    """What is on screen, or nothing if it is still moving."""
    shell(f"rm -f /sdcard/tepui.xml; uiautomator dump {which_windows} /sdcard/tepui.xml", check=False)
    text = shell("cat /sdcard/tepui.xml", check=False)
    try:
        return list(ET.fromstring(text[text.index("<?xml"):]).iter("node"))
    except (ValueError, ET.ParseError):
        return []


def find(text, seconds=15):
    """The first view whose text, or description, is or matches `text`."""
    began, readings = time.time(), 0
    screen = list(latest)
    while True:
        screen = screen or nodes()
        readings += bool(screen)
        latest[:] = screen
        for node in screen:
            if re.fullmatch(text, node.get("text") or "") or re.fullmatch(text, node.get("content-desc") or ""):
                return node
        screen = []
        # Reading the screen can take longer than all of `seconds` when the device is busy.
        waited = time.time() - began
        if waited > seconds and (readings >= 3 or waited > seconds + 60):
            return None


def seen_on_screen(name):
    """The texts on screen, for a message; also saves a screenshot."""
    name = re.sub(r"\W+", "-", name)
    with open(os.path.join(options.out, f"{name}.png"), "wb") as file:
        file.write(screenshot("-p"))
    return [node.get("text") for node in nodes() if node.get("text")]


def expect(what, text):
    if find(text) is not None:
        print(f"ok    {what}", flush=True)
        return
    print(f"FAIL  {what}: no {text!r} among {seen_on_screen(what)}", flush=True)
    failures.append(what)


def carry(item, target, x=None):
    (left, top, right, bottom), (x1, y1, x2, y2) = bounds(find(item)), bounds(find(target))
    if x: left = right = x1 = x2 = x
    shell(f"input draganddrop {(left + right) // 2} {(top + bottom) // 2} {(x1 + x2) // 2} {(y1 + y2) // 2} 1500")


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


def check(what, passed, found=""):
    """For what isn't a text on screen, such as a place or a color."""
    print(f"ok    {what}" if passed else f"FAIL  {what}: {found}", flush=True)
    if not passed:
        seen_on_screen(what)
        failures.append(what)


def wait_until(what, condition, seconds=15):
    end, passed = time.time() + seconds, False
    while not passed and time.time() < end:
        latest.clear()
        passed = condition()
    check(what, passed)


def bounds(node):
    return [int(n) for n in re.findall(r"\d+", node.get("bounds"))] if node is not None else [0, 0, 0, 0]


def control(kind, index=0, seconds=15):
    """The view of this Android class, as screen readers see it."""
    end = time.time() + seconds
    while True:
        latest[:] = latest or nodes()
        found = [node for node in latest if node.get("class", "").endswith("." + kind)]
        if len(found) > index:
            return found[index]
        latest.clear()
        if time.time() > end:
            raise RuntimeError(f"no {kind} {index}")


def touch(node, across=0.5, down=0.5, hold=0):
    left, top, right, bottom = bounds(node)
    x, y = int(left + (right - left) * across), int(top + (bottom - top) * down)
    shell(f"input swipe {x} {y} {x} {y} {hold}" if hold else f"input tap {x} {y}")


def show(name, text):
    """Opens one of Screens.swift and waits for a text on it."""
    follow(f"tepuitest://screen/{name}")
    if find(text, seconds=20) is None:
        raise RuntimeError(f"the screen {name} didn't open: {seen_on_screen(name)}")


class Picture:
    """What is on screen, as colors."""

    def __init__(self, places=None):
        self.take()
        if places:
            self.places = places
            return
        # The screen can't be read while something on it still moves.
        end = time.time() + 20
        while not latest and time.time() < end:
            latest[:] = nodes()
        self.places = {node.get("content-desc"): bounds(node) for node in latest}

    def take(self):
        data = screenshot()
        self.width, self.height = int.from_bytes(data[:4], "little"), int.from_bytes(data[4:8], "little")
        self.data = data[len(data) - self.width * self.height * 4:]

    def color(self, name, across, down):
        left, top, right, bottom = self.places.get(name, [0, 0, 0, 0])
        x, y = int(left + (right - left) * across), int(top + (bottom - top) * down)
        start = (y * self.width + x) * 4
        return tuple(self.data[start:start + 3])

    def at(self, name, across, down):
        red, green, blue = self.color(name, across, down)
        for color, matches in {
            "red": red > 200 and green < 60 and blue < 60, "blue": red < 60 and green < 60 and blue > 200,
            "green": red < 60 and green > 200 and blue < 60, "cyan": red < 60 and green > 200 and blue > 200, "white": min(red, green, blue) > 245, "gray": max(red, green, blue) - min(red, green, blue) < 12,
        }.items():
            if matches:
                return color
        return f"{red},{green},{blue}"

    def shows(self, what, name, *expected):
        """`expected`: how far across, how far down, and the color there."""
        wanted = [color for _, _, color in expected]
        found = [self.at(name, across, down) for across, down, _ in expected]
        # A slow emulator has a page's texts before it draws what is in them.
        end, first = time.time() + 5, found
        while found != wanted and time.time() < end:
            time.sleep(0.5)
            self.take()
            found = [self.at(name, across, down) for across, down, _ in expected]
        check(what, found == wanted, first if first == found else f"{first}, later {found}")


def stands_still(seconds=10):
    """Waits until two pictures of the screen are the same: a page can still be coming in when its texts are there."""
    end, last = time.time() + seconds, None
    while time.time() < end:
        now = screenshot()
        if now == last: break
        last = now
        time.sleep(0.3)
    latest.clear()


def window_dp():
    """The width and height of the screen in dp."""
    size = [int(n) for n in re.findall(r"(\d+)x(\d+)", shell("wm size"))[-1]]
    density = int(re.findall(r"\d+", shell("wm density"))[-1])
    return [n * 160 / density for n in size]


def keeps_on():
    """Whether the app's window keeps the screen on."""
    if SDK >= 30:
        return any("mHoldScreenWindow=" in line and f"{PACKAGE}/" in line for line in shell("dumpsys window").splitlines())
    # Android 9 names no window, but has the lock that the window manager takes for it.
    return any("SCREEN_BRIGHT_WAKE_LOCK" in line and "'WindowManager" in line for line in shell("dumpsys power").splitlines())


def back():
    shell("input keyevent BACK")


def start():
    shell(f"monkey --pct-syskeys 0 -p {PACKAGE} -c android.intent.category.LAUNCHER 1")


def follow(link):
    """What a browser does with a link that isn't a web page."""
    shell(f"am start -a android.intent.action.VIEW -c android.intent.category.BROWSABLE -d '{link}'")


def end_in_background():
    """As Android does when it needs the memory."""
    shell("input keyevent HOME")
    # Does nothing until Android counts the app as in the background, which takes a slow emulator a while.
    end = time.time() + 30
    while pid():
        if time.time() > end:
            raise RuntimeError("Android didn't end the app")
        time.sleep(2)
        shell(f"am kill {PACKAGE}")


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
    # Keys go nowhere before the field has the focus, which takes a slow emulator a while. Android 9 tells of a change
    # each time the cursor blinks, and the screen can't be read until that is over.
    def has_focus():
        if SDK < 29:
            return "mInputShown=true" in shell("dumpsys input_method")
        return any(node.get("focused") == "true" and "EditText" in node.get("class", "") for node in nodes())
    end = time.time() + 15
    while not has_focus():
        if time.time() > end:
            raise RuntimeError(f"the text field didn't get the focus among {seen_on_screen('focus')}")
    typed = "Abcdefghijklmnopqrstuvwxyz0123456789"
    shell(f"input text {typed}")
    if SDK < 29:
        shell("input keyevent ENTER")
    expect("every letter typed arrives", f"hello {typed}")
    # The field copies without Swift, as another app would. Older Androids can't press two keys.
    copies = SDK >= 31
    if copies:
        shell("input keycombination CTRL_LEFT A")
        time.sleep(1)  # A busy emulator gets both at once, and nothing is selected yet when it copies.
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
    if "mInputShown=true" in shell("dumpsys input_method"):  # it can come back with the rotation
        back()
    # The keyboard field may have scrolled the first lines away.
    expect("@State outlives rotation", "switch true")
    shell("settings put system user_rotation 0")
    time.sleep(2)

    # The system's own dialogs, which start in Downloads or in the last folder used.
    shell(f"rm -f {SAVED}")
    tap("Export")
    tap("(?i)save")
    # A slow dialog shows the button before it listens to it.
    if find("file saved", seconds=8) is None and find("(?i)save", seconds=1) is not None:
        tap("(?i)save")
    expect("fileExporter saves through the system's dialog", "file saved")
    if (content := shell(f"cat {SAVED}", check=False)) != "from the app":
        print(f"FAIL  the saved file has {content!r}", flush=True)
        failures.append("saved file")
    tap("Import")
    # A slow emulator loses a touch right after the system's own screen.
    if find(os.path.basename(SAVED), seconds=15) is None and find("Import", seconds=1) is not None:
        print("       (tapped twice)", flush=True)
        tap("Import")
    tap(os.path.basename(SAVED))
    # The dialog can still be listing what is there, and then loses the touch.
    if find("file from the app", seconds=8) is None and find(os.path.basename(SAVED), seconds=1) is not None:
        tap(os.path.basename(SAVED))
    expect("fileImporter reads what the person chose", "file from the app")
    shell(f"rm -f {SAVED}")

    tap("Sheet")
    # A slow emulator loses a touch right after the system's own screen. Without the sheet, Back would leave the app.
    if find("in the sheet", seconds=15) is None and find("Sheet", seconds=1) is not None:
        print("       (tapped twice)", flush=True)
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
    end_in_background()
    start()
    expect("@SceneStorage and settings outlive the end of the process", "saved 2 2 2 2 2")
    expect("@State doesn't", "taps 0")
    expect("scenePhase was reported", "phases.* background.* active")
    assert before != pid()
    screens()

    shell(f"am force-stop {PACKAGE}")
    start()
    expect("settings outlive a forced stop", r"saved \d 2 2 2 2")
    tap("Tap")
    expect("the app sets them again", r"saved \d 3 3 3 3")
    time.sleep(2)
    shell(f"am force-stop {PACKAGE}")
    start()
    expect("also those set just before, in front", r"saved \d 3 3 3 3")

    shell(f"am force-stop {PACKAGE}")
    follow("tepuitest://screen/tips")
    expect("a closed tip stays away after a forced stop", "tips closed none")

    shell(f"am force-stop {PACKAGE}")
    follow("tepuitest://cold")
    expect("a link starts the app", "links tepuitest://cold")
    # Android recreates the activity for a new language, which isn't in its configChanges.
    shell(f"cmd locale set-app-locales {PACKAGE} --locales fr-FR", check=False)
    time.sleep(2)
    expect("a link is delivered once", "links tepuitest://cold")


def is_emulator():
    return shell("getprop ro.kernel.qemu").strip() == "1" or shell("getprop ro.boot.qemu").strip() == "1"


def screens():
    halves = [screens_of_the_first_half, screens_of_the_second_half][slice(None) if options.half is None else slice(options.half - 1, options.half)]
    for half in halves:
        if SDK >= 29:
            half()
            continue
        # Without those that type, as the screen can't be read while a cursor blinks.
        parts = re.split(r"^(?=    show\()", inspect.getsource(half), flags=re.M)
        kept = [part for part in parts if not re.search(r'input text|EditText|tap\("draft"\)', part)]
        print(f"      ({len(parts) - len(kept)} screens with text fields are left out)", flush=True)
        exec("".join(kept) + f"\n{half.__name__}()", dict(globals()))


def screens_of_the_first_half():
    show("controls", "values .*")
    touch(control("Spinner"))
    tap("Pear")
    expect("a picker's menu chooses", "values Pear .*")
    tap("Week")
    expect("a segmented picker chooses", "values Pear Week .*")
    left, top, right, bottom = bounds(control("SeekBar"))
    y = (top + bottom) // 2
    shell(f"input swipe {left + (right - left) // 4} {y} {left + (right - left) * 3 // 4} {y} 600")
    expect("a slider follows the finger", r"volume (6|7|8)\d")
    tap("Increment")
    tap("Increment")
    expect("a stepper stops at the end of its range", "values Pear Week 1 .*")
    check("progress and gauges are shown", control("ProgressBar", 1) is not None)
    field = control("EditText", 1)
    touch(field)
    time.sleep(1)
    shell("input text abc")
    shell("input keyevent ENTER")
    expect("a secure field takes text, and Return submits it", "values Pear Week 1 3 yes")
    hidden = []
    for _ in range(10):  # A reading is empty while the screen still changes.
        hidden = [node for node in nodes() if node.get("password") == "true"]
        if hidden:
            break
    check("a secure field hides what it has", hidden)
    if "mInputShown=true" in shell("dumpsys input_method"):
        back()
    tap("Notes")
    time.sleep(1)
    shell("input text first")
    expect("a text editor takes text", "notes first")
    if "mInputShown=true" in shell("dumpsys input_method"):
        back()

    show("dates", "days 0")
    tap("May 10, 2024")
    tap(".*May 15, 2024.*")
    tap("OK")
    expect("a date picker's dialog chooses", "day 15 month 5")
    tap("9")
    tap("20")
    expect("a multi-date picker chooses days", "days 2")
    tap("9")
    expect("a multi-date picker takes a day back", "days 1")

    show("state", "observable 0 a")
    expect("preferences reach the container", "sum 3")
    expect("onAppear runs", "log appeared")
    tap("Count")
    expect("@Observable changes update the views", "observable 1 a")
    tap("Increment")
    expect("@Bindable changes the model", "observable 2 a")
    tap("Count old")
    expect("@StateObject and @ObservedObject update the views", "object 1 received 10")
    expect("@EnvironmentObject updates the views", "environment 1")
    tap("Remove part")
    expect("onDisappear runs", "log appeared disappeared")

    show("rowMenus", "chosen none")
    tap("pick Ben")
    expect("a row with a menu is selected by a tap", "chosen Ben")
    touch(find("pick Ada"), hold=900)
    tap("Remove")
    expect("a selection menu is about the row it was opened on", "did remove Ada")
    check("holding a row doesn't select it", find("chosen Ben") is not None)
    tap("open Di")
    expect("a tap does the primary action", "did open Di")

    show("lists", "rows Ada,Ben,Cy")
    expect("a badge is shown", "7")
    check("a large title is under the bar", bounds(find("Names"))[1] >= bounds(find("Edit"))[3])
    touch(find("Hold me"), hold=900)
    tap("Copy it")
    expect("a context menu opens and acts", "action copied")
    touch(find("Hold me"), hold=900)
    tap("Copy it")
    check("and again", find("Copy it", seconds=1) is None)
    _, top, _, bottom = bounds(find("Swipe me"))
    y = (top + bottom) // 2
    shell(f"input swipe 900 {y} 60 {y} 300")
    expect("a row that is swiped away does its action", "action tossed")
    tap("Edit")
    tap("Delete")
    expect("EditButton and onDelete take a row out", "rows Ben,Cy")
    tap("Done")
    touch(find("Press long"), hold=900)
    expect("a long press is recognized", "action pressed")

    show("listDetails", "trees Oak,Elm,Ash")
    gap = bounds(find("lower"))[1] - bounds(find("upper"))[3]
    height = bounds(find("upper"))[3] - bounds(find("upper"))[1]
    check("rows of a section are as far apart as asked", gap > height * 0.6, (gap, height))
    left, _, right, _ = bounds(find("upper"))
    check("a color fills its row", right - left > height * 6, (left, right))
    tap("Add 0")
    expect("a section's actions are its last row", "Add 1")
    tap("Edit")
    tap("Delete")
    expect("a list over a binding deletes from it", "trees Elm,Ash")
    tap("↓")
    expect("and moves in it", "trees Ash,Elm")
    tap("Done")

    show("picks", "One")
    tap("Two")
    tap("Three")
    expect("several tagged rows can be selected", r"picks \[1, 2, 3\]")
    tap("One")
    expect("a second tap takes a row out", r"picks \[2, 3\]")

    show("chat", "Say more")
    expect("a list starts at its anchor", "message 99")
    tap("Say more")
    expect("a list stays at its anchor", "message 100")

    show("anchors", "line 0")
    check("content smaller than its scroll view is where it is aligned", bounds(find("line 1"))[1] > bounds(find("Add lines"))[3] + 600)
    tap("Add lines")
    time.sleep(1)
    check("a scroll view follows its end from there", find("line 61") is not None and find("line 0", seconds=1) is None)
    tap("Another")
    time.sleep(1)
    check("a scroll view starts at the top without an anchor for that", find("other 0") is not None and find("other 61", seconds=1) is None)
    tap("Add lines")
    time.sleep(1)
    check("and stays there as it grows", find("other 0") is not None and find("other 121", seconds=1) is None)

    show("columns", "Plants")
    check("a split view starts with the sidebar on a phone", find("this is .*", seconds=1) is None)
    tap("Fern")
    expect("a selection shows the detail on a phone", "this is Fern")
    tap("More")
    expect("a link in the detail pushes", "more about it")
    back()
    expect("Back leaves the page", "this is Fern")
    back()
    expect("Back leaves the detail", "Plants")
    tap("Fern")
    expect("a row can be picked again", "this is Fern")

    show("menus", "garden")
    check("a NavigationView shows its first view on a phone", find("the second column", seconds=1) is None)
    if min(window_dp()) < 500 or window_dp()[0] < 600:
        check("a small window has no menu bar", find("Garden", seconds=1) is None)
        if SDK >= 31:
            shell("input keycombination CTRL_LEFT W")
            expect("the shortcut of a CommandMenu's button acts without it", "garden watered")
    else:
        tap("Garden")
        tap("Water")
        expect("a CommandMenu's button acts", "garden watered")
        tap("File")
        tap("Plant")
        expect("a CommandGroup's button acts", "garden watered planted")
    tap("Freeze")
    expect("an AlertScene is shown", "Frost")
    tap("Cover")
    expect("its button acts", "garden.* covered")
    tap("Open bed")
    expect("openWindow shows the window for a value", "bed 4")
    tap("bed 4")
    expect("which can change it", "bed 5")
    back()
    tap("Open almanac")
    expect("openWindow shows a Window", "moon phases")
    back()
    tap("Open settings")
    expect("openSettings shows Settings", "watering times")
    back()
    tap("Preferences")
    expect("a SettingsLink shows Settings", "watering times")
    back()
    tap("Beds")
    expect("a link in a NavigationView pushes", "four beds")

    show("paths", "depth 0")
    tap("Go deep")
    expect("appending to a NavigationPath pushes", "word two")
    back()
    expect("Back takes the last value off the path", "number 1")
    check("a page has a Back button", find("Back", seconds=2) is not None)
    back()
    expect("Back empties the path", "depth 0")
    tap("By value")
    expect("a value finds its navigationDestination", "number 3")
    check("a page can hide its Back button", find("Back", seconds=1) is None)
    back()
    expect("and the system's Back still goes back", "depth 0")
    tap("Go deep")
    tap("To the root")
    expect("an empty path goes to the root", "depth 0")

    show("tree", "refreshed 0 pressed 0")
    check("an outline starts closed", find("leaf", seconds=1) is None)
    tap("root")
    expect("an outline opens", "leaf")
    expect("a group's views are rows", "also in it")
    tap("Shout")
    expect("a ViewModifier has state", "shouted 1")
    picture = Picture()
    picture.shows("an app's ButtonStyle draws the button", "wide button", (0.03, 0.1, "red"), (0.97, 0.9, "red"))
    left, top, right, bottom = picture.places["wide button"]
    x, y = (left + right) // 2, (top + bottom) // 2
    held = threading.Thread(target=shell, args=(f"input swipe {x} {y} {x} {y} 5000",))
    held.start()
    time.sleep(2)
    Picture(picture.places).shows("an app's ButtonStyle knows when it is pressed", "wide button", (0.03, 0.1, "blue"))
    held.join()
    expect("a button with a style of the app acts", "refreshed 0 pressed 1")
    Picture(picture.places).shows("and when it is released", "wide button", (0.03, 0.1, "red"))
    shell("input swipe 500 500 500 1500 400")
    expect("pulling down refreshes", "refreshed 1 pressed 1")

    show("services", "keys")
    expect("@FocusedValue reads what a view offers", "focused the note")
    tap("draft")
    tap("Change focused")
    expect("@FocusedBinding changes the focused view's value", "note changed")
    if "mInputShown=true" in shell("dumpsys input_method"):
        back()
    tap("Take keys")
    time.sleep(1)
    shell("input keyevent DPAD_DOWN")
    expect("onKeyPress gets a key", "keys down")
    shell("input keyevent DPAD_DOWN")
    expect("a key that was handled doesn't move the focus", "keys down down")
    shell("input keyevent TAB")
    shell("input keyevent DPAD_DOWN")
    expect("Tab goes to a view that is only focusable", "focusable alone down")
    left, top, right, bottom = bounds(find("Explained"))
    x, y = (left + right) // 2, (top + bottom) // 2
    # The tooltip is there while the finger is.
    held = threading.Thread(target=shell, args=(f"input swipe {x} {y} {x} {y} 8000",))
    before = Picture()
    held.start()
    time.sleep(2)
    if SDK >= 30:
        latest.clear()
        expect("help shows as a tooltip", "what it is for")
    else:
        # The list of what is on screen leaves out windows like the tooltip's there: look for its box.
        during = Picture(before.places)
        above = [(py * during.width + px) * 4 for py in range(top - 120, top, 6) for px in range(x - 90, x + 90, 6)]
        changed = sum(before.data[at:at + 3] != during.data[at:at + 3] for at in above)
        check("help shows as a tooltip", changed > 60, f"{changed} of {len(above)} places above the button changed")
    held.join()
    tap("Send it")
    end = time.time() + 15
    while not (shared := re.search(r"mCurrentFocus=.*(Chooser|Resolver)", shell("dumpsys window"))) and time.time() < end:
        time.sleep(1)
    check("ShareLink opens the share sheet", shared is not None)
    back()

    # emulator.sh turns animations off, and then nothing moves. A real device keeps its settings.
    if is_emulator():
        shell("settings put global animator_duration_scale 1")
    show("effects", "page 0")
    places = Picture().places
    picture = Picture(places)
    picture.shows("visualEffect moves by the view's own size", "effect", (0.05, 0.5, "white"), (0.45, 0.5, "red"))
    left, top, right, bottom = places["circular"]
    check("a circular progress view is round", abs((right - left) - (bottom - top)) < 8, places["circular"])
    left, top, right, bottom = places["linear"]
    check("a linear progress view is wide", right - left > 5 * (bottom - top), places["linear"])
    check("ignoresSafeArea reaches the edge of the screen", places["everywhere"][1] == 0, places["everywhere"])
    tap("Show")
    time.sleep(2.5)
    Picture(places).shows("a transition moves the view in", "arrives", (0.05, 0.5, "red"), (0.95, 0.5, "white"))
    end = time.time() + 30
    while Picture(places).at("arrives", 0.95, 0.5) != "red" and time.time() < end:
        time.sleep(1)
    Picture(places).shows("a transition ends in place", "arrives", (0.95, 0.5, "red"))
    tap("Show")
    time.sleep(2.5)
    Picture(places).shows("a transition moves a removed view out", "arrives", (0.05, 0.5, "red"), (0.95, 0.5, "white"))
    end = time.time() + 30
    while Picture(places).at("arrives", 0.05, 0.5) != "white" and time.time() < end:
        time.sleep(1)
    Picture(places).shows("a removed view is gone in the end", "arrives", (0.05, 0.5, "white"))
    tap("Match")
    time.sleep(2.5)
    picture = Picture(places)
    picture.shows("matchedGeometryEffect moves from the old view", "matched", (0.97, 0.5, "white"), (0.03, 0.5, "white"))
    if is_emulator():
        # The setting is changed while the app is in the background.
        shell("settings put global animator_duration_scale 0")
        shell(f"am force-stop {PACKAGE}")
        follow("tepuitest://screen/effects")
        expect("the screen opens without animations", "page 0")
        shell("input keyevent HOME")
        time.sleep(3)
        shell("settings put global animator_duration_scale 1")
        follow("tepuitest://screen/effects")
        expect("the app comes back", "page 0")
        places = Picture().places
        tap("Match")
        time.sleep(2.5)
        Picture(places).shows("views move again once animations are on", "matched", (0.97, 0.5, "white"), (0.03, 0.5, "white"))
        shell("settings put global animator_duration_scale 0")
    left, top, right, bottom = bounds(find("first page"))
    y = (top + bottom) // 2
    shell(f"input swipe 900 {y} 150 {y} 200")
    expect("pages of a TabView can be swiped", "page 1")

    show("gradients", "gradients")
    picture = Picture()
    for name in ("painted text", "painted symbol", "painted shape"):
        picture.shows(f"a gradient colors the {name}", name, (0.26, 0.5, "red"), (0.74, 0.5, "blue"))

    show("clocks", "clocks")
    first = find(r"Left 1:0\d:\d\d").get("text")
    latest.clear()
    time.sleep(1.2)
    second = find(r"Left 1:0\d:\d\d").get("text")
    check("a text counts down by itself", second < first, f"{first}, {second}")
    expect("a stopwatch shows hours", r"01:00:\d\d")
    expect("a date's style says how far it is", "1 day, 1 hr")
    expect("an offset has years and months", "1 year, 3 months")
    expect("a reference is relative", "2 hours ago|yesterday")
    expect("a progress view shows the time left", r"0:\d\d")

    show("control-styles", "did nothing")
    tap("Edit")
    tap("Copy")
    expect("a control group can be a menu", "did copy")
    expect("a plain text editor shows its text", "a plain note")
    check("pages without dots have none", find("Page 2", seconds=2) is None, "a dot")
    left, top, right, bottom = bounds(find("first card"))
    y = (top + bottom) // 2
    shell(f"input swipe 900 {y} 150 {y} 200")
    expect("pages without a selection can be swiped", "second card")
    first, second = bounds(find("primary")), bounds(find("secondary"))
    check("an arrangement puts its views next to each other", first[2] <= second[0] and first[1] == second[1], f"{first} {second}")

    show("styles", "opened nothing")
    expect("Markdown in a Text is shown", r"Hi \*Ann\*, read this now")
    tap("the whole text is a link")
    expect("a link in a Text goes through openURL", "opened app://whole")
    picture = Picture()
    halves = [{picture.at("two colors", (left + x) / 100, y / 40) for x in range(1, 49) for y in range(40)} for left in (0, 50)]
    check("Text + Text has the colors of both", "red" in halves[0] and "blue" not in halves[0]
          and "blue" in halves[1] and "red" not in halves[1], halves)

    show("covers", "closed 0")
    expect("ContentUnavailableView is shown", "Nothing here")
    tap("Cover")
    tap("Close cover")
    expect("a full screen cover opens, and dismiss closes it", "closed 1")
    tap("Bare menu")
    tap("Set it")
    expect("a menu without a border opens and acts", "closed 10")
    tap("Inspect")
    expect("an inspector opens", "in the inspector")

    show("scrolling", "scrolled 0 of [1-9][0-9]*")
    expect("a scroll view starts at its top", "line 0")
    expect("onScrollVisibilityChange tells that a view is there", ".* top true")
    expect("a representation is read instead of a view", "three of five stars")
    check("and the view isn't", find("stars", seconds=1) is None)
    shell("input swipe 500 1500 500 700 600")
    expect("onScrollPhaseChange tells when scrolling starts and ends", "phase idle after [2468]")
    _, top, _, bottom = bounds(find("tile 1"))
    end = bounds(find("tile 2"))[2]
    shell(f"input swipe {end} {(top + bottom) // 2} {end * 2 // 5} {(top + bottom) // 2} 900")
    time.sleep(1)
    expect("a scroll view stops at a view", "across [1-9]00 .*")
    expect("onScrollTargetVisibilityChange tells what shows at first", "steps 0 from 0")
    _, top, _, bottom = bounds(find("step 1"))
    shell(f"input swipe {end} {(top + bottom) // 2} {end * 3 // 4} {(top + bottom) // 2} 900")
    # Of the tile that starts at 200, half has gone at 250.
    expect("a scroll target behavior of the app's own says where to stop", "steps 250 from 3")
    expect("onScrollVisibilityChange tells that a view has left", ".* top false")
    expect("onScrollGeometryChange follows the finger", "scrolled [1-9][0-9]+ of [1-9][0-9]*")

    show("form", "Main color")
    starts = [bounds(find(control))[0] for control in ("1.2", "Look", "Ada", "Red")]
    end = bounds(find("Version"))[2]
    check("the controls of a form with columns start together", max(starts) - min(starts) <= 60 and 0 < min(starts) - end < 60, (starts, end))
    expect("a toggle shows the label it was given", "Built label")
    check("a hidden label isn't shown", not {"Hidden toggle", "Hidden stepper"} & {node.get("text") for node in nodes()})
    check("but it still names the control", None not in (find("Hidden toggle", seconds=2), find("Hidden stepper", seconds=2)))

    show("several", "Toggle more")
    tap("Toggle more")
    expect("several views in a window are all shown", "second view")
    check("and are stacked", bounds(find("second view"))[1] >= bounds(find("Toggle more"))[3])
    tap("Open sheet")
    expect("a sheet shows its first view", "sheet one")
    expect("and its second", "sheet two")
    back()
    tap("Toggle more")
    check("one of them goes away again", find("second view", seconds=1) is None and find("Toggle more") is not None)

    show("search", r"query \[\]")
    check("suggestions wait for the search field", find("try pear", seconds=1) is None)
    tap("Find fruit")
    expect("a search field in use shows its suggestions", "try apple")
    tap("try pear")
    expect("a suggestion completes the search", r"query \[pear\]")
    check("and the suggestions go away", find("try apple", seconds=1) is None)

    show("rows", "line 3")
    stands_still()
    picture = Picture({node.get("text"): bounds(node) for node in nodes()})
    # Beside the texts.
    cells, lines = ([picture.color(f"{what} {row}", 1.2, 0.5) for row in range(4)] for what in ("cell", "line"))
    check("every other row of a table has a tint", cells[0] == cells[2] != cells[1] == cells[3], cells)
    check("every other row of a list has a tint", lines[0] == lines[2] != lines[1] == lines[3], lines)

    lefts = [picture.places.get(text, [0])[0] for text in ("at the edge", "line 0", "far in")]
    check("listRowInsets replaces the list's own", lefts[0] == 0 < lefts[1] < lefts[2], lefts)

    for text in ("backed 0", "backed 1"):
        left, top, right, bottom = picture.places.get(text, [0, 0, 0, 0])
        picture.places[f"row of {text}"] = [0, top, picture.width, bottom]
        picture.shows("a view is behind each row, from edge to edge", f"row of {text}", (0.01, 0.5, "red"), (0.99, 0.5, "blue"))

    show("backgrounds", "in front")
    stands_still()
    picture = Picture({node.get("text"): bounds(node) for node in nodes()})
    left, top, right, bottom = picture.places.get("in front", [0, 0, 0, 0])
    picture.places["line of in front"] = [0, top, picture.width, bottom]
    picture.shows("containerBackground is behind the whole page", "line of in front", (0.01, 0.5, "blue"), (0.99, 0.5, "blue"))
    for badge, is_loud in (("41", True), ("42", False)):
        left, top, right, bottom = picture.places.get(badge, [0, 0, 0, 0])
        picture.places["beside " + badge] = [left - 5, top, left, bottom]
        red, green, blue = picture.color("beside " + badge, 0, 0.5)
        check("badgeProminence chooses between a red badge and plain text", (red - green > 80) == is_loud and left > 0, (red, green, blue))

    show("tips", "tips open none")
    check("a tip waits for its rule", find("Hold to sort", seconds=1) is None)
    tap("Get ready")
    expect("a tip shows when its rule is met", "Then drag")
    tap("Close")
    expect("a popover tip opens by itself", "There is more")
    tap("Learn")  # The page can be read again once the popover is gone.
    expect("a tip closes, and the action of another is told", "tips closed learn")

    show("map", "map none still start")
    find("Falls")
    time.sleep(1)  # The tiles come after the marker.
    left, top, right, bottom = bounds(find("Falls", seconds=20))
    dp = int(re.findall(r"\d+", shell("wm density"))[-1]) / 160
    middle = (left + right) / 2
    # The balloon is 30 dp wide and ends just above the title.
    picture = Picture({"marker": [middle - 100 * dp, top - 40 * dp, middle + 100 * dp, top]})
    picture.shows("a map shows its tiles and a marker", "marker", (0.45, 0.35, "blue"), (0.5, 0.45, "white"), (0.2, 0.5, "cyan"), (0.8, 0.5, "cyan"))
    # The map is 300 dp wide and high, and its tiles are larger.
    whole = Picture({"map": [middle - 150 * dp, top - 150 * dp, middle + 150 * dp, top + 150 * dp]})
    whole.shows("map tiles larger than the map meet", "map", *[
        (x, y, "cyan") for step in range(1, 24) for x, y in ((0.03, step / 25), (step / 25, 0.03), (0.97, step / 25 * 0.9), (step / 25, 0.8))])
    shell(f"input tap {int(middle)} {int(top - 22 * dp)}")
    expect("a marker can be chosen", "map falls still start")
    shell(f"input swipe {int(middle + 80 * dp)} {int(top + 60 * dp)} {int(middle - 80 * dp)} {int(top + 60 * dp)} 400")
    expect("dragging moves the map", "map falls moved east")
    credit = find("© Test maps", seconds=5)
    check("the credit of the map's makers is on it", credit is not None)
    check("a link is as large as its label", credit is not None and bounds(credit)[3] - bounds(credit)[1] < 30 * dp)

    show("files", "folder none")
    tap("Pick either")
    time.sleep(3)
    check("an importer of files and folders asks for a file", "documentsui" in shell("dumpsys window | grep mCurrentFocus"))
    shell("input keyevent 4")
    if find("either cancelled", seconds=3) is None:
        shell("input keyevent 4")  # the first closed a drawer
    expect("and it can be cancelled", "either cancelled")
    if SDK >= 30:
        # The dialog says other things before. The scorecard can't name this check: it wants its
        # checks from every version that CI runs.
        folder = "/sdcard/Download/tepui-folder"
        shell(f"rm -rf {folder}; mkdir -p {folder}/inner; echo a > {folder}/a.txt; echo b > {folder}/inner/b.txt")
        tap("Pick folder")
        # Where it opens depends on the system, and it may take long to list what is there.
        for _ in range(15):
            if find("tepui-folder", seconds=2) is not None:
                break
            step = find("Downloads?", seconds=1)
            if step is None:
                step = find("(?i)show roots", seconds=1)
            if step is not None:
                touch(step)
        tap("tepui-folder")
        tap("(?i)use this folder")
        tap("(?i)allow")
        expect("fileImporter reads a folder", "folder tepui-folder: a.txt inner inner/b.txt")
        shell(f"rm -rf {folder}")

    show("layers", "typed ")
    touch(find("Layered"))
    time.sleep(1)
    for letter in "abc":
        shell(f"input text {letter}")
        time.sleep(0.4)
    expect("a ZStack gets a view under the others", "below")
    expect("and the field over it keeps the focus", "typed abc")
    if "mInputShown=true" in shell("dumpsys input_method"):
        back()

    show("places", "line -1")
    expect("a scroll position starts as the app's", "place -1 by app at 0")
    for row in ("a3", "b3"):
        left, top, right, bottom = bounds(find(row))
        shell(f"input swipe {(left + right) // 2} {bottom} {(left + right) // 2} {max(bottom - 500, 60)} 900")
        time.sleep(1)
    expect("scrollPosition(id:) follows the finger", "line [1-9][0-9]*")
    expect("ScrollPosition follows the finger", "place [1-9][0-9]* by user at [1-9][0-9]*")
    time.sleep(1)
    tap("Line 60")
    tap("Point 500")
    time.sleep(2)
    expect("scrollPosition(id:) goes to a view", "a60")
    expect("and stays what the app set", "line 60")
    expect("ScrollPosition goes to a point", "place -1 by app at (499|500|501)")

    show("drawing", "tenths .*")
    time.sleep(1)
    picture = Picture()
    picture.shows("colors and foreground styles fill", "color", (0.5, 0.5, "red"))
    picture.shows("a shape has its foreground style", "style", (0.5, 0.5, "blue"))
    picture.shows("tint colors what is inside", "tint", (0.5, 0.5, "blue"))
    picture.shows("opacity lets the background through", "opacity", (0.5, 0.5, "gray"))
    picture.shows("a linear gradient runs across", "linear", (0.02, 0.5, "red"), (0.98, 0.5, "blue"))
    picture.shows("a radial gradient runs outward", "radial", (0.5, 0.5, "red"), (0.03, 0.05, "blue"))
    picture.shows("an angular gradient goes around", "angular", (0.95, 0.56, "red"), (0.95, 0.44, "blue"))
    picture.shows("a gradient colors an outline", "lineRing", (0.06, 0.5, "red"), (0.94, 0.5, "blue"), (0.5, 0.5, "white"))
    picture.shows("an angular gradient colors an outline", "sweepRing", (0.95, 0.56, "red"), (0.95, 0.44, "blue"), (0.5, 0.5, "white"))
    picture.shows("an elliptical gradient is as wide as its view", "elliptical", (0.5, 0.5, "red"), (0.97, 0.5, "blue"), (0.5, 0.95, "blue"))
    picture.shows("half a sweep leaves its last and first colors", "halfSweep", (0.9, 0.55, "red"), (0.1, 0.45, "blue"), (0.45, 0.1, "blue"), (0.6, 0.1, "red"))
    picture.shows("an inset shape is smaller", "inset", (0.5, 0.5, "red"), (0.08, 0.5, "white"))
    picture.shows("an even-odd fill leaves a round hole", "roundHole", (0.1, 0.5, "red"), (0.5, 0.5, "white"))
    picture.shows("an even-odd fill leaves holes", "hole", (0.1, 0.5, "red"), (0.5, 0.5, "white"))
    picture.shows("a shape may be outside of its frame", "beside", (1.15, 0.5, "blue"), (0.5, 0.5, "white"))
    picture.shows("a mesh gradient has its corners' colors", "mesh", (0.03, 0.5, "red"), (0.97, 0.5, "blue"))
    picture.shows("a mesh gradient follows its points, in a shape", "meshCircle", (0.24, 0.5, "blue"), (0.8, 0.5, "red"), (0.04, 0.08, "white"))
    picture.shows("tiles of an image repeat", "tiles", (2.5 / 60, 0.5, "red"), (7.5 / 60, 0.5, "blue"), (52.5 / 60, 0.5, "red"), (57.5 / 60, 0.5, "blue"))
    picture.shows("the caps of an image keep their size", "caps", (2.5 / 60, 0.5, "red"), (42 / 60, 0.5, "blue"), (0.95, 0.5, "blue"))
    picture.shows("a resizable image is stretched", "plain", (0.05, 0.05, "red"), (0.45, 0.95, "red"), (0.55, 0.05, "blue"), (0.95, 0.95, "blue"))
    picture.shows("an image paints a shape", "paint", (25 / 60, 0.5, "red"), (35 / 60, 0.5, "blue"), (0.03, 0.05, "white"))
    dp = int(re.findall(r"\d+", shell("wm density"))[-1]) / 160
    picture.shows("an asset is drawn", "asset", (0.5, 0.5, "red"))
    picture.shows("an asset has another file in the dark", "darkAsset", (0.5, 0.5, "blue"))
    picture.shows("a template image has the foreground color", "template", (0.5, 0.5, "blue"))
    picture.shows("an asset is drawn in a text", "assetText", (0.5, 0.5, "red"))
    for name, size in (("natural", 10), ("naturalFile", 20), ("asset", 20), ("darkAsset", 20), ("template", 20)):
        left, top, right, bottom = bounds(find(name))
        check(f"an image is as large as its pixels, {name}", abs(right - left - size * dp) < 3 and abs(bottom - top - size * dp) < 3, (right - left, dp))
    picture.shows("a canvas draws", "canvas", (0.25, 0.5, "red"), (0.75, 0.5, "white"))
    picture.shows("a canvas stretches an image, and a copy of its context moves alone", "stretched", (0.05, 0.1, "red"), (0.45, 0.9, "red"), (0.55, 0.1, "blue"), (0.95, 0.9, "blue"))
    picture.shows("an image in a canvas has its own size around its point", "centered", (0.4, 0.5, "red"), (0.6, 0.5, "blue"), (0.25, 0.5, "white"), (0.5, 0.15, "white"))
    at = lambda points: 0.5 + points / 60  # from the middle of its 60 points, and the image has 20 pixels as 20 points
    picture.shows("a text has images", "inText", (at(-15), 0.5, "red"), (at(-5), 0.5, "blue"), (at(5), 0.5, "red"), (at(15), 0.5, "blue"))
    picture.shows("a symbol in a text has its color", "symbolText", (0.5, 0.5, "blue"), (0.35, 0.5, "blue"), (0.65, 0.5, "blue"))
    picture.shows("clipShape cuts to a circle", "clip", (0.5, 0.5, "red"), (0.1, 0.5, "white"), (0.2, 0.05, "white"))
    picture.shows("clipShape cuts to an app's own shape", "cut", (0.5, 0.6, "red"), (0.1, 0.2, "white"), (0.9, 0.2, "white"))
    picture.shows("a mask cuts a view", "mask", (0.25, 0.5, "red"), (0.75, 0.5, "white"))
    picture.shows("colorInvert turns red into cyan", "inverted", (0.5, 0.5, "cyan"))
    picture.shows("blendMode multiplies colors", "blended", (0.5, 0.5, "blue"))
    picture.shows("grayscale takes the color", "gray", (0.5, 0.5, "gray"))
    picture.shows("a redacted text is a bar", "redacted", (0.5, 0.5, "gray"))
    picture.shows("a grid's columns are as wide as their widest cell", "grid", (0.75, 0.17, "red"), (0.5, 0.5, "white"))
    picture.shows("grid cells are aligned and span columns", "grid", (0.95, 0.5, "blue"), (0.85, 0.5, "white"), (0.9, 0.83, "blue"))
    picture.shows("alignmentGuide moves a view", "guided", (0.83, 0.5, "red"), (0.2, 0.5, "white"))
    picture.shows("rotation3DEffect turns a view edge on", "spun", (0.5, 0.5, "red"), (0.12, 0.5, "white"), (0.88, 0.5, "white"))
    picture.shows("a border lies at the edge", "border", (0.04, 0.5, "blue"), (0.5, 0.5, "white"))
    picture.shows("an overlay is on top, where it is aligned", "overlay", (0.9, 0.5, "blue"), (0.3, 0.5, "white"))
    (_, top, _, bottom), (_, moved, _, _) = picture.places["shadow"], picture.places["transform"]
    check("transformEffect moves", abs(moved - top - (bottom - top) * 15 / 40) < 4, (top, bottom, moved))
    picture.shows("an app's own shape is drawn", "custom", (0.5, 0.6, "red"), (0.1, 0.2, "white"), (0.9, 0.2, "white"))
    picture.shows("a shape inherits the foreground style", "inherited", (0.5, 0.6, "blue"), (0.1, 0.2, "white"))
    picture.shows("a trimmed ring is part of a circle", "ring", (0.5, 0.92, "blue"), (0.5, 0.08, "white"), (0.5, 0.5, "white"))
    picture.shows("a pie slice is the right one", "slice", (0.6, 0.7, "red"), (0.4, 0.3, "white"))
    # Turned around its top left corner, it hangs from there, to the left of where it was.
    picture.shows("rotation keeps its anchor", "turned", (-0.15, 1.5, "red"), (0.5, 0.5, "white"))
    picture.shows("a shadow is outside of its view, where it was moved to", "shadow", (0.5, 0.5, "white"), (0.5, -0.12, "white"), (0.5, 1.1, "gray"))
    first = find("tenths .*").get("text")
    time.sleep(1.5)
    latest.clear()
    check("a timeline goes on", find("tenths .*").get("text") != first)

    show("charts", "picked nothing")
    time.sleep(1)
    picture = Picture()
    picture.shows("a chart stacks the bars of one place", "stacked", (0.27, 0.75, "red"), (0.27, 0.25, "blue"), (0.73, 0.25, "red"), (0.5, 0.5, "white"))
    picture.shows("bars with a category on y lie", "lying", (0.85, 0.28, "red"), (0.3, 0.75, "blue"), (0.85, 0.75, "white"))
    left, top, right, bottom = picture.places["fruits"]
    adb("shell", "input", "tap", str(int(left + (right - left) * 0.65)), str((top + bottom) // 2))
    check("a tap on a chart's overlay finds the value there", find("picked Pear", seconds=5) is not None, seen_on_screen("picked"))

    show("chartTouch", "place 20")
    time.sleep(1)
    picture = Picture()
    picture.shows("a chart starts scrolled to where the app wants it", "scrolling", (0.2, 0.6, "red"), (0.8, 0.6, "blue"))
    picture.shows("the plot of a function covers the axis", "function", (0.25, 0.4, "white"), (0.75, 0.4, "red"))
    left, top, right, bottom = picture.places["scrolling"]
    y, width = (top + bottom) // 2, right - left
    shell(f"input swipe {right - width // 5} {y} {left + width // 5} {y} 900")
    check("a chart tells how far it is scrolled, and stops at round values", find("place (25|30)", seconds=8) is not None, seen_on_screen("place"))
    tap("Go to 5")
    time.sleep(1.5)
    Picture(picture.places).shows("a chart scrolls to a value", "scrolling", (0.2, 0.6, "blue"), (0.8, 0.6, "red"))
    left, top, right, bottom = picture.places["values"]
    x, y = left + (right - left) // 2, (top + bottom) // 2
    shell(f"input swipe {x} {y} {x} {y} 1000")
    expect("holding a chart selects a value until the finger is gone", "value 5 and gone")
    left, top, right, bottom = picture.places["ranges"]
    y, width = (top + bottom) // 2, right - left
    shell(f"input draganddrop {left + width // 4} {y} {left + width * 3 // 4} {y} 1200")
    expect("holding and dragging selects a range", "range [23] to [78]")
    shell(f"input tap {left + width // 2} {y}")
    expect("a tap takes the range back", "range nothing")

    show("sliders", "level 8")
    time.sleep(1)
    picture = Picture()
    filled = [picture.at("neutral", part, 0.5) == "red" for part in (0.2, 0.6, 0.75, 0.95)]
    check("a slider is filled from its neutral value", filled == [False, True, True, False], filled)
    for label in ("lo", "hi", "Five"):
        check(f"a slider shows its label {label}", find(label) is not None, seen_on_screen(label))
    left, top, right, bottom = bounds(find("steps"))
    y, width = (top + bottom) // 2, right - left
    shell(f"input swipe {left + width // 5} {y} {left + width * 7 // 10} {y} 600")
    expect("a slider stops at its steps and tells when it is held", "steps 0.75 begin end ")
    left, top, right, bottom = picture.places["neutral"]
    y, width = (top + bottom) // 2, right - left
    shell(f"input swipe {left + width * 8 // 10} {y} {left + width // 8} {y} 600")
    expect("a slider stays in what can be chosen", "level 2")
    tap("More")
    expect("a button that repeats answers a tap once", "count 1")
    left, top, right, bottom = bounds(find("More"))
    x, y = (left + right) // 2, (top + bottom) // 2
    shell(f"input swipe {x} {y} {x} {y} 1500")
    expect("a held button repeats", r"count ([5-9]|1\d)")

    show("reorder", "rows Ape Bee Cat")
    carry("One", "Four")
    expect("an item of a grid is dragged to another place", "cells Two Three Four One")
    carry("Ape", "Cat", x=600)  # beside the words
    expect("a row with onMove is dragged to another place", "rows Bee Cat Ape")
    tap("Bee")
    expect("a tap still selects a row that can be dragged", "chosen Bee")

    show("dragItems", "got nothing")
    carry("card 2", "drop here")
    check("an item that its container doesn't have can't be dragged", find("drag none") is not None)
    carry("card 1", "not here")
    expect("a drop that is forbidden is cancelled", "drag cancelled")
    check("and nothing is done with it", find("refused 0") is not None)
    carry("card 1", "drop here")
    expect("the selected items of an app's own type arrive together", "got 1 and 3")
    expect("a drop session tells where the pointer is in the view", "over inside")
    expect("a drag session ends when all is handed over", "drag dataTransferCompleted")

    show("textRenderer", "text renderer")
    stands_still()
    picture = Picture()
    picture.shows(
        "a TextRenderer draws characters where the text is", "characters",
        (0.1, 0.5, "red"), (0.45, 0.5, "red"), (0.55, 0.5, "green"), (0.95, 0.5, "green"))
    faint = picture.color("faint", 0.8, 0.5)
    check("and those with an attribute differently", faint[0] > 240 and 100 < faint[1] < 160 and 100 < faint[2] < 160)
    row = [picture.color("measured", (x + 0.5) / 200, 0.5) for x in range(200)]
    above = [picture.color("measured", (x + 0.5) / 200, 0.02) for x in range(200)]
    drawn, measured = sum(r > 200 for r, _, _ in row), sum(g > 200 for _, g, _ in above)
    check("a canvas measures a text as wide as it draws it", drawn > 30 and abs(drawn - measured) <= 2)

    show("richText", "rich text")
    def editor():
        for _ in range(10):  # The editor comes after the texts.
            for node in nodes():
                if node.get("class") == "android.widget.EditText": return bounds(node)
            time.sleep(0.5)
        raise RuntimeError("no editor on the screen")
    def editor_colors():
        stands_still()
        picture = Picture({"editor": editor()})
        row = [picture.at("editor", (x + 0.5) / 150, 0.45) for x in range(150)]
        return [color for color in ("red", "green") if color in row]
    check("an editor shows the colors of its text", editor_colors() == ["red"])
    tap("Green last")
    expect("a part of the text in an editor gets another color", "parts 1 1")
    check("and shows it", editor_colors() == ["red", "green"])
    left, top, right, bottom = editor()
    shell(f"input tap {right - 20} {(top + bottom) // 2}")
    time.sleep(1)
    shell("input text ab")
    expect("typed text has the attributes of what is before it", "parts 1 3")

    show("finding", "finding")
    check("the find bar is closed at first", find("Done", seconds=1) is None)
    tap("Find in text")
    expect("a button opens the find bar", "Done")
    time.sleep(1)
    shell("input text PEAR")
    expect("the find bar's field has the focus and it counts what it finds", "1 of 2")
    check("the top of a page stays on the screen while the keyboard is up", bounds(find("finding"))[3] > 20)
    tap("Next")
    expect("the find bar goes to the next", "2 of 2")
    stands_still()
    # The bar's fields come after the editor or before it.
    latest.clear()
    control("EditText")
    picture = Picture({"editor": max((bounds(node) for node in latest if node.get("class") == "android.widget.EditText"), key=lambda place: place[3] - place[1])})
    marked = {picture.color("editor", (x + 0.5) / 200, (y + 0.5) / 100) for x in range(200) for y in range(100)}
    check("what is found is marked in the text", (255, 230, 102) in marked, len(marked))
    tap("All")
    expect("replacing all changes the text", "text One /and two s/and a plum")
    tap("Done")
    check("the find bar closes", find("Previous", seconds=1) is None)

    show("keys", "keys")
    tap("Focus")
    time.sleep(1)
    shell("input keyevent KEYCODE_SLASH")
    expect("a key goes down and comes up", "pressed /-down /-up")
    if SDK >= 31:  # Older Androids can't press two keys.
        shell("input keycombination SHIFT_LEFT B")
        expect("a key with Shift types a capital", "pressed /-down /-up B-down [Bb]-up")  # Shift can come up first.
        expect("the held modifier keys are told", "held shift none")

    show("shortcuts", "used none")
    if SDK >= 31:
        for keys in ("DPAD_UP", "LEFT_BRACKET", "EQUALS", "MINUS", "SHIFT_LEFT DPAD_LEFT"):
            shell("input keycombination CTRL_LEFT " + keys)
            time.sleep(0.5)
        expect("shortcuts are on other keys than letters too", "used none up bracket larger smaller shifted")

    show("clipboardImages", "clipboard images")
    tap("Copy image")
    time.sleep(1)
    tap("Look")
    expect("an image is copied and read back", "found 8 by 4, true, no text")
    tap("Paste")
    expect("a paste button gives the image", "pasted image")
    tap("Copy text")
    time.sleep(1)
    tap("Look")
    expect("a text takes the image's place", "found no image, false, words")
    tap("Copy secret")
    copied = time.time()
    time.sleep(0.5)
    tap("Look")
    expect("a secret is copied", "found no image, false, secret")
    time.sleep(max(0, copied + 10 - time.time()))
    tap("Look")
    expect("and gone after its time", "found no image, false, no text")
    if SDK >= 31:  # Older Androids can't press two keys.
        tap("typed")
        time.sleep(1)
        tap("Copy secret")
        copied = time.time()
        shell("input keycombination CTRL_LEFT A")
        shell("input keycombination CTRL_LEFT C")
        time.sleep(max(0, copied + 10 - time.time()))
        tap("Look")
        expect("what was copied since doesn't go with a secret", "found no image, false, typed")


def screens_of_the_second_half():
    shell("settings put global animator_duration_scale 0")
    show("alignmentCases", "alignment cases")
    stands_still()
    picture = Picture()
    picture.shows("an app's alignment places a view in a frame", "frame", (0.55, 0.1, "blue"), (0.65, 0.5, "red"), (0.75, 0.5, "red"), (0.85, 0.5, "blue"))
    picture.shows("an app's alignment places an overlay", "overlay", (0.5, 0.5, "red"), (0.7, 0.5, "green"), (0.9, 0.5, "red"))
    picture.shows("an app's alignment places a background", "behind", (0.1, 0.5, "blue"), (0.25, 0.5, "green"), (0.5, 0.5, "red"), (0.66, 0.5, "green"), (0.75, 0.5, "blue"))
    picture.shows("an app's alignment lines up a layout", "layout", (0.2, 0.25, "blue"), (0.5, 0.25, "red"), (0.95, 0.25, "blue"), (0.1, 0.75, "green"))

    show("layoutCases", "layout cases")
    expect("a view larger than its room is measured whole", "measured 80 by 10")
    time.sleep(1)
    picture = Picture()
    picture.shows("padding inside a frame takes its room from it", "padding", (0.1, 0.5, "blue"), (0.25, 0.5, "red"), (0.97, 0.5, "red"))
    picture.shows(
        "a stack is placed in its frame as one block", "stack",
        (0.2, 0.25, "blue"), (0.4, 0.25, "red"), (0.6, 0.25, "blue"), (0.6, 0.75, "green"), (0.8, 0.75, "blue"))
    picture.shows("text gives way to a view of a fixed size", "fixed", (0.5, 0.1, "blue"), (0.98, 0.5, "green"))
    check("and wraps in what is left", bounds(find("Several long words that give way"))[2] <= bounds(find("These stay whole"))[0] + 2)
    picture.shows(
        "an overlay is as tall as the view", "meter",
        (0.05, 0.2, "blue"), (0.05, 0.3, "green"), (0.05, 0.7, "green"), (0.05, 0.8, "blue"), (0.5, 0.5, "red"))
    picture.shows(
        "a larger overlay is drawn whole", "larger", (0.1, 0.5, "blue"), (0.25, 0.25, "green"), (0.75, 0.75, "green"), (0.9, 0.5, "blue"))
    (left, _, right, _), (x1, _, x2, _) = bounds(find("Several words here")), picture.places["meter"]  # as wide
    check("text in an overlay wraps at the view's width", right - left <= x2 - x1, (right - left, x2 - x1))

    show("motion", "motion waiting")
    places = Picture().places
    left, top, right, bottom = bounds(find("Go"))
    pulse, kick = find("Pulse"), find("Kick")
    shell(f"input tap {(left + right) // 2} {(top + bottom) // 2}")
    time.sleep(1.2)
    picture = Picture(places)
    picture.shows("withAnimation resizes little by little", "grows", (0.05, 0.5, "red"), (0.9, 0.5, "white"))
    picture.shows("withAnimation moves little by little", "moves", (0.02, 0.5, "white"), (0.97, 0.5, "white"))
    check("withAnimation changes colors little by little", picture.at("colors", 0.5, 0.5) not in ("red", "blue"), picture.at("colors", 0.5, 0.5))
    picture.shows("a shape's animatableData changes little by little", "draws", (0.05, 0.5, "red"), (0.9, 0.5, "white"))
    expect("the completion of withAnimation runs", "motion frames .*")
    frames = int(find("motion frames .*").get("text").split()[-1])
    # 30 a second on a phone. An emulator without a graphics card draws as fast as its computer can.
    check("an animation is shown in many frames", frames > (40 if is_emulator() else 120), f"{frames} in 4 s")
    print(f"      {frames} frames in 4 s", flush=True)
    picture = Picture(places)
    picture.shows("animations end where they should", "grows", (0.95, 0.5, "red"))
    picture.shows("animations end where they should", "moves", (0.02, 0.5, "white"), (0.95, 0.5, "red"))
    picture.shows("animations end where they should", "colors", (0.5, 0.5, "blue"))
    touch(kick)
    time.sleep(1)
    Picture(places).shows("keyframes move", "kicks", (0.02, 0.5, "white"), (0.5, 0.5, "red"))
    time.sleep(4)
    Picture(places).shows("keyframes stay at the last one", "kicks", (0.5, 0.5, "white"), (0.95, 0.5, "red"))
    touch(pulse)
    colors = set()
    for turn in range(12):
        # A picture can take as long as going back and forth once does: not all at the same place of it.
        time.sleep(turn % 4 * 0.45)
        colors.add(Picture(places).at("pulses", 0.5, 0.5))
    check("repeatForever goes back and forth", colors == {"red", "white"}, colors)

    show("locked", "Unlock")
    def places_after_a_swipe():
        for text in ("line 2", "row 2"):
            left, top, right, bottom = bounds(find(text))
            x, y = (left + right) // 2, (top + bottom) // 2
            shell(f"input swipe {x} {y} {x} {y - (bottom - top)} 500")
        time.sleep(1)
        return [bounds(find(text, seconds=2))[1] for text in ("line 2", "row 2")]
    before = [bounds(find(text))[1] for text in ("line 2", "row 2")]
    after = places_after_a_swipe()
    check("scrollDisabled keeps a scroll view and a list still", before == after and 0 not in before, (before, after))
    tap("Unlock")
    after = places_after_a_swipe()
    check("they scroll again without it", all(new < old for new, old in zip(after, before)), (before, after))
    check("a LabeledContentStyle draws the content", find("styled") is not None)
    tap("Break")
    expect("alert(item:) shows the alert of its item", "Broken disk")
    tap("OK")

    show("ownStyles", "in the card")
    above, below = bounds(find("above it")), bounds(find("typed ?"))
    check("safeAreaInset puts a bar at the top", 0 < above[1] < below[1], (above, below))
    check("a group box style draws the box", find("Carded") is not None)
    tap("Fold")
    expect("a disclosure group style opens the group", "unfolded")
    lines = Picture({cap: bounds(find(f"line {cap}")) for cap in ("butt", "round", "square")})
    ends = {cap: [lines.at(cap, 16 / 60, y) for y in (0.5, 0.25)] for cap in lines.places}
    check("lines end as their style says", ends == {"butt": ["white", "white"], "round": ["red", "white"], "square": ["red", "red"]}, ends)
    check("round gauges show their values", find("41") is not None and find("71") is not None)
    ends = [bounds(find(text)) for text in ("0", "9")]
    check("a gauge leaves room for the labels of its ends", ends[1][2] - ends[1][0] > 10 and ends[0][2] < ends[1][0], ends)

    show("commands", "found")
    def focused_field():
        return next((index for index in (0, 1, 2) if control("EditText", index).get("focused") == "true"), None)
    wait_until("prefersDefaultFocus gives a field the focus", lambda: focused_field() == 1)
    shell("input keyevent ENTER")
    expect("onSubmit outside of a field is called", ".*submitted 1,.*")
    if SDK >= 31:  # Older Androids can't press two keys.
        tap("Card")
        time.sleep(1)
        shell("input keycombination CTRL_LEFT C")
        time.sleep(1)
        shell("input keycombination CTRL_LEFT V")
        expect("a view with the focus copies and pastes", "pasted from the card,.*")
    tap("Reset")
    wait_until("resetFocus gives it back", lambda: focused_field() == 1)
    tap("Find")
    expect("searchFocused moves the focus to the search field", "search on")
    shell("input keyevent ENTER")
    expect("onSubmit(of: .search) is called", ".*searched 1")

    show("smallControls", "small controls")
    near, far = bounds(find("near"))[0], bounds(find("far"))[0]
    check("a label's space can be set", far - near > 60, (near, far))
    left, right = bounds(find("left")), bounds(find("right"))
    check("views in two stacks line up by the app's alignment", abs(left[1] + left[3] - right[1] - right[3]) < 12, (left, right))
    # Its title is in the middle of the screen, and that of the small one at the left.
    wide, small = bounds(find("wide")), bounds(find("small"))
    check("a flexible button takes the width", wide[0] + wide[2] > small[0] + small[2] + 200, (wide, small))

    show("dialogOptions", "Rename it")
    message, field, button = bounds(find("Give it a name")), bounds(control("EditText")), bounds(find("Do it"))
    check("an alert's field is between its message and its buttons", message[3] <= field[1] and field[3] <= button[1], (message, field, button))
    tap("Do it")
    check("an alert's button waits for the field", find("Give it a name", seconds=2) is not None)
    tap("Never ask")
    touch(control("EditText"))
    time.sleep(1)
    shell("input text new")
    expect("an alert's field shows what is typed", "new")
    tap("Do it")
    expect("an alert's field is typed into", "renamed new")
    expect("a box in an alert can be ticked", "never again")

    show("system", "no picture")
    check("the screen may go off", not keeps_on())
    tap("Stay on")
    time.sleep(0.5)
    check("an app keeps the screen on", keeps_on())
    tap("May go off")
    time.sleep(0.5)
    check("and lets it go off again", not keeps_on())
    tap("Vibrate")
    expect("an app can vibrate", "vibrated")
    tap("Draw")
    expect("ImageRenderer draws a view at its size and scale", "picture 240 x 120")
    find("the picture")
    Picture().shows("with views that depend on their size", "the picture", (0.25, 0.5, "red"), (0.75, 0.5, "cyan"))
    tap("Quit")
    time.sleep(1)
    check("an app can quit", PACKAGE not in "".join(
        line for line in shell("dumpsys activity activities").splitlines() if "ResumedActivity" in line))

    show("gestures", "not dragged")
    left, top, right, bottom = bounds(find("tap here"))
    x, y = (left + right) // 2, (top + bottom) // 2
    shell(f"input tap {x} {y}")
    expect("one tap is one, after a time for another", "tapped once")
    for _ in range(6):  # Each `input` takes its own time to start, so two can be too far apart, or overlap.
        shell(f"input tap {x} {y} & sleep 0.15; input tap {x} {y}; wait")
        if find("tapped twice", seconds=1) is not None:
            break
    expect("two taps are two", "tapped twice")
    tap("First")
    expect("a gesture of high priority goes before a button", "gesture first")
    tap("Masked")
    expect("a mask leaves the tap to the button", "button")
    tap("None")
    tap("Fir")
    expect("a picker offers what is in its sections", "Fir")
    left, top, right, bottom = bounds(find("drag here"))
    x, y = (left + right) // 2, top + 400
    if SDK >= 30:
        shell(f"input motionevent DOWN {x} {y}")
        expect("a long press before a drag is told of", "held")
        for step in range(1, 7):
            shell(f"input motionevent MOVE {x} {y - 50 * step}")
        shell(f"input motionevent UP {x} {y - 300}")
    else:
        shell(f"input draganddrop {x} {y} {x} {y - 300} 600")
    expect("a drag after a long press moves the view, not the page", "dragged up")
    check("and the page stays", bounds(find("drag here"))[1] == top, top)
    before = bounds(find("below 0"))[1]
    shell(f"input swipe {x} {y} {x} {y - 300} 300")
    until = time.time() + 5
    # A busy machine leaves out a part of the swipe. A page that stays doesn't move at all.
    while (after := bounds(find("below 0"))[1]) >= before - 50 and time.time() < until:
        time.sleep(0.3)
    check("a quick drag scrolls the page", after < before - 50, (before, after))

    show("pinned", "To 200")
    time.sleep(1)
    picture = Picture()
    picture.shows("a section in a grid has its header above its rows, across the grid", "grid", (0.25, 0.25, "red"), (0.75, 0.25, "red"), (0.25, 0.75, "blue"), (0.75, 0.75, "red"))
    picture.shows("a footer that stays is at the end from the start", "across", (0.03, 0.5, "red"), (0.5, 0.5, "white"), (0.97, 0.5, "blue"))
    tap("To 200")
    time.sleep(1.5)
    picture = Picture(picture.places)
    picture.shows("pinnedViews keeps a section's header in view", "down", (0.05, 0.1, "red"), (0.05, 0.5, "white"), (0.05, 0.95, "white"))
    picture.shows("also across", "across", (0.03, 0.5, "red"), (0.5, 0.5, "white"), (0.97, 0.5, "blue"))
    tap("To 440")
    time.sleep(1.5)
    Picture(picture.places).shows("until the section ends", "down", (0.05, 0.05, "blue"), (0.05, 0.2, "red"), (0.05, 0.5, "white"))

    if is_emulator():
        shell("settings put global animator_duration_scale 1")
    show("ownMotion", "own motion")
    expect("a timeline of an app's own dates gets to the last", "entry 2")
    places = Picture().places
    Picture(places).shows("a geometry effect is where it should be", "pushed", (0.05, 0.5, "red"), (0.95, 0.5, "red"))
    tap("Push")
    time.sleep(1.5)
    Picture(places).shows("an app's own animation moves a geometry effect", "pushed", (0.05, 0.5, "white"), (0.95, 0.5, "red"))
    tap("Pass")
    time.sleep(2.5)
    Picture(places).shows("an app's own transition moves the view in", "passing", (0.05, 0.5, "red"), (0.95, 0.5, "white"))
    end = time.time() + 30
    while Picture(places).at("passing", 0.95, 0.5) != "red" and time.time() < end:
        time.sleep(1)
    Picture(places).shows("an app's own transition ends in place", "passing", (0.95, 0.5, "red"))
    tap("Pass")
    time.sleep(2.5)
    Picture(places).shows("an app's own transition moves a removed view out", "passing", (0.05, 0.5, "white"), (0.95, 0.5, "red"))
    end = time.time() + 30
    while Picture(places).at("passing", 0.95, 0.5) != "white" and time.time() < end:
        time.sleep(1)
    Picture(places).shows("and it is gone in the end", "passing", (0.95, 0.5, "white"))
    if is_emulator():
        shell("settings put global animator_duration_scale 0")

    show("ratios", "ratios")
    unit = (lambda box: (box[2] - box[0]) / 120)(bounds(find("rest")))
    for name, width, height in [("square", 120, 120), ("reader", 120, 120), ("inRow", 100, 100), ("share", 80, 80), ("rest", 120, 80), ("framed", 60, 60), ("scrolled", 200, 100)]:
        left, top, right, bottom = bounds(find(name))
        size = (round((right - left) / unit), round((bottom - top) / unit))
        check(f"a view of a fixed ratio fits what it is offered: {name}", abs(size[0] - width) <= 1 and abs(size[1] - height) <= 1, size)

    show("barsAndTabs", "in everything")
    playing, other = bounds(find("now playing")), bounds(find("Other"))
    check("an accessory is between the page and the tab bar", bounds(find("in everything"))[3] <= playing[1] and playing[3] <= other[1], (playing, other))
    check("scopes wait until the search is used", find("Favorites", seconds=1) is None)
    touch(control("EditText"))
    expect("scopes are under the search field", "Favorites")
    tap("Favorites")
    expect("a scope can be chosen", "in favorites")
    if "mInputShown=true" in shell("dumpsys input_method"):
        back()  # The keyboard covers the tab bar.
    tap("Other")
    expect("another tab shows", "other page")
    check("with the same accessory", find("now playing") is not None)

    show("easier", ".* animations")
    tap("Play")
    expect("a sound plays, and the app hears of its end", "the sound is over")
    scale, contrast = (shell(f"settings get {name}").strip() for name in ("global animator_duration_scale", "secure high_text_contrast_enabled"))
    def put(name, value):
        shell(f"settings delete {name}" if value == "null" else f"settings put {name} {value}")
    try:
        put("global animator_duration_scale", "0")
        expect("the app hears when animations are turned off", "few animations")
        put("secure high_text_contrast_enabled", "1")
        expect("and of more contrast", "more contrast")
        put("global animator_duration_scale", "1")
        expect("and when animations are on again", "all animations")
    finally:
        put("global animator_duration_scale", scale)
        put("secure high_text_contrast_enabled", contrast)

    show("hidingBars", "Renamed 0")
    check("a tab that belongs in a sidebar isn't in a tab bar", find("Sidebar", seconds=1) is None)
    screen = bounds(find("line 1"))
    title = bounds(find("Renamed 0"))
    # With the arrow after it.
    check("a title is in the middle of its bar", abs((title[0] + title[2]) - (screen[0] + screen[2])) < 240, (title, screen))
    tap("Renamed 0")
    tap("Rename")
    expect("a title opens its menu", "Renamed 1")
    middle = (screen[0] + screen[2]) // 2
    shell(f"input swipe {middle} 1400 {middle} 700 400")
    time.sleep(1)
    check("bars go away while a page is scrolled down", find("Renamed 1", seconds=1) is None and find("Find", seconds=1) is None)
    shell(f"input swipe {middle} 900 {middle} 1300 400")
    expect("and come back when it is scrolled up", "Renamed 1")
    tap("Find")
    check("choosing the search tab moves the focus to its field", control("EditText").get("focused") == "true")
    shell("input text ab")
    expect("a search field tells what is selected in it", "something selected")
    touch(control("EditText"), across=0.9)
    shell("input keyevent KEYCODE_DEL KEYCODE_DEL")
    if "mInputShown=true" in shell("dumpsys input_method"):
        back()  # The keyboard covers the tab bar.
    tap("Small")
    expect("a page with a small search field shows", "small page")
    check("the field is a button", not any(node.get("class", "").endswith("EditText") for node in nodes()))
    tap("Look")
    check("which becomes the field", control("EditText") is not None)

    show("forms", "steps 0, last nothing, on 1")
    tap("Increment")
    tap("Increment")
    tap("Decrement")
    expect("a stepper without a value tells of its steps", "steps 1, last nothing, on 1")
    tap("Both")
    expect("a toggle for several things sets them all", "steps 1, last nothing, on 2")
    tap("Save")
    expect("a menu with a primary action does that on a tap", "steps 1, last save, on 2")
    tap("More")
    tap("Save as")
    expect("and opens beside it", "steps 1, last save as, on 2")
    tap("Old link")
    expect("a link with isActive opens its page", "old page")
    shell("input keyevent 4")
    expect("and is told when that is left", "open false false")
    tap("Show page")
    expect("a value shows a page of the stack", "shown page")
    tap("Next")
    expect("with one of the path on it", "page 5")
    shell("input keyevent 4")
    expect("which Back takes away", "shown page")
    shell("input keyevent 4")
    expect("and then the page of the value", "open false false")

    show("limits", "limits")
    # Left edge and width in a room 300 wide, as on macOS.
    for name, left, width in (
        ("wide", 75, 150), ("narrow", 75, 150), ("text", 75, 150), ("one", 0, 100), ("two", 100, 200), ("three", 0, 150), ("four", 150, 150),
        ("small", 100, 100), ("scrolled frame", 75, 150), ("bar", 0, 300),
    ):
        line = find(rf"{name}: .*")
        found = re.findall(r"-?\d+", line.get("text") if line is not None else "")
        check(f"limits: {name}", len(found) == 2 and abs(int(found[0]) - left) <= 1 and abs(int(found[1]) - width) <= 1, found)

    show("lostFocus", "lost focus")
    tap("held field")
    expect("a field that is tapped has the focus", "told: held true")
    tap("Lock")
    expect("a field that is disabled loses the focus", "told: held true, held false")
    tap("Lock")
    time.sleep(1)
    expect("and doesn't get it back", "told: held true, held false")
    tap("Forget")
    tap("held field")
    expect("it can have it again", "told: held true")
    tap("Remove")
    time.sleep(1)
    expect("a field that goes away loses the focus, and no other gets it", "told: held true, held false")

    show("ownLayout", "own layout")
    point = int(re.findall(r"\d+", shell("wm density"))[-1]) / 160

    def lines(*names):
        """The gaps between views on one line, and where each line begins, in points."""
        boxes = [bounds(find(name)) for name in names]
        return [round((b[0] - a[2]) / point) if abs(b[1] - a[1]) < 30 * point and b[0] > a[0] else "line" for a, b in zip(boxes, boxes[1:])]

    time.sleep(1)
    found = lines("iiiii", "WWWWWWWWWW", "mm", "box", "last")
    check("an app's layout knows the sizes of several views in one", found.count("line") == 1 and all(g == "line" or abs(g - 10) <= 1 for g in found), found)
    tap("Longer")
    time.sleep(1)
    found = lines("i{20}", "WWWWWWWWWW", "mm", "box", "last")
    check("and a longer text's new size", all(g == "line" or abs(g - 10) <= 1 for g in found), found)
    tap("Show")
    time.sleep(1)
    found = lines("later 0", "later 1", "later 2")
    check("a layout that comes later has its places too", all(abs(g - 22) <= 1 for g in found if g != "line") and "line" not in found, found)

    show("frames", "frames")
    tap("Move")
    line = find(r"frames shown: \d+")
    # The core alone would show ten in a second.
    check("a movement follows the display's frames", line is not None and int(line.get("text").split()[-1]) > 15, line.get("text") if line is not None else "")
    # A timeline is a clock, which also goes on where the system's animations are off.
    if is_emulator():
        scale = shell("settings get global animator_duration_scale").strip()
        shell("settings put global animator_duration_scale 0")
        time.sleep(1)
    tap("Pair")
    expect("two changes in a task are shown together", "pair 1 1, 0 halves")
    tap("Tick")
    ticks = find(r"ticks: \d+", seconds=30)
    count = int(ticks.get("text").split()[-1]) if ticks is not None else 0
    check("a timeline runs with the system's animations off", count >= 10, f"{count} in 2 s")
    if is_emulator():
        shell(f"settings put global animator_duration_scale {scale}")

    show("links", "links")
    check("what is told of a view in a frame is the view's size", find("the view is 120 wide") is not None)
    tap("Off")
    check("a link that is disabled opens nothing", find("opened nothing") is not None)
    tap("Bordered")
    expect("a link in the style of a button opens its address", "opened once")
    tap("Filled")
    expect("and in the prominent one", "opened once more")

    show("canvasLayers", "canvas layers")
    picture = Picture()

    def about(name, across, down, expected, off=12):
        found = picture.color(name, across, down)
        return all(abs(a - b) <= off for a, b in zip(found, expected)), found

    def all_about(name, *points):
        results = [about(name, *point) for point in points]
        return all(good for good, _ in results), [found for _, found in results]

    # The numbers are those of Apple's canvas.
    check("a canvas blurs", *all_about("blur", (0.405, 0.5, (41, 41, 255)), (0.605, 0.5, (222, 222, 255)), (0.9, 0.5, (255, 255, 255))))
    check("a canvas draws a shadow", *all_about("shadow", (0.5, 0.5, (0, 0, 255)), (0.75, 0.75, (255, 0, 0)), (0.25, 0.25, (255, 255, 255))))
    check("a threshold comes after the blur", *all_about("threshold", (0.45, 0.5, (255, 0, 0)), (0.56, 0.5, (255, 255, 255))))
    check("the filter added last comes first", *all_about("contrast", (0.5, 0.5, (128, 255, 255), 6)))
    check("a canvas mixes colors", *all_about(
        "multiply", (0.4, 0.5, (128, 128, 0)), (0.6, 0.5, (128, 128, 255)), (0.1, 0.5, (255, 255, 0))))
    check("a layer has one opacity", *all_about("layer", (0.4, 0.5, (255, 128, 128)), (0.1, 0.5, (128, 128, 255))))
    check("a layer cuts out", *all_about("mask", (0.4, 0.5, (128, 128, 255)), (0.1, 0.5, (255, 255, 255)), (0.6, 0.5, (255, 255, 255))))
    check("a clip can be what is around", *all_about("inverse", (0.5, 0.5, (255, 255, 255)), (0.32, 0.32, (0, 0, 255))))
    check("a shadow turns with its shape", *all_about(
        "turned", (0.5, 0.5, (0, 0, 255)), (0.5, 0.75, (255, 0, 0)), (0.75, 0.5, (255, 255, 255))))
    check("a shape without another", *all_about("ring", (0.5, 0.5, (255, 255, 255)), (0.1, 0.5, (0, 0, 255))))
    check("the second level of a color", *all_about("secondary", (0.5, 0.5, (128, 128, 255))))
    check("a color's gradient is lighter at the top", *all_about(
        "gradient", (0.5, 0.05, (47, 47, 47)), (0.5, 0.35, (26, 26, 26)), (0.5, 0.9, (0, 0, 0))))
    check("a style has a shadow", *all_about("drop", (0.5, 0.5, (0, 0, 255)), (0.75, 0.75, (255, 0, 0)), (0.25, 0.25, (255, 255, 255))))
    check("which isn't seen through what it is of", *all_about("clear drop", (0.5, 0.5, (128, 128, 255)), (0.75, 0.75, (255, 128, 128))))
    check("or falls inside", *all_about(
        "inner", (0.35, 0.5, (255, 0, 0)), (0.5, 0.35, (255, 0, 0)), (0.6, 0.6, (0, 0, 255)), (0.75, 0.75, (255, 255, 255))))

    show("canvasSymbols", "canvas symbols")
    expect("the symbols of a canvas have the sizes of their views", "sizes 30x20 60x40 nil")
    picture = Picture()
    white = (255, 255, 255)
    check("a canvas draws a view", *all_about("symbols", (0.5, 0.5, (255, 0, 0)), (0.46, 0.47, (255, 0, 0)), (0.44, 0.5, white), (0.5, 0.58, white)))
    check("with what it shows beside its place", *all_about("symbols", (0.25, 0.8, (0, 255, 0)), (0.2, 0.8, white)))
    check("in another size, with the opacity of the canvas", *all_about("symbols", (0.85, 0.2, (255, 128, 128)), (0.77, 0.05, (255, 128, 128))))
    tap("Blue")
    time.sleep(0.5)
    picture = Picture()
    check("a view in a canvas follows its object", *all_about("symbols", (0.5, 0.5, (0, 0, 255)), (0.85, 0.2, (128, 128, 255))))

    show("drawnImages", "drawn images")
    picture = Picture()
    red, white = (255, 0, 0), (255, 255, 255)
    check("an image that the app draws has its size", *all_about(
        "own", (0.1, 0.2, red), (0.9, 0.4, red), (0.5, 0.7, white)))
    check("it can fill another size", *all_about("resized", (0.05, 0.1, red), (0.95, 0.4, red), (0.5, 0.6, white)))
    check("or keep its ratio", *all_about("fitted", (0.05, 0.1, red), (0.95, 0.4, red), (0.5, 0.7, white)))
    left, top, right, bottom = bounds(find("fitted"))
    check("within its frame", abs((right - left) - 2 * (bottom - top)) <= 3, (left, top, right, bottom))
    check("and a canvas draws it", *all_about("inCanvas", (0.3, 0.45, red), (0.7, 0.45, red), (0.8, 0.45, white), (0.5, 0.55, white)))
    check("an image that the app draws is among words", *all_about("inText", (0.5, 0.2, red)))
    check("and one made from data", *all_about("dataInText", (0.5, 0.2, red), (0.5, 0.5, red)))

    show("boxes", "boxes")
    for name, inside, outside in [("ownHeight", (0.1, 0.5), (0.5, 0.1)), ("ownSize", (0.4, 0.5), (0.1, 0.5)),
                                  ("stack", (0.5, 0.5), (0.1, 0.5)), ("spread", (0.9, 0.5), (0.9, 0.1))]:
        picture = Picture()
        check(f"a color keeps to its view in a larger frame: {name}", *all_about(name, (*inside, (230, 51, 51)), (*outside, (255, 255, 255))))
    for words in ("is 200 by 40", "has 200 by 40"):
        check(f"a color reports the size it was given: {words}", find(words, seconds=5) is not None)

    show("tableOutline", "chosen none")
    check("a table's rows are closed at first", not any(n.get("text") == "Roses" for n in nodes()))
    tap("Expand")
    expect("the arrow opens a row", "Roses")
    garden, roses, notes = (bounds(find(t)) for t in ("Garden", "Roses", "Notes"))
    check("rows below it come after it, further in", garden[3] <= roses[1] < notes[1] and roses[0] > garden[0] == notes[0], (garden, roses, notes))
    expect("opening a row doesn't choose it", "chosen none")
    tap("Roses")
    expect("a row below another can be chosen", "chosen Roses")
    tap("Collapse")
    end = time.time() + 10
    while any(n.get("text") == "Roses" for n in nodes()) and time.time() < end:
        time.sleep(0.5)
    check("the arrow closes it again", not any(n.get("text") == "Roses" for n in nodes()) and find("Notes") is not None)

    show("listIndex", "Names in A")
    letter, row = bounds(find("M")), bounds(find("A name 1"))
    check("a list's index is beside its rows", letter[0] > row[2], (letter, row))
    x = (letter[0] + letter[2]) // 2
    shell(f"input tap {x} {(letter[1] + letter[3]) // 2}")
    expect("a tap on a label scrolls to its section", "Names in M")
    first, last = bounds(find("M")), bounds(find("T"))
    shell(f"input swipe {x} {(first[1] + first[3]) // 2} {x} {(last[1] + last[3]) // 2} 600")
    expect("and a drag to others", "Names in T")
    tap("Index")
    stop = time.time() + 10
    while any(n.get("text") == "B" for n in nodes()) and time.time() < stop:
        time.sleep(0.5)
    check("the index can be hidden", not any(n.get("text") == "B" for n in nodes()) and find("Names in T") is not None)

    show("containerShapes", "Wider")
    picture = Picture()
    picture.shows("a canvas fills with a mesh at places of the canvas", "mesh", (0.02, 0.5, "white"), (0.3, 0.04, "red"), (0.3, 0.96, "blue"), (0.7, 0.5, "green"), (0.98, 0.5, "white"))
    for name in ("filled", "clipped", "relative"):
        # 40 inside a corner of 60 is one of 20: nothing 2 inside of it, and color at 8.
        picture.shows(f"a corner fits the container's ({name})", name, (0.21, 0.21, "white"), (0.24, 0.24, "red"), (0.5, 0.21, "red"))
    tap("Wider")
    time.sleep(1.5)
    picture.take()
    for name in ("filled", "clipped", "relative"):
        # 10 inside it is one of 50.
        picture.shows(f"and again when it moves ({name})", name, (0.1, 0.1, "white"), (0.15, 0.15, "red"), (0.5, 0.06, "red"))

    show("narrow", "at the top")
    height = {name: (lambda place: place[3] - place[1])(bounds(find(name))) for size in ("short", "long") for name in (f"{size} field", f"{size} plain", f"{size} secret")}
    for kind in ("field", "plain", "secret"):
        check(f"a placeholder has one line in a field of one ({kind})", abs(height[f"long {kind}"] - height[f"short {kind}"]) <= 2, height)
    row, train, more = (bounds(find(name)) for name in ("row", "Train", "More"))
    width = int(re.findall(r"(\d+)x\d+", shell("wm size"))[-1])
    check("a spacer gets all the width that its row has left", train[0] < width * 0.2 and more[2] > width * 0.8 and row[2] - row[0] > width * 0.8, (row, train, more))
    check("ignoring no edge of the safe area changes nothing", bounds(find("at the top"))[1] > 40, bounds(find("at the top")))

    show("phoneBars", "did nothing")
    white, moves = bounds(find("White")), bounds(find("0 moves"))
    check("a row of fixed size shows all its texts", white[2] - white[0] > 40 and white[2] <= moves[0], (white, moves))
    low, tall = bounds(find("card 1")), bounds(find("card 3"))
    check("cards in a row of fixed height start at the same height", low[1] == tall[1], (low, tall))
    texts = [node.get("text") for node in nodes()]
    check("a bar shows icons without their words, unless there is a style", "Import" not in texts and "Add" not in texts and "Words" in texts, texts)
    tap("Import")
    tap("Paste game")
    expect("a menu in a bar has a name, and its items their words", "did paste")
    for name in ("Outlined", "Dashed", "Measured"):
        tap(name)
        expect(f"a button under what draws nothing there can be tapped ({name})", f"did {name.lower()}")
    tap("Open sheet")
    title, cancel, first = (bounds(find(name)) for name in ("Setup", "Cancel", "first in the sheet"))
    check("a button of the toolbar is in the sheet's bar, beside the title", cancel[1] < title[3] and title[1] < cancel[3], (title, cancel))
    density = int(re.findall(r"\d+", shell("wm density"))[-1]) / 160
    check("the content follows the bar at once", first[1] - title[3] < 40 * density, (title, first))
    check("the sheet's bar has no room for the status bar", title[1] < 150 * density, title)
    expect("what is at the sheet's bottom shows", "at the bottom")
    tap("Cancel")

    show("back", "page 0")
    tap("Deeper")
    tap("Deeper")
    expect("a view inside shows", "the inner part")
    back()
    expect("Back runs the innermost onExitCommand", "page 10")
    back()
    expect("and then the outer one", "page 1")
    tap("Sheet")
    expect("a sheet shows over it", "in the sheet")
    back()
    check("Back closes the sheet first", find("page 1") is not None)
    tap("Push")
    expect("a page is pushed", "pushed")
    back()
    check("Back leaves a pushed page first", find("Push") is not None and find("page 1") is not None)
    back()
    expect("then the view's own", "page 0")
    back()
    time.sleep(2)
    check("without an action the system leaves the app", find("page 0", seconds=2) is None)

    show("quickTyping", "found ")
    touch(find("Search"))
    time.sleep(1)
    shell("input text alpha%sbeta%sgamma")
    time.sleep(5)
    expect("an app that is slow to answer gets every letter", "found alpha beta gamma")
    touch(find("Filter"))
    time.sleep(1)
    shell("input text abc")
    expect("a field goes on when its first letter brings a list", "row 1 for abc")
    touch(find("Letters"))
    time.sleep(1)
    shell("input text a1b2c")
    expect("what the app makes of a text goes first", "kept ABC")
    if "mInputShown=true" in shell("dumpsys input_method"):
        back()

    show("returnKey", "in none, sent 0")
    touch(find("Plain"))
    expect("a field has the focus", "in plain, sent 0")
    shell("input text abc; input keyevent ENTER")
    expect("Return ends it", "in none, sent 0")
    touch(find("Name"))
    time.sleep(1)
    shell("input text Ada; input keyevent ENTER")
    expect("or goes to the next field, if the app says so", "in town, sent 0")
    shell("input text Bath; input keyevent ENTER")
    expect("which gets what is typed next", "Bath")
    touch(find("Chat"))
    time.sleep(1)
    shell("input text one; input keyevent ENTER; sleep 1; input text two; input keyevent ENTER")
    expect("or stays", "in chat, sent 2")
    if "mInputShown=true" in shell("dumpsys input_method"):
        back()

    show("openSheet", "strokes 0, picks 0")
    left, _, right, _ = bounds(find("strokes 0, picks 0"))
    width = int(re.findall(r"(\d+)x\d+", shell("wm size"))[-1])
    check("a page with a sheet is in the middle, as one without", abs(left + right - width) < 12, (left, right))
    tap("Panel")
    expect("a sheet for background interaction shows", "the panel")
    tap("Draw")
    expect("the page behind it can be used", "strokes 1, picks 0")
    tap("Pick")
    expect("and the sheet as well", "strokes 1, picks 1")
    panel = bounds(find("the panel"))
    height = int(re.findall(r"\d+x(\d+)", shell("wm size"))[-1])
    check("it has its lowest height at first", height * 0.6 < panel[1], panel)
    x = panel[0]
    shell(f"input swipe {x} {panel[1]} {x} {height * 6 // 10} 600")
    time.sleep(1)
    tap("Draw")
    expect("also at the next height", "strokes 2, picks 1")
    middle = bounds(find("the panel"))
    check("it goes to that when it is pulled up", height * 0.4 < middle[1] < height * 0.6, middle)
    shell(f"input swipe {x} {middle[1]} {x} {height // 12} 600")
    time.sleep(1)
    top, density = bounds(find("the panel")), int(re.findall(r"\d+", shell("wm density"))[-1]) / 160
    check("and to the last", top[1] < height * 0.25, top)
    # Just above its edge, which is 48 dp above the text. Higher up there is the status bar.
    shell(f"input tap {x} {top[1] - round(52 * density)}")
    time.sleep(1)
    check("above the page's limit, a touch beside it only lowers it", bounds(find("the panel"))[1] > height * 0.4, bounds(find("the panel")))
    back()
    time.sleep(1)
    check("Back closes it", find("the panel", seconds=1) is None and find("strokes 2, picks 1") is not None)

    show("severalWindows", "sheets")
    # Now at a tablet's size, which has room for several windows. The app finds that out when it starts.
    shell(f"am force-stop {PACKAGE}; wm size 1600x2400; wm density 320")
    try:
        time.sleep(3)
        show("severalWindows", "real windows")
        tap("Open plot 1")
        expect("openWindow opens a window", "plot 1 has 0 seeds, raked 0")
        tap("Sow 1")
        tap("Rake 1")
        tap("From 1 to 2")
        expect("another has the app's data, and state of its own", "plot 2 has 1 seeds, raked 0")
        tap("From 2 to 1")
        expect("a window that is open comes forward", "plot 1 has 1 seeds, raked 1")
        tap("From 1 to 2")
        tap("Clear 1 from 2")
        time.sleep(2)
        check("a window closes another", find("plot 1 has 1 seeds, raked 1", seconds=1) is None)
        tap("Leave 2")
        expect("the last one leaves the first window", "real windows")
    finally:
        shell(f"am force-stop {PACKAGE}; wm size reset; wm density reset")
        time.sleep(3)

    show("rowDrops", "got nothing")
    first = bounds(find("row one"))
    def drop(item, y, duration=1500):
        """At the height `y` in the middle of the first row, on the screen."""
        (left, top, right, bottom) = bounds(find(item))
        shell(f"input draganddrop {(left + right) // 2} {(top + bottom) // 2} {(left + right) // 2} {y} {duration}")
        latest.clear()
    drop("own picture", first[1] + 8)
    expect("a drop on the upper half of a row goes before it", "got new at 0")
    drop("own picture", first[3] - 8)
    expect("and on the lower half after it", "got new at 1")
    drop("plank", first[3] - 8)
    expect("a table's row can be dragged", "got the plank at 1")
    plank = bounds(find("plank"))
    drop("own picture", (plank[1] + plank[3]) // 2)
    expect("and dropped on", "got new on it")
    shell("settings put system font_scale 1.3")
    time.sleep(1.5)
    shell("settings put system font_scale 1.0")
    expect("what can be dragged stays when the system's text size changes", "got new on it")
    carry("own picture", "measure")
    expect("a button isn't pressed by passing over it, and a drop session has the view's size", "presses 0 size 100 by 50")
    button = bounds(find("Hold here"))
    holding = threading.Thread(target=drop, args=("own picture", (button[1] + button[3]) // 2, 9000))
    holding.start()
    def reds():
        """In every eighth row and column. What is dragged can be seen through."""
        data, width, height = picture.data, picture.width, picture.height
        starts = ((y * width + x) * 4 for y in range(0, height, 8) for x in range(0, width, 8))
        return sum(data[i] > 200 and data[i + 1] < 150 and data[i + 2] < 150 for i in starts)
    picture = Picture({"": [0, 0, 0, 0]})
    most = reds()
    for _ in range(3):
        time.sleep(1.2)
        picture.take()
        most = max(most, reds())
    holding.join()
    check("the app's own picture is under the finger", most > 300, most)
    expect("a button is pressed by holding something over it", "presses 1 size 100 by 50")

    show("arrangements", "Front")
    room, behind = bounds(find("room")), bounds(find("back"))
    check("an arrangement gives a view the part that it asks for", abs((behind[1] - room[1]) - (room[3] - room[1]) * 0.25) < 4 and abs(behind[3] - room[3]) < 4, f"{room} {behind}")
    tap("Overlay")
    tap("Back")
    expect("a tap reaches the view behind an overlay arrangement", "behind 1, hinge none")
    tap("Front")
    expect("and the one in front", "behind 11, hinge none")

    show("drafts", "letter .*")
    tap("Write more")
    expect("a document is changed", "letter empty more")
    end_in_background()
    start()
    show("drafts", "letter .*")
    check("its unsaved text is there after Android ended the app", find("letter empty more", seconds=5) is not None)

    show("windowTabs", "shows Ape of Ape Bee Cat")
    carry("Ape", "Cat")
    expect("a window's tab is moved by holding it", "shows Ape of Bee Cat Ape")
    tap("Cat")
    expect("a moved tab leaves the others where a finger finds them", "shows Cat of Bee Cat Ape")


    if is_emulator():
        shell("wm size 1600x1200; wm density 240")
        try:
            show("tabEditing", "order unchanged")
            tap("Edit")
            expect("the tabs of a sidebar can be edited", "Edit Tabs")
            row = lambda name: bounds([n for n in nodes() if n.get("text") == name][-1])
            corn, apples = row("Corn"), row("Apples")
            shell(f"input draganddrop {(corn[0] + corn[2]) // 2} {(corn[1] + corn[3]) // 2} {(corn[0] + corn[2]) // 2} {apples[1] - 10} 1500")
            time.sleep(1)
            check("and moved by dragging", row("Corn")[1] < row("Apples")[1] < row("Bread")[1], (row("Corn"), row("Apples"), row("Bread")))
            left, top, right, bottom = row("Bread")
            switch = [bounds(n) for n in nodes() if n.get("checkable") == "true" and abs(sum(bounds(n)[1::2]) - top - bottom) < 40][0]
            shell(f"input tap {(switch[0] + switch[2]) // 2} {(switch[1] + switch[3]) // 2}")
            tap("Done")
            expect("the app gets the new order", "order corn apples bread")
            check("and hidden", find("Bread", seconds=1) is None and find("Corn") is not None)
        finally:
            shell("wm size reset; wm density reset")

    show("symbolEffects", "Effects start")
    stands_still()
    picture = Picture()
    picture.shows("symbols are there before their effects", "grows", (0.5, 0.5, "red"), (0.97, 0.5, "white"))
    tap("Effects start")
    expect("their effects start", "Effects end")
    stands_still()
    picture.take()
    picture.shows("an effect scales a symbol", "grows", (0.5, 0.5, "red"), (0.97, 0.5, "red"))
    picture.shows("another hides one", "hides", (0.5, 0.5, "white"))
    picture.shows("a symbol is upright after its turn", "turns", (0.5, 0.5, "red"), (0.97, 0.5, "white"))

    shell("settings put global animator_duration_scale 1")
    show("textChange", "Change them")
    stands_still()
    picture = Picture()

    def ink(name):
        """The left, top, right and bottom of the red in a view, in hundredths of it."""
        places = [(x, y) for x in range(100) for y in range(100) if (lambda c: c[0] > 180 and c[1] < 130)(picture.color(name, x / 100, y / 100))]
        assert places, f"nothing red in {name}"
        return [min(x for x, _ in places), min(y for _, y in places), max(x for x, _ in places), max(y for _, y in places)]

    was = {name: ink(name) for name in ("fading", "rolling")}
    tap("Change them")
    time.sleep(0.5)
    picture.take()
    # It takes 60 s, so little of the new text is to be seen yet.
    check("a text that fades begins where it was", max(abs(a - b) for a, b in zip(ink("fading"), was["fading"])) <= 2, (ink("fading"), was["fading"]))
    check("digits roll at once, however long the animation is", ink("rolling")[2] != was["rolling"][2], (ink("rolling"), was["rolling"]))
    tap("End")
    stands_still()
    picture.take()
    check("then the new texts are there", ink("fading")[2] < was["fading"][2] - 5 and ink("rolling")[2] < was["rolling"][2] - 5, (ink("fading"), ink("rolling"), was))
    shell("settings put global animator_duration_scale 0")

    show("projection", "projections")
    stands_still()
    picture = Picture()
    picture.shows("a sheared view leans", "sheared", (0.2, 0.05, "red"), (0.2, 0.9, "white"), (1.8, 0.9, "red"), (1.8, 0.05, "white"))
    # Its right side is half as far away from the left as without it, and half as high.
    picture.shows("a view in perspective gets smaller with the distance", "far", (0.04, 0.9, "blue"), (0.46, 0.4, "blue"), (0.46, 0.65, "white"), (0.6, 0.1, "white"))

    show("scrollStops", "middle 0 single 0")
    left, top, right, bottom = bounds(find("middle tiles"))
    y = (top + bottom) // 2
    shell(f"input swipe {right - 20} {y} {left + 20} {y} 900")
    expect("a view stops in the middle if its anchor is there", "middle [1-9]?25 single 0")
    left, top, right, bottom = bounds(find("single tiles"))
    y = (top + bottom) // 2
    for place in (100, 200):
        # On a slow device all that comes of such a short swipe can be a touch.
        for _ in range(4):
            shell(f"input swipe {(left + right) // 2 + 40} {y} {(left + right) // 2 - 40} {y} 40")
            time.sleep(1.5)
            if any((node.get("text") or "").endswith(f"single {place}") for node in nodes()):
                break
        expect(f"a fling gets one view on, to {place}", f"middle [0-9]+ single {place}")
    for name, what, wanted in (("free", "a drag scrolls both ways at once", "true true"), ("locked", "or only one, if the app says so", "true false")):
        left, top, right, bottom = bounds(find(f"{name} pane"))
        size = right - left
        shell(f"input swipe {right - 20} {bottom - 20} {int(right - 20 - 0.7 * size)} {int(bottom - 20 - 0.25 * size)} 500")
        expect(what, f"{name} {wanted}")
    time.sleep(2)
    picture = Picture()
    picture.shows("scroll bars don't show by themselves", "bars", (0.975, 0.1, "white"))
    seen = []
    tap("Flash")
    end = time.time() + 6
    while time.time() < end and (not seen or seen[-1] >= 235):
        picture.take()
        seen.append(min(picture.color("bars", 0.975, 0.1)))
    check("scrollIndicatorsFlash shows them", seen[-1] < 235, seen)
    time.sleep(9)
    picture.take()
    picture.shows("for a moment", "bars", (0.975, 0.1, "white"))

    show("listSections", "First")
    names = ("First", "one", "Second", "two", "Third", "three", "Fourth", "four")
    first, one, second, two, third, three, fourth, four = (bounds(find(n)) for n in names)
    dp = int(re.findall(r"\d+", shell("wm density"))[-1]) / 160
    near = lambda a, b: abs(a - b * dp) < 3 * dp
    check("a section has its own margins at the sides", near(second[0] - first[0], 60) and near(two[0] - one[0], 60), (first, one, second, two))
    check("and above and below", near((third[1] - two[3]) - (second[1] - one[3]), 50) and near((fourth[1] - three[3]) - (second[1] - one[3]), 50),
          (one, second, two, third, three, fourth))
    tap("Higher")
    time.sleep(1.5)
    latest.clear()
    moved = [bounds(find(n)) for n in names]
    check("headers get the least height", moved[2][3] - moved[1][3] >= 90 * dp > second[3] - one[3], (moved, one, second))
    check("next to their rows", abs((moved[3][1] - moved[2][3]) - (two[1] - second[3])) < 8 * dp, (moved, second, two))

    show("chartLabels", "chart labels")
    legend, day, visits = (bounds(find(t)) for t in ("Our legend", "Weekday", "Visits"))
    middle = lambda b: ((b[0] + b[2]) / 2, (b[1] + b[3]) / 2)
    check("a chart's legend is above it at the end, and the title of its x axis below in the middle",
          legend[3] < visits[1] and day[1] > visits[3] and middle(legend)[0] > middle(day)[0], (legend, day, visits))
    check("a title at the side is read along it", visits[0] < day[0] and visits[3] - visits[1] > visits[2] - visits[0], visits)
    picture = Picture()
    check("a plot has its own height and background", *all_about(
        "styled", (0.5, 0.1, (255, 255, 255)), (0.5, 0.35, (230, 51, 51)), (0.5, 0.9, (255, 255, 255))))

    show("modifierForms", "search false .*")
    picture = Picture()
    red, _, blue = picture.color("multiplied", 0.5, 0.5)
    check("colorMultiply takes the blue away", red > 230 and blue < 25, (red, blue))
    first, last = picture.color("gradient", 0.03, 0.5), picture.color("gradient", 0.97, 0.5)
    check("a gradient is a background", first[0] > 220 and first[2] < 35 and last[2] > 220 and last[0] < 35, (first, last))
    touch(find("hold me"), hold=900)
    expect("a long press tells of the press too", "pressed down long up")
    tap("Ask")
    expect("an alert shows an item", "number seven")
    tap("Close")
    check("and closes", find("number seven", seconds=1) is None)
    touch(control("EditText"))
    time.sleep(1)
    check("a field has the keyboard", "mInputShown=true" in shell("dumpsys input_method"))
    tap("Leave")
    time.sleep(1)
    check("which goes when the app takes the focus away", "mInputShown=true" not in shell("dumpsys input_method"))
    tap("Find")
    expect("the app shows a search", "search true '' ")
    tap("token blue")
    expect("a suggested token is taken", "search true '' blue")
    tap("Remove")
    expect("and removed again", "search true '' ")
    tap("Stop")
    expect("the app ends the search", "search false '' ")

    show("fonts", "Hamburgefonts s")
    widths = {}
    for letter in "scpefr":
        left, _, right, _ = bounds(find("Hamburgefonts " + letter))
        widths[letter] = right - left
    check("condensed, compressed and expanded letters differ in width", widths["p"] < widths["c"] < widths["s"] < widths["e"], widths)
    check("a serif font is another one", widths["f"] != widths["s"], widths)
    check("a part of a text can be condensed", abs(widths["r"] - widths["c"]) < widths["s"] * 0.05, widths)

    show("textDetails", "selected nothing")
    tap("Select word")
    tap("first word")
    expect("a field tells where its cursor is", "selected at [0-9]+")
    tap("Select word")
    time.sleep(1)
    shell("input text new")
    expect("what the app selects is typed over", "first new")
    expect("and the cursor is after it", "selected at 9")
    global which_windows
    if SDK >= 31:
        below = bounds(find("fruit "))
        tap("fruit")
        which_windows = "--windows"
        time.sleep(1)
        expect("a field in use has suggestions", "try banana")
        check("over the page, which stays as it is", bounds(find("fruit "))[1] == below[1] and bounds(find("try apple"))[1] < below[3] + 40, below)
        shell("input text apr")
        time.sleep(1)
        latest.clear()
        check("which follow what is typed", find("try apricot") is not None and find("try banana", seconds=1) is None)
        tap("try apricot")
        which_windows = ""
        time.sleep(1)
        expect("a suggestion fills the field in", "fruit apricot")
        # With a keyboard, from the field that has the focus.
        shell("input keyevent DEL")
        time.sleep(1)
        for key in "DPAD_DOWN", "ENTER":
            shell("input keyevent " + key)
            time.sleep(1)
        expect("Down and Return choose a suggestion", "fruit apricot")

    show("spacers", "spacers")
    if "mInputShown=true" in shell("dumpsys input_method"):
        back()
        latest.clear()
    boxes = [bounds(find(name)) for name in ("one", "two", "three", "four")]
    unit = (boxes[0][2] - boxes[0][0]) / 100
    heights = [round((bottom - top) / unit) for _, top, _, bottom in boxes]
    check("a view that fills leaves a spacer only its least length", heights == [100, 80, 50, 50], heights)
    left, _, right, _ = bounds(control("EditText"))
    lines = [bounds(find(name)) for name in ("top", "between", "bottom")]
    gaps = [round((low[1] - high[3]) / unit) for high, low in zip(lines, lines[1:])]
    check("padding is part of a least size around it, not of one within it", gaps == [80, 120], gaps)
    check("and so does a text field", (right - left) / unit > 160, (left, right, unit))

    show("layout", "first")
    (_, y1, _, _), (_, y2, _, _) = bounds(find("first")), bounds(find("second"))
    tap("Turn")
    time.sleep(1)
    (_, y3, _, _), (_, y4, _, _) = bounds(find("first")), bounds(find("second"))
    check("AnyLayout changes from a row to a column", y1 == y2 and y4 > y3, (y1, y2, y3, y4))
    left, top, right, bottom = bounds(find("aspect"))
    check("aspectRatio sets the height", abs((right - left) / max(bottom - top, 1) - 3) < 0.05, (left, top, right, bottom))
    expect("ViewThatFits takes the first that fits", "fits")
    width = int(re.findall(r"(\d+)x\d+", shell("wm size"))[-1])
    step = bounds(find("column 1"))[0] - bounds(find("column 0"))[0]
    check("containerRelativeFrame divides the container", abs(step - width / 2) < width * 0.03, step)
    check("a lazy row builds what is near", find("column 49", seconds=1) is None)
    above, below = bounds(find("above")), bounds(find("below"))
    check("a divider lies between", below[1] > above[3], (above, below))
    cells = [bounds(find(f"cell {i}")) for i in range(4)]
    check("a lazy grid fills its rows first", cells[0][0] == cells[1][0] < cells[2][0] and cells[0][1] == cells[2][1] < cells[1][1], cells)
    check("part of an app can go from right to left", bounds(find("starts"))[0] > width * 0.7 > bounds(find("ends"))[2])
    left, _, right, _ = bounds(find("fixed"))
    check("fixedSize text keeps its width, in the middle", right - left > width / 2 and abs(left + right - width) < 12, (left, right))


SDK = int(shell("getprop ro.build.version.sdk"))
if "mDreamingLockscreen=true" in shell("wm dismiss-keyguard; sleep 1; dumpsys window"):
    sys.exit("The device is locked. Unlock it and keep it awake, then run this again.")
rotation = shell("settings get system accelerometer_rotation; settings get system user_rotation").split()
night = shell("cmd uimode night").split(":")[-1].strip()
adb("uninstall", PACKAGE, check=False)
# Up to minutes on a busy CI machine.
adb("install", "-r", options.apk, timeout=400)
adb("logcat", "-c", check=False)
try:
    if options.screens or options.half == 2:
        start()
        screens()
    else:
        run()
except Exception as error:
    print(f"FAIL  {type(error).__name__}: {error}", flush=True)
    failures.append(repr(error))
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
