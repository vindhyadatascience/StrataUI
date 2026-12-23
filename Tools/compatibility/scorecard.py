#!/usr/bin/env python3
"""The compatibility scorecard, from checks that ran.

  scorecard.py render [--check]      writes docs/conformance/COMPATIBILITY_MATRIX.md from evidence.txt
                                     (--check: fails if it is out of date, or names checks that don't exist)
  scorecard.py verify [--swift EVENTS] [--gtk DIR] [--winui DIR] [--android DIR] [--device LOG]
                                     fails if a check that evidence.txt names did not run and pass; each option
                                     gives one kind of result, and only the kinds given are looked at
  scorecard.py corpus DIR --build BIN [--app ID ...]
                                     compiles outside apps (corpus-manifest.json) and writes corpus-results.json. Run it on Linux
                                     after `swift build`. Apps that DIR doesn't hold are downloaded to it (1.6 GB in all).
"""
import argparse, collections, concurrent.futures, datetime, io, json, re, shutil, subprocess, sys, urllib.request, zipfile
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
HERE = ROOT / "Tools/compatibility"
MATRIX = ROOT / "docs/conformance/COMPATIBILITY_MATRIX.md"
WHERE = {"shared": "Shared logic", "gtk": "Linux", "winui": "Windows", "android": "Android"}
MARK = {"works": "✅ works", "shown": "🟡 shown", None: "untested"}


def surface():
    return json.loads((HERE / "swiftui-surface.json").read_text())


def evidence():
    """symbol -> {"checks": [(where, level, check)], "gaps": [(where, text)]}"""
    known = {e["symbol"] for e in surface()["entries"]}
    result, current = {}, None
    for number, line in enumerate((HERE / "evidence.txt").read_text().splitlines(), 1):
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        if line.startswith("["):
            name = line[1:-1]
            if name not in known or name in result:
                sys.exit(f"evidence.txt:{number}: {'given twice' if name in result else 'not in swiftui-surface.json'}: {name}")
            current = result[name] = {"checks": [], "gaps": []}
            continue
        kind, second, rest = line.split(" ", 2)
        if kind == "gap" and second in (*WHERE, "all"):
            current["gaps"].append((second, rest))
        elif kind in WHERE and second in ("works", "shown"):
            current["checks"].append((kind, second, rest))
        else:
            sys.exit(f"evidence.txt:{number}: can't read: {line}")
    return result


def source_of(where, check):
    """The kind of result that a check is in, and its name there."""
    if where == "shared":
        return "swift", check
    if check.startswith("test: "):
        return ("android" if where == "android" else "swift"), check[6:]
    if check.startswith("device: "):
        return "device", check[8:]
    return where, check


def all_checks():
    return sorted({source_of(where, check) for entry in evidence().values() for where, _, check in entry["checks"]})


# MARK: Checks that exist

def missing_from_sources():
    swift = [m.replace('\\"', '"') for f in (ROOT / "Tests").rglob("*.swift")
             for m in re.findall(r'@Test\(\s*"((?:[^"\\]|\\.)*)"', f.read_text())]
    kotlin = set(re.findall(r"@Test\b(?:(?!\bfun\b)[\s\S]){0,300}\bfun (\w+)", "\n".join(
        f.read_text() for f in (ROOT / "Sources/TepAndroid/Android/src/test").rglob("*.kt"))))
    harness = (ROOT / "Examples/GTK4Harness/GTK4HarnessMain.swift").read_text()
    winui = (ROOT / "Sources/TepWinUI/WinUIHost/TepWinUI.Harness/Scenarios.cs").read_text()
    ran = re.search(r"foreach \(\$scenario in ([^)]*)\)", (ROOT / ".github/workflows/ci.yml").read_text()).group(1)
    device = (ROOT / "Tests/AndroidDevice/device_test.py").read_text()
    exists = {
        "swift": lambda c: any(name.startswith(c) for name in swift),
        "gtk": lambda c: f'"{c}"' in harness,
        "winui": lambda c: c.split(": ", 1)[1] in winui and f'"{c.split(": ", 1)[0]}"' in ran,
        "android": lambda c: c in kotlin,
        "device": lambda c: any(f'{call}("{c}"' in device for call in ("expect", "check", "shows")),
    }
    return [f"{kind}: {check}" for kind, check in all_checks() if not exists[kind](check)]


# MARK: Checks that passed

def passed(kind, path):
    """Whether a check passed, from the results at `path`."""
    path = Path(path)
    if kind == "swift":
        # The file of `swift test --event-stream-output-path`: the console can lose lines.
        events = [json.loads(line)["payload"] for line in path.read_text().splitlines() if line.strip()]
        log = "\n".join(m["text"] for e in events if e.get("kind") == "testEnded" for m in e["messages"])
        good = re.findall(r'Test "(.*?)"(?: with \d+ test cases?)? passed after', log)
        bad = re.findall(r'Test "(.*?)"(?: with \d+ test cases?)? failed after', log)
        return lambda c: any(n.startswith(c) for n in good) and not any(n.startswith(c) for n in bad)
    if kind == "gtk":
        lines = {line for f in path.glob("*.log") for line in f.read_text().splitlines()}
        return lambda c: f"PASS {c}" in lines and not any(line.startswith(f"FAIL {c}:") for line in lines)
    if kind == "winui":
        def ok(check):
            log = path / f"{check.split(': ', 1)[0]}.log"
            return log.exists() and "PASS: scenario" in log.read_text(errors="replace")
        return ok
    if kind == "android":
        good = {case.get("name") for f in path.rglob("TEST-*.xml") for case in ET.parse(f).iter("testcase")
                if not {child.tag for child in case} & {"failure", "error", "skipped"}}
        return lambda c: c in good
    log = path.read_text(errors="replace")
    return lambda c: re.search(rf"^ok +{re.escape(c)}$", log, re.M) is not None and f"FAIL  {c}" not in log


def verify(options):
    failed = 0
    for kind in ("swift", "gtk", "winui", "android", "device"):
        path = getattr(options, kind)
        if not path:
            continue
        checks = [check for k, check in all_checks() if k == kind]
        ok = passed(kind, path)
        bad = [check for check in checks if not ok(check)]
        print(f"{kind}: {len(checks) - len(bad)} of {len(checks)} checks that the scorecard names passed")
        for check in bad:
            print(f"  did not pass, or did not run: {check}")
        failed += len(bad)
    return 1 if failed else 0


# MARK: Outside apps

def download(app, folder):
    target = folder / app["id"]
    if target.exists():
        return
    part = folder / f"{app['id']}.part"
    shutil.rmtree(part, ignore_errors=True)
    try:
        if app["source_type"] == "git":
            subprocess.run(["git", "clone", "-q", "--depth", "1", app["repo"], str(part)], check=True, timeout=300)
            if app.get("commit"):
                subprocess.run(["git", "-C", str(part), "fetch", "-q", "--depth", "1", "origin", app["commit"]], check=True, timeout=300)
                subprocess.run(["git", "-C", str(part), "checkout", "-q", app["commit"]], check=True, timeout=60)
        else:
            page = json.load(urllib.request.urlopen(
                f"https://developer.apple.com/tutorials/data/documentation/swiftui/{app['slug']}.json", timeout=30))
            url = page["references"][page["sampleCodeDownload"]["action"]["identifier"]]["url"]
            if not url.startswith("http"):
                url = f"https://docs-assets.developer.apple.com/published/{url}"
            zipfile.ZipFile(io.BytesIO(urllib.request.urlopen(url, timeout=300).read())).extractall(part)
        part.rename(target)
    except Exception as error:
        print(f"{app['name']}: can't download it: {error}", file=sys.stderr)


def compile_app(app, folder, binaries):
    download(app, folder)
    root = folder / app["id"] / (app.get("subdir") or "")
    if not root.exists():
        return {"name": app["name"], "set": app["set"], "found": False}
    files = [f for r in (root, *(folder / app["id"] / also for also in app.get("also", []))) for f in sorted(r.rglob("*.swift"))
             if f.name != "Package.swift" and not any(part.endswith(("Tests", "Widget")) for part in f.relative_to(r).parts)]
    modules = {m.stem for d in (binaries, binaries / "Modules") for m in d.glob("*.swiftmodule")} | {
        "os.log", "Swift", "Foundation", "FoundationNetworking", "Observation", "Dispatch", "_Concurrency", "Synchronization", "RegexBuilder"}
    # `import struct A.B` needs the module A, but `import A.B` a submodule, which is only in Apple's SDK.
    imports = {f: {module if kind else module + sub for kind, module, sub in re.findall(
        r"^\s*(?:@\w+(?:\(\w+\))?\s+)*(?:(?:public|package|internal|fileprivate|private)\s+)?import\s+(?:(struct|class|enum|func|protocol|typealias|let|var)\s+)?(\w+)((?:\.\w+)*)",
        f.read_text(errors="replace"), re.M)} for f in files}
    # As docs/GettingStarted.md says, for targets that import these; it also makes canImport(UIKit) true.
    aliases = [m for m in ("UIKit", "AppKit") if f"Tep{m}" in modules and any(m in i for i in imports.values())]
    modules |= set(aliases)
    own = app.get("module") or re.sub(r"\W", "", app["id"])
    used = [f for f in files if imports[f] <= modules]
    absent = collections.Counter(m for f in files for m in imports[f] - modules)
    left_out = "\n".join(f.read_text(errors="replace") for f in files if f not in used)
    plugin = next(p for p in (binaries / "TepPreviewMacros-tool", binaries / "TepPreviewMacros") if p.exists())
    # Without -continue-building-after-errors, files in batches after the first failure go unchecked and look clean.
    command = ["swiftc", "-typecheck", "-continue-building-after-errors", "-parse-as-library", "-swift-version", "5", "-enable-bare-slash-regex", "-module-name", own, "-diagnostic-style", "llvm",
               "-I", str(binaries), "-I", str(binaries / "Modules"), "-I", str(ROOT / "Sources/CTepRuntimeShims/include"),
               "-Xcc", f"-fmodule-map-file={ROOT / 'Sources/CTepAppleSubmodules/include/module.modulemap'}",
               "-I", str(ROOT / "Sources/CGTK4Adwaita"), "-load-plugin-executable", f"{plugin}#TepPreviewMacros"]
    # As docs/GettingStarted.md says, for files that import only Foundation.
    for module in ("Observation", "FoundationNetworking", "Combine", "SwiftUI"):
        command += ["-Xfrontend", "-import-module", "-Xfrontend", module]
    for module in aliases:
        command += ["-module-alias", f"{module}=Tep{module}"]
    if sys.platform == "linux":
        flags = subprocess.run(["pkg-config", "--cflags", "libadwaita-1"], capture_output=True, text=True).stdout.split()
        command += [part for flag in flags for part in ("-Xcc", flag)]
    # SwiftPM writes this for a package with resources.
    generated = folder / "module.swift"
    generated.write_text("import Foundation\nextension Bundle { static let module = Bundle.main }\n")
    if any((parent / "Package.swift").exists() for parent in (root, *root.parents) if folder in parent.parents):
        command.append(str(generated))
    # Xcode generates these, and the TepResourceSymbols plugin does for a package.
    symbols = folder / f"{app['id']}-symbols.swift"
    subprocess.run([str(binaries / "tepui"), "symbols", str(root / app.get("catalogs", "")), "--out", str(symbols)], check=True, timeout=60)
    command.append(str(symbols))
    output = subprocess.run(command + [str(f) for f in used], capture_output=True, text=True, timeout=300).stderr if used else ""
    errors, ours = set(), collections.Counter()
    for path, line, message in re.findall(r"^(/[^:\n]+):(\d+):\d+: error: (.*)$", output, re.M):
        name = re.search(r"cannot find (?:type )?'(\w+)'|has no member '(\w+)'", message)
        name = name and (name.group(1) or name.group(2))
        # A name from a file that was left out says nothing about TepUI.
        outside = bool(name and re.search(rf"\b(?:struct|class|enum|protocol|actor|func|var|let|typealias|case)\s+{name}\b", left_out))
        if (path, line, message) not in errors:
            errors.add((path, line, message))
            ours["from a file left out" if outside else message] += 1
    broken = {path for path, _, _ in errors}
    if not errors and "error:" in output:
        ours[next(l for l in output.splitlines() if "error:" in l)[:200]] += 1
        broken = {str(f) for f in used}
    if any(message.startswith("no such module") for message in ours):
        broken = {str(f) for f in used}  # The compiler stops there, without looking at the other files.
    return {
        "name": app["name"], "set": app["set"], "found": True, "files": len(files), "tried": len(used),
        "clean": len([f for f in used if str(f) not in broken]), "errors": len(errors),
        "absent": [m for m, _ in absent.most_common()],
        # The score of these apps stays honest only while nobody fixes TepUI for them.
        "messages": [] if app["set"] == "measured" else ours.most_common(12),
    }


def corpus(options):
    apps = [a for a in json.loads((HERE / "corpus-manifest.json").read_text())["apps"] if not options.app or a["id"] in options.app]
    with concurrent.futures.ThreadPoolExecutor(4) as pool:
        results = list(pool.map(lambda a: compile_app(a, Path(options.folder), Path(options.build).resolve()), apps))
    for r in results:
        print(r["name"], "not found" if not r["found"] else f'{r["clean"]} of {r["files"]} files compile, {r["tried"]} tried, {r["errors"]} errors')
        for message, count in r.get("messages", []):
            print(f"    {count} × {message}")
    if missing := [r["name"] for r in results if not r["found"]]:
        print("Not written, since these are missing:", ", ".join(missing))
        return 1
    if not options.app:
        commit = subprocess.run(["git", "rev-parse", "--short", "HEAD"], cwd=ROOT, capture_output=True, text=True).stdout.strip()
        (HERE / "corpus-results.json").write_text(json.dumps(
            {"date": datetime.date.today().isoformat(), "commit": commit, "apps": results}, indent=1) + "\n")
    return 0


# MARK: The report

SETS = {
    "reference": ("Reference apps", "Gaps found in these were fixed."),
    "open": ("New apps used to find gaps", "Chosen by a rule in `corpus-manifest.json`, before any was compiled."),
    "measured": ("New apps that are only measured", "Chosen by the same rule. Their errors aren't looked at, so this is the fairest number."),
}

def level(entry, where):
    levels = {l for w, l, _ in entry["checks"] if w == where}
    return "works" if "works" in levels else "shown" if levels else None


def summary():
    data, entries = evidence(), surface()["entries"]
    empty = {"checks": [], "gaps": []}
    return {where: collections.Counter(level(data.get(e["symbol"], empty), where) for e in entries) for where in WHERE}


def render():
    data, all_symbols = evidence(), surface()
    entries, counts = all_symbols["entries"], summary()
    empty = {"checks": [], "gaps": []}
    out = [
        "# What works where", "",
        "<!-- Written by Tools/compatibility/scorecard.py from Tools/compatibility/evidence.txt. Edit that file, not this one. -->", "",
        f"This looks at {len(entries)} parts of SwiftUI. Each claim below names a check, and CI fails if that check didn't run or didn't pass.", "",
        "- **✅ works**: a check uses it and sees the effect, such as a result, a measured place or a changed native control.",
        "- **🟡 shown**: a check only sees that it appears. It may not behave as in SwiftUI.",
        "- **untested**: no check covers it. Most of these are implemented; nothing here says that they work.", "",
        "A ✅ means that the main use is checked, not every option. **Shared logic** is the Swift code that every platform "
        "uses, tested without a native toolkit. Apple platforms aren't listed, since apps use Apple's own SwiftUI there.", "",
        "## Totals", "", "| | ✅ works | 🟡 shown | untested |", "| --- | ---: | ---: | ---: |",
    ]
    for where, title in WHERE.items():
        c = counts[where]
        out.append(f"| {title} | {c['works']} | {c['shown']} | {c[None]} |")
    out += ["", "On Android most checks use the real Compose toolkit with a stand-in for the Swift side; "
            "those marked `device` in `evidence.txt` run a release app with the real Swift library on emulators.", ""]
    gaps = [(e["symbol"], g) for e in entries for g in data.get(e["symbol"], empty)["gaps"]]
    out += ["## Known gaps", "", "| | Where | What |", "| --- | --- | --- |"]
    out += [f"| `{symbol}` | {'all' if where == 'all' else WHERE[where]} | {text} |" for symbol, (where, text) in gaps]
    out += ["", "Modifiers that TepUI accepts but ignores say so once in the console of a debug build.", ""]
    path = HERE / "corpus-results.json"
    if path.exists():
        results = json.loads(path.read_text())
        found = [a for a in results["apps"] if a["found"]]
        out += ["## Do existing apps compile?", "",
                f"Unchanged source of {len(found)} sample and open-source apps, compiled on Linux on {results['date']} (commit {results['commit']}). "
                "Compiling says nothing about how an app looks or behaves. Files that import something TepUI has no replacement for, such as "
                "another package, are left out, and count as not compiling.", "",
                "**For an app of your own, expect something like the last group.** The first has guided the work on TepUI, so it does better.", ""]
        first = {a["name"]: a["first"] for a in json.loads((HERE / "corpus-manifest.json").read_text())["apps"] if "first" in a}
        for kind, (title, about) in SETS.items():
            apps = [a for a in found if a["set"] == kind]
            if not apps:
                continue
            files, tried, clean = (sum(a[key] for a in apps) for key in ("files", "tried", "clean"))
            whole = sum(a["clean"] == a["files"] for a in apps)
            if kind != "reference":
                about += f" When they were first compiled, {sum(first[a['name']] for a in apps)} files had no errors."
            out += [f"### {title}", "", f"{about} {whole} of {len(apps)} compile completely. {clean} of {files} files have no errors, "
                    f"which is {clean * 100 // files}%, or {clean * 100 // max(tried, 1)}% of the {tried} that could be tried.", "",
                    "| App | Files without errors | Tried | Left out, for importing |", "| --- | ---: | ---: | --- |"]
            out += [f"| {a['name']} | {a['clean']} of {a['files']} | {a['tried']} | {', '.join(f'`{m}`' for m in a['absent'][:8])}{' …' if len(a['absent']) > 8 else ''} |" for a in apps]
            out.append("")
    out += ["## Everything", ""]
    for domain in all_symbols["domains"]:
        out += [f"### {domain}", "", "| | " + " | ".join(WHERE.values()) + " |", "| --- |" + " --- |" * len(WHERE)]
        for e in (e for e in entries if e["domain"] == domain):
            entry = data.get(e["symbol"], empty)
            cells = [MARK[level(entry, w)] + (" (gap)" if any(g in (w, "all") for g, _ in entry["gaps"]) else "") for w in WHERE]
            out.append(f"| `{e['symbol']}` | " + " | ".join(cells) + " |")
        out.append("")
    out += ["## Changing this", "",
            "Add a check, name it in `Tools/compatibility/evidence.txt`, then run `python3 Tools/compatibility/scorecard.py render`. "
            "The comment at the top of `evidence.txt` explains the format.", ""]
    return "\n".join(out)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("render").add_argument("--check", action="store_true")
    v = commands.add_parser("verify")
    for kind in ("swift", "gtk", "winui", "android", "device"):
        v.add_argument(f"--{kind}")
    c = commands.add_parser("corpus")
    c.add_argument("folder")
    c.add_argument("--build", required=True)
    c.add_argument("--app", nargs="*")
    options = parser.parse_args()
    if options.command == "verify":
        return verify(options)
    if options.command == "corpus":
        return corpus(options)
    missing = missing_from_sources()
    if missing:
        print("evidence.txt names checks that don't exist, or that CI doesn't run:", *missing, sep="\n  ")
        return 1
    text = render()
    if options.check:
        if MATRIX.read_text() != text:
            print(f"{MATRIX.relative_to(ROOT)} is out of date: run Tools/compatibility/scorecard.py render")
            return 1
    else:
        MATRIX.write_text(text)
    for where, title in WHERE.items():
        c = summary()[where]
        print(f"{title}: {c['works']} work, {c['shown']} shown, {c[None]} untested")
    return 0


sys.exit(main())
