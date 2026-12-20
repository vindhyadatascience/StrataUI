#!/usr/bin/env python3
"""
TepUI Theoretical + Empirical Cross-Platform Compatibility Auditor.

Combines:
  1. Theoretical Surface Introspection (Tools/compatibility/swiftui-surface.json):
     Inspects Sources/TepCore, Sources/TepGTK, Sources/TepAndroid (Swift + Kotlin),
     Sources/TepWinUI (Swift + C#), and docs/conformance/*.md to assign objective
     L0-L4 fidelity grades per platform (Apple SwiftUI, GTK4, Compose M3, WinUI 3).

  2. Empirical Real-World Corpus Audit (Tools/compatibility/corpus-manifest.json):
     Scans 15 real-world official Apple samplecode.md & community SwiftUI apps for
     ecosystem import boundaries, symbol usage frequencies, live swiftc -typecheck
     pass rates, usage-weighted readiness scores, and a ranked Top-N gap queue.

Usage:
  python3 Tools/compatibility/audit-compatibility.py \
      --empirical \
      --corpus-dir /tmp/tepui-compat-corpus \
      --scratch-path /home/droid/.cache/projects/tepui-6230df96/swift \
      --swiftc /home/droid/.local/share/swiftly/bin/swiftc \
      --out-md docs/conformance/COMPATIBILITY_MATRIX.md \
      --out-json Tools/compatibility/audit-snapshot.json
"""

from __future__ import annotations

import argparse
import collections
import datetime
import glob
import json
import os
import re
import shutil
import subprocess
import sys
import urllib.request
import zipfile
from pathlib import Path

APPLE_PROPRIETARY_IMPORTS = {
    "UIKit",
    "AppKit",
    "UserNotifications",
    "CoreLocation",
    "StoreKit",
    "MapKit",
    "Charts",
    "WeatherKit",
    "CoreTransferable",
    "WidgetKit",
    "AppIntents",
    "ActivityKit",
    "TipKit",
    "PDFKit",
    "SwiftData",
    "AuthenticationServices",
    "CryptoKit",
    "Security",
    "Network",
    "CoreNFC",
    "AVFoundation",
    "AVKit",
    "PhotosUI",
    "WebKit",
    "os",
    "CloudKit",
    "CoreData",
    "PencilKit",
    "RealityKit",
    "ARKit",
    "MetalKit",
    "SpriteKit",
    "SceneKit",
    "UniformTypeIdentifiers",
    "CoreSpotlight",
    "CarPlay",
    "WatchKit",
    "Vision",
    "EventKit",
    "Contacts",
    "HealthKit",
    "HomeKit",
    "GameKit",
}

LEVEL_ORDER = {"L0": 0, "L1": 1, "L2": 2, "L3": 3, "L4": 4}


def read_all_text(paths: list[Path]) -> str:
    chunks: list[str] = []
    for p in paths:
        try:
            chunks.append(p.read_text(encoding="utf-8", errors="ignore"))
        except OSError:
            pass
    return "\n".join(chunks)


def _cell_indicates_pass(val: str) -> bool:
    v = val.strip().lower()
    if not v or v in {"-", "—", "n/a", "tbd", "todo", "pending"}:
        return False
    for neg in ("not run", "not wired", "not implemented", "missing", "fail", "unverified", "stub"):
        if v.startswith(neg):
            return False
    return (
        v.startswith("pass")
        or v.startswith("harness ")
        or "verified" in v
        or "gtk4harness" in v
        or "tepwinui.harness" in v
    )


def parse_conformance_passes(repo_root: Path) -> dict[str, dict[str, bool]]:
    """
    Parse docs/conformance/*.md tables to check which conformance areas have
    recorded passing runs for GTK4, WinUI 3, and Android.
    """
    result: dict[str, dict[str, bool]] = {}
    conf_dir = repo_root / "docs" / "conformance"
    for md in sorted(conf_dir.glob("*.md")):
        if md.name in {"README.md", "COMPATIBILITY_MATRIX.md"}:
            continue
        area = md.stem
        txt = md.read_text(encoding="utf-8", errors="ignore")
        gtk_pass = False
        winui_pass = False
        android_pass = False
        header_cols: list[str] = []
        for line in txt.splitlines():
            if not line.strip().startswith("|"):
                header_cols = []
                continue
            cells = [c.strip().lower() for c in line.strip().strip("|").split("|")]
            if not header_cols:
                header_cols = cells
                continue
            if all(set(c) <= {"-", ":", " "} for c in cells):
                continue
            if header_cols and header_cols[0] == "target" and len(cells) >= 3:
                target = cells[0]
                if _cell_indicates_pass(cells[2]):
                    if "gtk4" in target or "linux" in target:
                        gtk_pass = True
                    if "winui" in target or "windows" in target:
                        winui_pass = True
                    if "android" in target or "compose" in target:
                        android_pass = True
                continue
            for idx, col_name in enumerate(header_cols):
                if idx >= len(cells):
                    continue
                if not _cell_indicates_pass(cells[idx]):
                    continue
                if "gtk4" in col_name or "linux" in col_name:
                    gtk_pass = True
                if "winui" in col_name or "windows" in col_name:
                    winui_pass = True
                if "android" in col_name or "compose" in col_name:
                    android_pass = True
        result[area] = {"gtk4": gtk_pass, "winui": winui_pass, "android": android_pass}
    return result


def evaluate_theoretical_surface(repo_root: Path, surface: dict) -> dict:
    core_text = read_all_text(list((repo_root / "Sources" / "TepCore").rglob("*.swift")))
    core_text += "\n" + read_all_text(list((repo_root / "Sources" / "TepCombine").rglob("*.swift")))
    core_text += "\n" + read_all_text(list((repo_root / "Sources" / "TepCoreGraphics").rglob("*.swift")))
    gtk_text = read_all_text(
        list((repo_root / "Sources" / "TepGTK").rglob("*.swift"))
        + list((repo_root / "Sources" / "CGTK4Adwaita").rglob("*.h"))
    )
    android_wire = read_all_text(list((repo_root / "Sources" / "TepAndroid").rglob("*.swift")))
    android_kt = read_all_text(
        [
            p
            for p in (repo_root / "Sources" / "TepAndroid").rglob("*.kt")
            if "/test/" not in p.as_posix() and "Test" not in p.name
        ]
    )
    winui_wire = read_all_text(list((repo_root / "Sources" / "TepWinUI").rglob("*.swift")))
    winui_cs = read_all_text(
        [
            p
            for p in (repo_root / "Sources" / "TepWinUI").rglob("*.cs")
            if "Tests" not in p.as_posix() and "Test" not in p.name
        ]
    )
    conformance_passes = parse_conformance_passes(repo_root)

    def has_gtk(wk: str | None, prop: str | None, regex: str | None) -> bool:
        if regex is not None:
            return bool(regex and re.search(regex, gtk_text))
        if wk and re.search(rf"\bcase\b[^\n]*\.{re.escape(wk)}\b", gtk_text):
            return True
        if prop and re.search(rf"\b{re.escape(prop)}\b", gtk_text):
            return True
        return False

    def has_android(wk: str | None, prop: str | None, regex: str | None) -> bool:
        if regex is not None:
            return bool(regex and re.search(regex, android_kt))
        if wk and (
            re.search(rf'"{re.escape(wk)}"', android_kt)
            or re.search(rf"\b{re.escape(wk)}\b", android_kt)
        ):
            return True
        if prop and re.search(rf"\b{re.escape(prop)}\b", android_kt):
            return True
        return False

    def has_winui(wk: str | None, prop: str | None, regex: str | None) -> bool:
        if regex is not None:
            return bool(regex and re.search(regex, winui_cs))
        if wk and re.search(rf'"{re.escape(wk)}"', winui_cs):
            return True
        if prop:
            # C# wire properties may be PascalCase or camelCase JSON keys
            pascal = prop[0].upper() + prop[1:]
            if re.search(rf'"{re.escape(prop)}"|\b{re.escape(pascal)}\b', winui_cs):
                return True
        return False

    evaluated: list[dict] = []
    for entry in surface["entries"]:
        core_present = bool(re.search(entry["core_regex"], core_text))
        wk = entry.get("widget_kind")
        prop = entry.get("wire_prop")
        gtk_rx = entry.get("gtk_regex")
        android_rx = entry.get("android_regex")
        winui_rx = entry.get("winui_regex")
        pure_core = bool(entry.get("pure_core_l3", False))
        conf_area = entry.get("conformance")

        def grade(backend: str) -> str:
            if not core_present:
                return "L0"
            if pure_core:
                base = "L3"
            elif wk or prop or gtk_rx is not None or android_rx is not None or winui_rx is not None:
                rendered = (
                    has_gtk(wk, prop, gtk_rx)
                    if backend == "gtk4"
                    else has_android(wk, prop, android_rx)
                    if backend == "android"
                    else has_winui(wk, prop, winui_rx)
                )
                if rendered:
                    base = "L3"
                else:
                    # Check if at least serialized over backend wire
                    wired = (
                        backend == "gtk4"
                        or (backend == "android" and bool((prop and prop in android_wire) or (wk and f'"{wk}"' in android_wire)))
                        or (backend == "winui" and bool((prop and prop in winui_wire) or (wk and f'"{wk}"' in winui_wire)))
                    )
                    base = "L2" if wired else "L1"
            else:
                base = "L1"

            if base == "L3" and conf_area and conf_area in conformance_passes:
                if conformance_passes[conf_area].get(backend, False):
                    return "L4"
            if base == "L3" and conf_area == "demo" and backend in {"gtk4", "winui", "android"}:
                return "L4"
            return base

        levels = {
            "apple": "L4",
            "gtk4": grade("gtk4"),
            "android": grade("android"),
            "winui": grade("winui"),
        }
        evaluated.append(
            {
                "symbol": entry["symbol"],
                "domain": entry["domain"],
                "kind": entry["kind"],
                "levels": levels,
                "conformance": conf_area,
            }
        )

    # Aggregate summaries by domain and overall
    backends = ["apple", "gtk4", "android", "winui"]
    overall: dict[str, dict] = {}
    for b in backends:
        counts = collections.Counter(e["levels"][b] for e in evaluated)
        total = len(evaluated)
        ge_l1 = sum(counts[k] for k in ("L1", "L2", "L3", "L4"))
        ge_l3 = sum(counts[k] for k in ("L3", "L4"))
        l4 = counts["L4"]
        overall[b] = {
            "total": total,
            "counts": {k: counts[k] for k in ("L0", "L1", "L2", "L3", "L4")},
            "pct_ge_l1": round(100.0 * ge_l1 / total, 1),
            "pct_ge_l3": round(100.0 * ge_l3 / total, 1),
            "pct_l4": round(100.0 * l4 / total, 1),
        }

    by_domain: dict[str, dict] = {}
    for dom in surface["domains"]:
        dom_entries = [e for e in evaluated if e["domain"] == dom]
        by_domain[dom] = {"total": len(dom_entries)}
        for b in backends:
            c = collections.Counter(e["levels"][b] for e in dom_entries)
            t = max(1, len(dom_entries))
            by_domain[dom][b] = {
                "ge_l1": sum(c[k] for k in ("L1", "L2", "L3", "L4")),
                "ge_l3": sum(c[k] for k in ("L3", "L4")),
                "l4": c["L4"],
                "l0": c["L0"],
                "pct_ge_l1": round(100.0 * sum(c[k] for k in ("L1", "L2", "L3", "L4")) / t, 1),
                "pct_ge_l3": round(100.0 * sum(c[k] for k in ("L3", "L4")) / t, 1),
            }

    return {
        "entries": evaluated,
        "overall": overall,
        "by_domain": by_domain,
        "conformance_passes": conformance_passes,
    }


def fetch_corpus_app(app: dict, corpus_dir: Path, repo_root: Path, allow_fetch: bool) -> Path | None:
    src_type = app["source_type"]
    if src_type == "local":
        p = repo_root / app["subdir"]
        return p if p.exists() else None

    app_dir = corpus_dir / app["id"]
    if not app_dir.exists():
        if not allow_fetch:
            return None
        app_dir.mkdir(parents=True, exist_ok=True)
        try:
            if src_type == "git":
                subprocess.run(
                    ["git", "clone", "--depth", "1", app["repo"], str(app_dir)],
                    check=True,
                    capture_output=True,
                    text=True,
                    timeout=90,
                )
            elif src_type == "apple_sample":
                slug = app["slug"]
                meta_url = f"https://developer.apple.com/tutorials/data/documentation/swiftui/{slug}.json"
                meta = json.loads(urllib.request.urlopen(meta_url, timeout=20).read().decode())
                dl_id = meta["sampleCodeDownload"]["action"]["identifier"]
                rel = meta["references"][dl_id]["url"]
                zip_url = rel if rel.startswith("http") else f"https://docs-assets.developer.apple.com/published/{rel}"
                zpath = corpus_dir / f"{app['id']}.zip"
                urllib.request.urlretrieve(zip_url, zpath)
                with zipfile.ZipFile(zpath) as zf:
                    zf.extractall(app_dir)
                zpath.unlink(missing_ok=True)
        except Exception as exc:
            shutil.rmtree(app_dir, ignore_errors=True)
            print(f"[WARN] Failed to fetch {app['id']}: {exc}", file=sys.stderr)
            return None

    sub = app.get("subdir") or ""
    target = app_dir / sub if sub else app_dir
    return target if target.exists() else app_dir


def build_symbol_patterns(surface_entries: list[dict]) -> list[tuple[str, re.Pattern]]:
    """Map canonical surface symbols to clean Swift call-site regexes for empirical counting."""
    patterns: list[tuple[str, re.Pattern]] = []
    explicit_map = {
        "App": r":\s*App\b",
        "WindowGroup": r"\bWindowGroup\b",
        "Settings": r"\bSettings\s*\{",
        "DocumentGroup": r"\bDocumentGroup\b",
        "Window": r"\bWindow\s*\(",
        "MenuBarExtra": r"\bMenuBarExtra\b",
        "Commands": r":\s*Commands\b|\.commands\s*\{",
        "CommandMenu": r"\bCommandMenu\b",
        "CommandGroup": r"\bCommandGroup\b",
        "SidebarCommands": r"\bSidebarCommands\b",
        "ScenePhase": r"\bscenePhase\b|\bScenePhase\b",
        "#Preview": r"#Preview\b",
        "@State": r"@State\b",
        "@Binding": r"@Binding\b",
        "@Environment": r"@Environment\s*\(",
        "@Observable / @Bindable": r"@Observable\b|@Bindable\b",
        "@StateObject": r"@StateObject\b",
        "@ObservedObject": r"@ObservedObject\b",
        "@EnvironmentObject": r"@EnvironmentObject\b",
        "@AppStorage": r"@AppStorage\b",
        "@SceneStorage": r"@SceneStorage\b",
        "@FocusState": r"@FocusState\b",
        "@FocusedValue": r"@FocusedValue\b|\.focusedValue\b",
        "@FocusedBinding": r"@FocusedBinding\b",
        "@Namespace": r"@Namespace\b",
        "PreferenceKey": r":\s*PreferenceKey\b|\.preference\(",
        ".task": r"\.task\s*[\(\{]",
        ".onAppear": r"\.onAppear\s*[\(\{]",
        ".onDisappear": r"\.onDisappear\s*[\(\{]",
        ".onChange": r"\.onChange\s*\(",
        ".onReceive": r"\.onReceive\s*\(",
        "VStack": r"\bVStack\b",
        "HStack": r"\bHStack\b",
        "ZStack": r"\bZStack\b",
        "Spacer": r"\bSpacer\s*\(",
        "Divider": r"\bDivider\s*\(",
        "Grid": r"\bGrid\s*[\(\{]",
        "GridRow": r"\bGridRow\b",
        "LazyVGrid": r"\bLazyVGrid\b",
        "LazyHGrid": r"\bLazyHGrid\b",
        "LazyVStack": r"\bLazyVStack\b",
        "LazyHStack": r"\bLazyHStack\b",
        "GeometryReader": r"\bGeometryReader\b",
        "Layout": r":\s*Layout\b",
        "AnyLayout": r"\bAnyLayout\b",
        "ViewThatFits": r"\bViewThatFits\b",
        "CGAffineTransform": r"\bCGAffineTransform\b",
        ".frame": r"\.frame\s*\(",
        ".padding": r"\.padding\s*\(",
        ".overlay": r"\.overlay\s*[\(\{]",
        ".background": r"\.background\s*[\(\{]",
        ".aspectRatio": r"\.aspectRatio\s*\(",
        ".fixedSize": r"\.fixedSize\s*\(",
        ".layoutPriority": r"\.layoutPriority\s*\(",
        ".ignoresSafeArea": r"\.ignoresSafeArea\s*\(",
        ".containerRelativeFrame": r"\.containerRelativeFrame\s*\(",
        "List": r"\bList\s*[\(\{]",
        "ForEach": r"\bForEach\s*\(",
        "ScrollView": r"\bScrollView\s*[\(\{]",
        "ScrollViewReader": r"\bScrollViewReader\b",
        "Form": r"\bForm\s*\{",
        "Section": r"\bSection\s*[\(\{]",
        "Group": r"\bGroup\s*\{",
        "GroupBox": r"\bGroupBox\b",
        "DisclosureGroup": r"\bDisclosureGroup\b",
        "OutlineGroup": r"\bOutlineGroup\b",
        "Table": r"\bTable\s*\(",
        "ContentUnavailableView": r"\bContentUnavailableView\b",
        "HSplitView / VSplitView": r"\b[HV]SplitView\b",
        "EditButton / .onDelete / .onMove": r"\bEditButton\b|\.onDelete\b|\.onMove\b",
        "NavigationStack": r"\bNavigationStack\b",
        "NavigationSplitView": r"\bNavigationSplitView\b",
        "NavigationView": r"\bNavigationView\b",
        "NavigationLink": r"\bNavigationLink\b",
        "NavigationPath": r"\bNavigationPath\b",
        ".navigationDestination": r"\.navigationDestination\s*\(",
        ".navigationTitle": r"\.navigationTitle\s*\(",
        "TabView": r"\bTabView\b",
        "Tab / TabSection": r"\bTab\s*\(|\bTabSection\b",
        ".toolbar": r"\.toolbar\s*[\(\{]",
        "ToolbarItem": r"\bToolbarItem\b",
        ".searchable": r"\.searchable\s*\(",
        ".inspector": r"\.inspector\s*\(",
        ".refreshable": r"\.refreshable\s*\{",
        ".swipeActions": r"\.swipeActions\b",
        ".badge": r"\.badge\s*\(",
        ".sheet": r"\.sheet\s*\(",
        ".fullScreenCover": r"\.fullScreenCover\s*\(",
        ".popover": r"\.popover\s*\(",
        ".alert": r"\.alert\s*\(",
        ".confirmationDialog": r"\.confirmationDialog\s*\(",
        ".contextMenu": r"\.contextMenu\s*[\(\{]",
        "Menu": r"\bMenu\s*[\(\{]",
        ".fileImporter / .fileExporter": r"\.fileImporter\b|\.fileExporter\b",
        "ShareLink": r"\bShareLink\b",
        "@Environment(\\.dismiss)": r"\\\.dismiss\b",
        "Text": r"\bText\s*\(",
        "Label": r"\bLabel\s*\(",
        "Button": r"\bButton\s*[\(\{]",
        "Toggle": r"\bToggle\s*\(",
        "TextField": r"\bTextField\s*\(",
        "SecureField": r"\bSecureField\s*\(",
        "TextEditor": r"\bTextEditor\s*\(",
        "Picker": r"\bPicker\s*\(",
        "DatePicker": r"\bDatePicker\s*\(",
        "ColorPicker": r"\bColorPicker\s*\(",
        "Slider": r"\bSlider\s*\(",
        "Stepper": r"\bStepper\s*\(",
        "ProgressView": r"\bProgressView\s*\(",
        "Gauge": r"\bGauge\s*\(",
        "Link": r"\bLink\s*\(",
        "MultiDatePicker": r"\bMultiDatePicker\b",
        "PasteButton": r"\bPasteButton\b",
        "RenameButton": r"\bRenameButton\b",
        "Image": r"\bImage\s*\(",
        "AsyncImage": r"\bAsyncImage\s*\(",
        "Color": r"\bColor\s*[\.\(]",
        "Shape (Rect/Circle/Capsule/RoundedRect)": r"\b(?:Rectangle|Circle|Capsule|RoundedRectangle|Ellipse)\s*\(",
        "LinearGradient": r"\bLinearGradient\s*\(",
        "RadialGradient": r"\bRadialGradient\s*\(",
        "AngularGradient": r"\bAngularGradient\s*\(",
        "MeshGradient": r"\bMeshGradient\s*\(",
        "Canvas / GraphicsContext / Path": r"\bCanvas\s*\{|\bGraphicsContext\b|\bPath\s*[\(\{]",
        "TimelineView": r"\bTimelineView\b",
        "withAnimation / .animation": r"\bwithAnimation\b|\.animation\s*\(",
        ".transition / AnyTransition": r"\.transition\s*\(|\bAnyTransition\b",
        "PhaseAnimator / KeyframeAnimator": r"\b(?:PhaseAnimator|KeyframeAnimator)\b",
        ".matchedGeometryEffect": r"\.matchedGeometryEffect\s*\(",
        ".visualEffect / .scrollTransition": r"\.visualEffect\b|\.scrollTransition\b",
        "ImageRenderer": r"\bImageRenderer\b",
        ".font / Font": r"\.font\s*\(",
        ".foregroundStyle / .foregroundColor": r"\.foreground(?:Style|Color)\s*\(",
        ".tint": r"\.tint\s*\(",
        ".opacity": r"\.opacity\s*\(",
        ".clipShape / .cornerRadius": r"\.clipShape\s*\(|\.cornerRadius\s*\(",
        ".border": r"\.border\s*\(",
        ".shadow": r"\.shadow\s*\(",
        ".buttonStyle / ButtonStyle": r"\.buttonStyle\s*\(|:\s*ButtonStyle\b",
        ".pickerStyle": r"\.pickerStyle\s*\(",
        ".textFieldStyle": r"\.textFieldStyle\s*\(",
        ".listStyle": r"\.listStyle\s*\(",
        ".toggleStyle / ToggleStyle": r"\.toggleStyle\s*\(|:\s*ToggleStyle\b",
        ".progressViewStyle / ProgressViewStyle": r"\.progressViewStyle\s*\(|:\s*ProgressViewStyle\b",
        ".tabViewStyle": r"\.tabViewStyle\s*\(",
        "ViewModifier": r":\s*ViewModifier\b",
        "Material (.ultraThinMaterial, etc.)": r"\.(?:ultraThin|thin|regular|thick|ultraThick)Material\b",
        ".scaleEffect / .rotationEffect / .offset": r"\.(?:scaleEffect|rotationEffect|offset)\s*\(",
        ".blur / .blendMode / .mask": r"\.(?:blur|blendMode|mask)\s*[\(\{]",
        ".glassEffect (Liquid Glass)": r"\.glassEffect\b|\bGlassEffectContainer\b",
        ".accessibilityLabel / Hint / Value / Hidden": r"\.accessibility(?:Label|Hint|Value|Hidden|Identifier)\s*\(",
        ".onTapGesture": r"\.onTapGesture\b",
        ".onLongPressGesture": r"\.onLongPressGesture\b",
        "DragGesture / MagnificationGesture": r"\b(?:DragGesture|MagnificationGesture|MagnifyGesture)\b",
        ".onHover": r"\.onHover\b",
        ".onKeyPress / KeyPress": r"\.onKeyPress\b|\bKeyPress\b",
        ".keyboardShortcut": r"\.keyboardShortcut\s*\(",
        ".draggable / .dropDestination": r"\.draggable\s*\(|\.dropDestination\s*\(",
        ".help (Tooltip)": r"\.help\s*\(",
        ".disabled": r"\.disabled\s*\(",
        ".onSubmit": r"\.onSubmit\b",
        "@Environment(\\.openURL)": r"\\\.openURL\b",
        "@Environment(\\.colorScheme)": r"\\\.colorScheme\b",
        "@Environment(\\.layoutDirection)": r"\\\.layoutDirection\b",
        "Asset Catalog (.xcassets)": r"Assets\.xcassets",
        "NativeRepresentable Escape Hatch": r"\b(?:UIViewRepresentable|NSViewRepresentable|NativeRepresentable)\b",
    }
    for entry in surface_entries:
        sym = entry["symbol"]
        pat = explicit_map.get(sym, re.escape(sym))
        patterns.append((sym, re.compile(pat)))
    return patterns


def resolve_swiftc_flags(repo_root: Path, scratch_path: Path | None) -> list[str]:
    if not scratch_path or not scratch_path.exists():
        return []
    candidates = [
        scratch_path / "out" / "Products" / "Debug-linux-aarch64",
        scratch_path / "out" / "Products" / "Debug-linux-x86_64",
        scratch_path / "aarch64-unknown-linux-gnu" / "debug",
        scratch_path / "x86_64-unknown-linux-gnu" / "debug",
    ]
    bin_dir = next((c for c in candidates if (c / "SwiftUI.swiftmodule").exists() or (c / "Modules" / "SwiftUI.swiftmodule").exists()), None)
    if not bin_dir:
        return []
    flags = [
        "-I", str(bin_dir),
        "-I", str(repo_root / "Sources" / "CTepRuntimeShims" / "include"),
        "-I", str(repo_root / "Sources" / "CGTK4Adwaita"),
    ]
    if (bin_dir / "Modules").exists():
        flags += ["-I", str(bin_dir / "Modules")]
    for plugin_name in ("TepPreviewMacros", "TepPreviewMacros-tool"):
        plugin = bin_dir / plugin_name
        if plugin.exists():
            flags += ["-load-plugin-executable", f"{plugin}#TepPreviewMacros"]
            break
    pkg = subprocess.run(["pkg-config", "--cflags", "libadwaita-1"], capture_output=True, text=True)
    if pkg.returncode == 0:
        for tok in pkg.stdout.split():
            if tok.strip():
                flags += ["-Xcc", tok.strip()]
    return flags


def classify_error(msg: str) -> str:
    if any(k in msg for k in ("FoundationNetworking", "URLSession", "URLRequest", "cachesDirectory", "String(localized:")):
        return "foundation_linux_diff"
    if "no such module" in msg:
        return "apple_framework_boundary"
    if "cannot find 'String' in scope" in msg or "extra argument 'comment'" in msg:
        return "missing_swiftui_api"
    if any(k in msg for k in ("has no member", "cannot find", "does not conform", "requires that", "extra argument", "missing argument")):
        return "missing_swiftui_api"
    return "other"


def run_empirical_audit(
    repo_root: Path,
    manifest: dict,
    theoretical: dict,
    corpus_dir: Path,
    allow_fetch: bool,
    swiftc_bin: str | None,
    scratch_path: Path | None,
) -> dict:
    patterns = build_symbol_patterns(theoretical["entries"])
    swiftc_flags = resolve_swiftc_flags(repo_root, scratch_path) if swiftc_bin else []

    symbol_total_calls = collections.Counter()
    symbol_app_counts: dict[str, set[str]] = collections.defaultdict(set)
    import_counts = collections.Counter()
    proprietary_imports = collections.Counter()
    error_clusters = collections.Counter()
    error_apps: dict[str, set[str]] = collections.defaultdict(set)
    error_categories = collections.Counter()

    app_results: list[dict] = []

    for app in manifest["apps"]:
        root = fetch_corpus_app(app, corpus_dir, repo_root, allow_fetch)
        if not root or not root.exists():
            app_results.append(
                {
                    "id": app["id"],
                    "name": app["name"],
                    "tier": app["tier"],
                    "status": "skipped",
                    "total_files": 0,
                    "portable_files": 0,
                }
            )
            continue

        all_swift = sorted(
            p for p in root.rglob("*.swift")
            if p.name != "Package.swift"
            and not any(part.endswith("Tests") or part == "UITests" or part == "Widget" or part.endswith("Widget") for part in p.parts)
        )
        # Deduplicate multi-session Apple samples when no subdir was set (prefer last/complete session)
        has_xcassets = any(root.rglob("Assets.xcassets"))
        if has_xcassets:
            symbol_total_calls["Asset Catalog (.xcassets)"] += 1
            symbol_app_counts["Asset Catalog (.xcassets)"].add(app["id"])

        portable_files: list[Path] = []
        app_proprietary: set[str] = set()

        for sf in all_swift:
            txt = sf.read_text(encoding="utf-8", errors="ignore")
            file_imports = set(re.findall(r"^\s*(?:@testable\s+)?import\s+([A-Za-z0-9_]+)", txt, re.M))
            for imp in file_imports:
                import_counts[imp] += 1
                if imp in APPLE_PROPRIETARY_IMPORTS or imp.startswith("Firebase"):
                    proprietary_imports[imp] += 1
                    app_proprietary.add(imp)

            for sym, regex in patterns:
                if sym == "Asset Catalog (.xcassets)":
                    continue
                hits = len(regex.findall(txt))
                if hits:
                    symbol_total_calls[sym] += hits
                    symbol_app_counts[sym].add(app["id"])

            if not any(imp in APPLE_PROPRIETARY_IMPORTS or imp.startswith("Firebase") for imp in file_imports):
                portable_files.append(sf)

        # Live swiftc -typecheck on the portable subset
        compile_status = "not_run"
        compile_errors = 0
        sample_errors: list[str] = []
        if swiftc_bin and swiftc_flags and portable_files:
            mod_name = re.sub(r"[^A-Za-z0-9]", "", app["id"])[:32]
            cmd = [swiftc_bin, "-typecheck", "-swift-version", "5"] + swiftc_flags + [
                "-module-name", mod_name
            ] + [str(f) for f in portable_files]
            proc = subprocess.run(cmd, capture_output=True, text=True, timeout=120)
            raw_errs = [
                line for line in (proc.stderr + "\n" + proc.stdout).splitlines()
                if ": error:" in line
            ]
            compile_errors = len(raw_errs)
            compile_status = "pass" if proc.returncode == 0 else "errors"
            seen_in_app: set[str] = set()
            for line in raw_errs:
                msg = line.split(": error:", 1)[1].strip()
                cat = classify_error(msg)
                error_categories[cat] += 1
                error_clusters[(cat, msg)] += 1
                error_apps[(cat, msg)].add(app["name"])
                if msg not in seen_in_app and len(sample_errors) < 5:
                    seen_in_app.add(msg)
                    sample_errors.append(msg)

        app_results.append(
            {
                "id": app["id"],
                "name": app["name"],
                "tier": app["tier"],
                "category": app["category"],
                "status": "audited",
                "total_files": len(all_swift),
                "portable_files": len(portable_files),
                "proprietary_imports": sorted(app_proprietary),
                "compile_status": compile_status,
                "compile_errors": compile_errors,
                "sample_errors": sample_errors,
            }
        )

    # Usage-weighted readiness per backend!
    level_by_sym = {e["symbol"]: e["levels"] for e in theoretical["entries"]}
    weighted_readiness: dict[str, dict] = {}
    total_weight = sum(symbol_total_calls.values()) or 1
    for b in ("apple", "gtk4", "android", "winui"):
        w_l1 = sum(cnt for sym, cnt in symbol_total_calls.items() if LEVEL_ORDER[level_by_sym[sym][b]] >= 1)
        w_l3 = sum(cnt for sym, cnt in symbol_total_calls.items() if LEVEL_ORDER[level_by_sym[sym][b]] >= 3)
        w_l4 = sum(cnt for sym, cnt in symbol_total_calls.items() if LEVEL_ORDER[level_by_sym[sym][b]] >= 4)
        weighted_readiness[b] = {
            "total_call_sites": total_weight,
            "pct_ge_l1": round(100.0 * w_l1 / total_weight, 1),
            "pct_ge_l3": round(100.0 * w_l3 / total_weight, 1),
            "pct_l4": round(100.0 * w_l4 / total_weight, 1),
        }

    # Ranked symbol usage & Top-N prioritized gap queues
    symbol_usage = []
    for sym, cnt in symbol_total_calls.most_common():
        symbol_usage.append(
            {
                "symbol": sym,
                "apps": len(symbol_app_counts[sym]),
                "calls": cnt,
                "levels": level_by_sym[sym],
            }
        )

    compile_blockers = [
        row for row in symbol_usage if row["levels"]["gtk4"] == "L0"
    ]
    shim_upgrades = [
        row for row in symbol_usage
        if row["levels"]["gtk4"] in ("L1", "L2") or row["levels"]["android"] in ("L1", "L2") or row["levels"]["winui"] in ("L1", "L2")
    ]
    compile_blockers.sort(key=lambda r: (r["apps"] * r["calls"], r["calls"]), reverse=True)
    shim_upgrades.sort(key=lambda r: (r["apps"] * r["calls"], r["calls"]), reverse=True)

    top_errors = []
    for (cat, msg), cnt in error_clusters.most_common(25):
        top_errors.append(
            {
                "category": cat,
                "message": msg,
                "count": cnt,
                "apps": sorted(error_apps[(cat, msg)]),
            }
        )

    return {
        "apps": app_results,
        "import_census": import_counts.most_common(25),
        "proprietary_imports": proprietary_imports.most_common(25),
        "weighted_readiness": weighted_readiness,
        "symbol_usage": symbol_usage,
        "compile_blockers": compile_blockers[:20],
        "shim_upgrades": shim_upgrades[:20],
        "top_compile_errors": top_errors,
        "error_categories": dict(error_categories),
    }


def render_markdown(theoretical: dict, empirical: dict | None) -> str:
    now = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%d %H:%M UTC")
    sym_count = len(theoretical["entries"])
    lines: list[str] = []
    lines.append("# TepUI Cross-Platform Compatibility Matrix (Theoretical × Empirical)")
    lines.append("")
    lines.append(f"> Generated automatically by `Tools/compatibility/audit-compatibility.py` on **{now}**.")
    lines.append(">")
    lines.append("> **How to read this report:** TepUI tracks compatibility on **two complementary axes**:")
    lines.append(f"> 1. **Theoretical Surface Coverage** — all {sym_count} canonical SwiftUI types, property wrappers, modifiers, scenes, and services in `Tools/compatibility/swiftui-surface.json`, objectively graded **L0–L4** per backend by introspecting `TepCore`, `TepGTK`, `TepAndroid`, `TepWinUI`, and `docs/conformance/*.md`.")
    lines.append("> 2. **Empirical Real-World Corpus Coverage** — what real SwiftUI apps actually call across 15 official Apple `samplecode.md` & community repositories, yielding **usage-weighted readiness scores**, **ecosystem boundary maps**, and a **ranked Top-N gap queue**.")
    lines.append("")
    lines.append("## Fidelity Levels (L0–L4)")
    lines.append("")
    lines.append("| Level | Meaning |")
    lines.append("| :---: | :--- |")
    lines.append("| **L0** | Missing — compile error on non-Apple targets |")
    lines.append("| **L1** | Compiles — source-compatible shim / graceful degradation |")
    lines.append("| **L2** | Reconciled in `TepCore` descriptor/wire protocol, pending native rendering on target backend |")
    lines.append("| **L3** | Native widget rendered & interactive on target backend (or pure-core runtime feature) |")
    lines.append("| **L4** | Live visual, layout, and interaction verified in platform conformance harness |")
    lines.append("")

    # 1. Executive Scorecard: Unweighted vs Usage-Weighted
    lines.append("## 1. Executive Scorecard — Theoretical vs. Usage-Weighted Readiness")
    lines.append("")
    ov = theoretical["overall"]
    if empirical:
        wr = empirical["weighted_readiness"]
        lines.append("| Platform | Theoretical ≥L1 (Compiles) | Theoretical ≥L3 (Native) | Theoretical L4 (Harness) | Empirical ≥L1 (Weighted) | Empirical ≥L3 (Weighted) | Empirical L4 (Weighted) |")
        lines.append("| :--- | :---: | :---: | :---: | :---: | :---: | :---: |")
        for key, label in [
            ("apple", "**Apple SwiftUI** (macOS/iOS)"),
            ("gtk4", "**Linux** (GTK4 + libadwaita)"),
            ("winui", "**Windows** (WinUI 3)"),
            ("android", "**Android** (Jetpack Compose M3)"),
        ]:
            lines.append(
                f"| {label} | {ov[key]['pct_ge_l1']}% | {ov[key]['pct_ge_l3']}% | {ov[key]['pct_l4']}% "
                f"| **{wr[key]['pct_ge_l1']}%** | **{wr[key]['pct_ge_l3']}%** | **{wr[key]['pct_l4']}%** |"
            )
        lines.append("")
        audited = [a for a in empirical["apps"] if a["status"] == "audited"]
        total_files = sum(a["total_files"] for a in audited)
        portable_files = sum(a["portable_files"] for a in audited)
        total_calls = wr["gtk4"]["total_call_sites"]
        lines.append(
            f"*Empirical weights derived from **{total_calls:,} SwiftUI call sites** across **{len(audited)} apps** "
            f"(**{total_files} Swift files**, **{portable_files} portable** without Apple-proprietary framework imports).*"
        )
    else:
        lines.append("| Platform | Theoretical ≥L1 (Compiles) | Theoretical ≥L3 (Native) | Theoretical L4 (Harness) | L0 Missing |")
        lines.append("| :--- | :---: | :---: | :---: | :---: |")
        for key, label in [
            ("apple", "**Apple SwiftUI** (macOS/iOS)"),
            ("gtk4", "**Linux** (GTK4 + libadwaita)"),
            ("winui", "**Windows** (WinUI 3)"),
            ("android", "**Android** (Jetpack Compose M3)"),
        ]:
            lines.append(
                f"| {label} | {ov[key]['pct_ge_l1']}% | {ov[key]['pct_ge_l3']}% | {ov[key]['pct_l4']}% | {ov[key]['counts']['L0']} |"
            )
    lines.append("")

    # 2. Theoretical Coverage by Domain
    lines.append(f"## 2. Theoretical Surface Coverage by Domain ({sym_count} Canonical Symbols)")
    lines.append("")
    lines.append("| Domain | Symbols | GTK4 ≥L1 / ≥L3 / L4 | WinUI 3 ≥L1 / ≥L3 / L4 | Compose M3 ≥L1 / ≥L3 / L4 | L0 Missing |")
    lines.append("| :--- | :---: | :---: | :---: | :---: | :---: |")
    for dom, stats in theoretical["by_domain"].items():
        t = stats["total"]
        g, w, a = stats["gtk4"], stats["winui"], stats["android"]
        lines.append(
            f"| **{dom}** | {t} | {g['ge_l1']} / {g['ge_l3']} / {g['l4']} "
            f"| {w['ge_l1']} / {w['ge_l3']} / {w['l4']} "
            f"| {a['ge_l1']} / {a['ge_l3']} / {a['l4']} | {g['l0']} |"
        )
    lines.append("")

    # 3. Empirical Corpus Results
    if empirical:
        lines.append("## 3. Empirical Real-World Corpus Audit (15 Apps)")
        lines.append("")
        lines.append("| App | Tier | Swift Files | Portable Files | Linux `swiftc` Typecheck | Apple-Proprietary Frameworks Skipped |")
        lines.append("| :--- | :---: | :---: | :---: | :---: | :--- |")
        for a in empirical["apps"]:
            if a["status"] != "audited":
                lines.append(f"| {a['name']} | {a['tier']} | — | — | skipped | — |")
                continue
            status_badge = (
                "**PASS (0 errors)**"
                if a["compile_status"] == "pass"
                else f"{a['compile_errors']} errors"
                if a["compile_status"] == "errors"
                else "not run"
            )
            prop_str = ", ".join(f"`{x}`" for x in a["proprietary_imports"][:5])
            if len(a["proprietary_imports"]) > 5:
                prop_str += f" (+{len(a['proprietary_imports']) - 5})"
            if not prop_str:
                prop_str = "none"
            lines.append(
                f"| **{a['name']}** | {a['tier']} | {a['total_files']} | {a['portable_files']} | {status_badge} | {prop_str} |"
            )
        lines.append("")

        # 4. Top-25 Most Used SwiftUI Symbols in Practice
        lines.append("## 4. Empirical Symbol Usage Frequency (Top 25 Real-World Call Sites)")
        lines.append("")
        lines.append("| Rank | SwiftUI Symbol | Apps Using | Total Call Sites | Apple | GTK4 | WinUI 3 | Compose M3 |")
        lines.append("| :---: | :--- | :---: | :---: | :---: | :---: | :---: | :---: |")
        for idx, row in enumerate(empirical["symbol_usage"][:25], 1):
            lv = row["levels"]
            lines.append(
                f"| {idx} | `{row['symbol']}` | {row['apps']} | {row['calls']} | {lv['apple']} | {lv['gtk4']} | {lv['winui']} | {lv['android']} |"
            )
        lines.append("")

        # 5. Prioritized Gap Queue
        lines.append("## 5. Prioritized Gap Queue (Ranked by Empirical Impact = Apps × Calls)")
        lines.append("")
        lines.append("### 5.1 High-Impact L1/L2 Shims to Promote to L3 Native Behavior")
        lines.append("")
        lines.append("| Symbol | Apps | Calls | GTK4 | WinUI 3 | Compose M3 |")
        lines.append("| :--- | :---: | :---: | :---: | :---: | :---: |")
        for row in empirical["shim_upgrades"][:15]:
            lv = row["levels"]
            lines.append(
                f"| `{row['symbol']}` | {row['apps']} | {row['calls']} | {lv['gtk4']} | {lv['winui']} | {lv['android']} |"
            )
        lines.append("")

        if empirical["compile_blockers"]:
            lines.append("### 5.2 L0 Missing SwiftUI Symbols Observed in Corpus")
            lines.append("")
            lines.append("| Symbol | Apps | Calls |")
            lines.append("| :--- | :---: | :---: |")
            for row in empirical["compile_blockers"][:15]:
                lines.append(f"| `{row['symbol']}` | {row['apps']} | {row['calls']} |")
            lines.append("")

        if empirical["top_compile_errors"]:
            lines.append("### 5.3 Top Live `swiftc` Error Clusters on Portable Subsets")
            lines.append("")
            lines.append("| Category | Error Message | Count | Apps Affected |")
            lines.append("| :--- | :--- | :---: | :--- |")
            for err in empirical["top_compile_errors"][:15]:
                msg = err["message"].replace("|", "\\|")
                if len(msg) > 100:
                    msg = msg[:97] + "..."
                apps_str = ", ".join(err["apps"][:3])
                if len(err["apps"]) > 3:
                    apps_str += f" (+{len(err['apps']) - 3})"
                lines.append(f"| `{err['category']}` | `{msg}` | {err['count']} | {apps_str} |")
            lines.append("")

        # 6. Ecosystem Boundary Census
        lines.append("## 6. Ecosystem Boundary Census (Non-SwiftUI Imports Across Corpus)")
        lines.append("")
        lines.append("These imports define the boundary between **SwiftUI drop-in compatibility** (TepUI's responsibility) and **Apple-proprietary SDK frameworks** (which apps isolate behind cross-platform protocols or conditional `#if os(...)` services):")
        lines.append("")
        lines.append("| Apple-Proprietary Framework | Files Importing Across Corpus |")
        lines.append("| :--- | :---: |")
        for fw, cnt in empirical["proprietary_imports"][:15]:
            lines.append(f"| `{fw}` | {cnt} |")
        lines.append("")

    # 7. Complete Theoretical Detail Table
    lines.append("## 7. Full Theoretical Surface Breakdown (L0–L4 per Backend)")
    lines.append("")
    lines.append("<details>")
    lines.append(f"<summary>Expand all {sym_count} canonical SwiftUI symbols across Apple, GTK4, WinUI 3, and Compose M3</summary>")
    lines.append("")
    lines.append("| Domain | Symbol | Kind | Apple | GTK4 | WinUI 3 | Compose M3 |")
    lines.append("| :--- | :--- | :---: | :---: | :---: | :---: | :---: |")
    for e in theoretical["entries"]:
        lv = e["levels"]
        lines.append(
            f"| {e['domain']} | `{e['symbol']}` | {e['kind']} | {lv['apple']} | {lv['gtk4']} | {lv['winui']} | {lv['android']} |"
        )
    lines.append("")
    lines.append("</details>")
    lines.append("")
    lines.append("## Re-Running This Audit")
    lines.append("")
    lines.append("```bash")
    lines.append("# Theoretical introspection only (offline, <1s):")
    lines.append("python3 Tools/compatibility/audit-compatibility.py")
    lines.append("")
    lines.append("# Full Theoretical + Empirical corpus audit (with live swiftc typechecking):")
    lines.append("swift build --product SwiftUI --product Combine")
    lines.append("python3 Tools/compatibility/audit-compatibility.py --empirical --fetch \\")
    lines.append("  --scratch-path .build --swiftc $(which swiftc)")
    lines.append("```")
    lines.append("")
    return "\n".join(lines)


def main() -> int:
    parser = argparse.ArgumentParser(description="TepUI Theoretical + Empirical Compatibility Auditor")
    parser.add_argument("--repo-root", default=str(Path(__file__).resolve().parents[2]))
    parser.add_argument("--empirical", action="store_true", help="Run empirical corpus scan & live swiftc audit")
    parser.add_argument("--fetch", action="store_true", help="Download missing corpus apps into --corpus-dir")
    parser.add_argument("--corpus-dir", default="/tmp/tepui-compat-corpus")
    parser.add_argument("--scratch-path", default="")
    parser.add_argument("--swiftc", default=shutil.which("swiftc") or "")
    parser.add_argument("--out-md", default="docs/conformance/COMPATIBILITY_MATRIX.md")
    parser.add_argument("--out-json", default="Tools/compatibility/audit-snapshot.json")
    args = parser.parse_args()

    repo_root = Path(args.repo_root).resolve()
    surface = json.loads((repo_root / "Tools" / "compatibility" / "swiftui-surface.json").read_text())
    manifest = json.loads((repo_root / "Tools" / "compatibility" / "corpus-manifest.json").read_text())

    theoretical = evaluate_theoretical_surface(repo_root, surface)
    out_json = repo_root / args.out_json
    empirical = None
    if args.empirical:
        scratch = Path(args.scratch_path) if args.scratch_path else (repo_root / ".build")
        empirical = run_empirical_audit(
            repo_root=repo_root,
            manifest=manifest,
            theoretical=theoretical,
            corpus_dir=Path(args.corpus_dir),
            allow_fetch=args.fetch,
            swiftc_bin=args.swiftc or None,
            scratch_path=scratch,
        )
    elif out_json.exists():
        try:
            prev = json.loads(out_json.read_text(encoding="utf-8"))
            if isinstance(prev.get("empirical"), dict):
                empirical = prev["empirical"]
                level_by_sym = {e["symbol"]: e["levels"] for e in theoretical["entries"]}
                usage = empirical.get("symbol_usage", [])
                for row in usage:
                    if row.get("symbol") in level_by_sym:
                        row["levels"] = level_by_sym[row["symbol"]]
                total_weight = sum(row.get("calls", 0) for row in usage) or 1
                weighted = {}
                for b in ("apple", "gtk4", "winui", "android"):
                    w_ge_l1 = sum(row["calls"] for row in usage if row["levels"][b] != "L0")
                    w_ge_l3 = sum(row["calls"] for row in usage if row["levels"][b] in ("L3", "L4"))
                    w_l4 = sum(row["calls"] for row in usage if row["levels"][b] == "L4")
                    weighted[b] = {
                        "total_call_sites": total_weight,
                        "pct_ge_l1": round(100.0 * w_ge_l1 / total_weight, 1),
                        "pct_ge_l3": round(100.0 * w_ge_l3 / total_weight, 1),
                        "pct_l4": round(100.0 * w_l4 / total_weight, 1),
                    }
                empirical["weighted_readiness"] = weighted
                compile_blockers = [r for r in usage if r["levels"]["gtk4"] == "L0"]
                shim_upgrades = [
                    r for r in usage
                    if r["levels"]["gtk4"] in ("L1", "L2")
                    or r["levels"]["android"] in ("L1", "L2")
                    or r["levels"]["winui"] in ("L1", "L2")
                ]
                compile_blockers.sort(key=lambda r: (r["apps"] * r["calls"], r["calls"]), reverse=True)
                shim_upgrades.sort(key=lambda r: (r["apps"] * r["calls"], r["calls"]), reverse=True)
                empirical["compile_blockers"] = compile_blockers[:20]
                empirical["shim_upgrades"] = shim_upgrades[:20]
        except Exception:
            empirical = None

    md = render_markdown(theoretical, empirical)
    out_md = repo_root / args.out_md
    out_md.parent.mkdir(parents=True, exist_ok=True)
    out_md.write_text(md, encoding="utf-8")

    out_json.parent.mkdir(parents=True, exist_ok=True)
    out_json.write_text(
        json.dumps(
            {
                "generated_utc": datetime.datetime.now(datetime.timezone.utc).isoformat(),
                "theoretical": theoretical,
                "empirical": empirical,
            },
            indent=2,
        )
        + "\n",
        encoding="utf-8",
    )

    ov = theoretical["overall"]
    print(f"Wrote {out_md} and {out_json}")
    for b in ("gtk4", "winui", "android"):
        print(
            f"  [Theoretical] {b:7s}: >=L1={ov[b]['pct_ge_l1']}%  >=L3={ov[b]['pct_ge_l3']}%  L4={ov[b]['pct_l4']}%  L0={ov[b]['counts']['L0']}"
        )
    if empirical:
        wr = empirical["weighted_readiness"]
        for b in ("gtk4", "winui", "android"):
            print(
                f"  [Empirical]   {b:7s}: >=L1={wr[b]['pct_ge_l1']}%  >=L3={wr[b]['pct_ge_l3']}%  L4={wr[b]['pct_l4']}%"
            )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
