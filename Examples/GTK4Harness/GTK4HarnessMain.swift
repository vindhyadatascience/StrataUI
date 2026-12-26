#if os(Linux)
import Foundation
import TepApp
import TepCore
import TepGTK

/// Live GTK4 + libadwaita conformance harness.
///
/// Opens each shared demo view from `TepApp` inside a real realized `AdwWindow`, pumps `GMainLoop`
/// until layout allocation completes, verifies real pixel bounds (`gtk_widget_compute_bounds`),
/// drives native GObject interactions, captures a software Cairo PNG screenshot and a native GTK4
/// widget-tree dump, and exits non-zero if any conformance case fails.
///
/// Usage:
///   xvfb-run -a swift run GTK4Harness --scenario all --out /tmp/gtk4-harness
///   xvfb-run -a swift run GTK4Harness --scenario spacer --out /tmp/gtk4-harness
@main
@MainActor
struct GTK4HarnessMain {
    static let allScenarios: [String] = [
        "demo", "layout", "showcase", "spacer", "presentation", "grid", "search",
        "split", "navigation", "theme", "unavailable", "decor", "symbols",
        "toolbar", "a11y", "commands", "styles", "motion", "table",
        "controls", "drawing", "gestures", "stateflow", "containers", "scenes",
        "relaunch", "documents", "quitting", "window-tabs", "windows", "app-menus",
    ]

    static func main() {
        let args = CommandLine.arguments
        var scenarioArg = "all"
        var outDir = "/tmp/gtk4-harness"

        var i = 1
        while i < args.count {
            if args[i] == "--scenario", i + 1 < args.count {
                scenarioArg = args[i + 1]
                i += 2
            } else if args[i] == "--out", i + 1 < args.count {
                outDir = args[i + 1]
                i += 2
            } else {
                i += 1
            }
        }

        try? FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)
        prepareSampleAsset(in: outDir)

        let scenarios = scenarioArg == "all" ? allScenarios : [scenarioArg]
        var failedScenarios: [String] = []
        var totalPassed = 0
        var totalFailed = 0

        for name in scenarios {
            let runner = ScenarioRunner(name: name, outDir: outDir)
            runScenario(name, runner: runner)
            runner.writeLog()
            totalPassed += runner.passedCount
            totalFailed += runner.failures.count
            if !runner.failures.isEmpty {
                failedScenarios.append(name)
            }
            let status = runner.failures.isEmpty ? "PASS" : "FAIL"
            print("[\(status)] \(name): \(runner.passedCount) passed, \(runner.failures.count) failed")
            for f in runner.failures {
                print("   FAIL \(f)")
            }
        }

        print("GTK4Harness summary: \(scenarios.count) scenarios, \(totalPassed) checks passed, \(totalFailed) failed.")
        if !failedScenarios.isEmpty {
            print("Failed scenarios: \(failedScenarios.joined(separator: ", "))")
            exit(1)
        }
        exit(0)
    }

    private static func prepareSampleAsset(in outDir: String) {
        let assetsDir = "\(outDir)/Assets"
        try? FileManager.default.createDirectory(atPath: assetsDir, withIntermediateDirectories: true)
        // 8x8 valid RGBA PNG sample image for `Image("tepui-sample")` in TepStylesDemoView.
        let samplePNG = Data([
            0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
            0x00, 0x00, 0x00, 0x08, 0x00, 0x00, 0x00, 0x08, 0x08, 0x06, 0x00, 0x00, 0x00, 0xC4, 0x0F, 0xBE,
            0x8B, 0x00, 0x00, 0x00, 0x96, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x15, 0xCA, 0xA1, 0x11, 0x02,
            0x51, 0x0C, 0x40, 0x41, 0x2A, 0xB9, 0x36, 0x68, 0x83, 0x36, 0x30, 0xA9, 0x21, 0x83, 0x39, 0x1F,
            0x81, 0xC1, 0x86, 0x0E, 0x6E, 0xD2, 0x00, 0x26, 0x06, 0x83, 0x8C, 0xC3, 0x47, 0xD0, 0x41, 0x78,
            0x7F, 0xF5, 0x9E, 0x36, 0xF9, 0xCD, 0x59, 0xBE, 0x73, 0x91, 0xCF, 0x5C, 0xE5, 0x35, 0x37, 0x39,
            0xE6, 0x21, 0xCF, 0x39, 0xE4, 0x3E, 0x6F, 0xD9, 0xE7, 0xB4, 0x29, 0x41, 0x09, 0x4A, 0x50, 0x82,
            0x12, 0x94, 0xA0, 0x04, 0x5D, 0xC1, 0x08, 0x46, 0x30, 0x82, 0x11, 0x8C, 0x60, 0x04, 0x23, 0xD8,
            0x0A, 0x4E, 0x70, 0x82, 0x13, 0x9C, 0xE0, 0x04, 0x27, 0x38, 0xC1, 0x57, 0x08, 0x42, 0x10, 0x82,
            0x10, 0x84, 0x20, 0x04, 0x21, 0x08, 0xB1, 0x42, 0x12, 0x92, 0x90, 0x84, 0x24, 0x24, 0x21, 0x09,
            0x49, 0xC8, 0x15, 0x8A, 0x50, 0x84, 0x22, 0x14, 0xA1, 0x08, 0x45, 0x28, 0x42, 0xAD, 0xD0, 0x84,
            0x26, 0x34, 0xA1, 0x09, 0x4D, 0x68, 0x42, 0x13, 0x7A, 0x9F, 0x3F, 0x0D, 0xDD, 0xB7, 0x41, 0xB6,
            0x4D, 0xF4, 0x82, 0x00, 0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
        ])
        let pngPath = "\(assetsDir)/tepui-sample.png"
        try? samplePNG.write(to: URL(fileURLWithPath: pngPath))
        setenv("TEPUI_ASSETS_DIR", assetsDir, 1)
    }

    static func runScenario(_ name: String, runner: ScenarioRunner) {
        switch name {
        case "demo": runDemo(runner)
        case "layout": runLayout(runner)
        case "showcase": runShowcase(runner)
        case "spacer": runSpacer(runner)
        case "presentation": runPresentation(runner)
        case "grid": runGrid(runner)
        case "search": runSearch(runner)
        case "split": runSplit(runner)
        case "navigation": runNavigation(runner)
        case "theme": runTheme(runner)
        case "unavailable": runUnavailable(runner)
        case "decor": runDecor(runner)
        case "symbols": runSymbols(runner)
        case "toolbar": runToolbar(runner)
        case "a11y": runA11y(runner)
        case "commands": runCommands(runner)
        case "styles": runStyles(runner)
        case "motion": runMotion(runner)
        case "table": runTable(runner)
        case "controls": runControls(runner)
        case "drawing": runDrawing(runner)
        case "gestures": runGestures(runner)
        case "stateflow": runStateFlow(runner)
        case "containers": runContainers(runner)
        case "scenes": runScenes(runner)
        case "relaunch": runRelaunch(runner)
        case "documents": runDocuments(runner)
        case "quitting": runQuitting(runner)
        case "window-tabs": runWindowTabs(runner)
        case "windows": runWindows(runner)
        case "app-menus": runAppMenus(runner)
        default:
            runner.check("harness.unknown", false, "Unknown scenario '\(name)'")
        }
    }

    // MARK: - 1. demo
    private static func runDemo(_ r: ScenarioRunner) {
        let s = GTK4HarnessSession(title: "demo", width: 700, height: 500)
        defer { s.close() }
        r.mountAndCapture(s, TepIntegrationDemoView())

        let inc = r.find(s) { $0.kind == .button && $0.properties.title == "Increment" }
        let countLbl = r.find(s) { $0.kind == .text && ($0.properties.text?.hasPrefix("Count:") ?? false) }
        r.check("demo.initial", inc != nil && countLbl != nil, "Expected Increment button and Count label")
        if let inc, let countLbl {
            s.backend.emitNativeClick(for: inc)
            s.pump(ticks: 4)
            r.check("demo.increment", s.backend.liveLabelText(for: countLbl) == "Count: 1",
                    "Got \(s.backend.liveLabelText(for: countLbl) ?? "nil")")
        }
        // Pump async .task completion ("Async: Ready")
        let asyncLbl = r.find(s) { $0.kind == .text && ($0.properties.text?.hasPrefix("Async:") ?? false) }
        if let asyncLbl {
            for _ in 0..<25 {
                if s.backend.liveLabelText(for: asyncLbl) == "Async: Ready" { break }
                s.pump(ticks: 3)
            }
            r.check("demo.async-task", s.backend.liveLabelText(for: asyncLbl) == "Async: Ready",
                    "Got \(s.backend.liveLabelText(for: asyncLbl) ?? "nil")")
        }
    }

    // MARK: - 2. layout
    private static func runLayout(_ r: ScenarioRunner) {
        let s = GTK4HarnessSession(title: "layout", width: 800, height: 600)
        defer { s.close() }
        r.mountAndCapture(s, TepLayoutDemoView())

        let leadShort = r.findText(s, "Leading short")
        let leadLong = r.findText(s, "Leading aligned, noticeably longer line")
        if let a = leadShort, let b = leadLong, let ba = s.bounds(of: a), let bb = s.bounds(of: b) {
            r.check("layout.vstack-leading", abs(ba.origin.x - bb.origin.x) <= 2.0,
                    "x diff \(ba.origin.x) vs \(bb.origin.x)")
        } else {
            r.check("layout.vstack-leading", false, "Missing leading labels")
        }

        let topLbl = r.findText(s, "Top")
        let twoLines = r.findText(s, "Two\nlines")
        if let a = topLbl, let b = twoLines, let ba = s.bounds(of: a), let bb = s.bounds(of: b) {
            r.check("layout.hstack-top", abs(ba.origin.y - bb.origin.y) <= 2.0 && bb.size.height > ba.size.height,
                    "y \(ba.origin.y) vs \(bb.origin.y), h \(ba.size.height) vs \(bb.size.height)")
        } else {
            r.check("layout.hstack-top", false, "Missing HStack labels")
        }

        let zStack = r.find(s) { $0.kind == .zStack }
        let back = r.findText(s, "Back layer text")
        let front = r.findText(s, "Front")
        if let zStack, let back, let front, let bBack = s.bounds(of: back), let bFront = s.bounds(of: front) {
            r.check("layout.zstack-overlay", s.backend.liveWidgetTypeName(for: zStack)?.hasSuffix("Overlay") == true && bFront.size.width > 0 && bBack.size.width > 0,
                    "ZStack type \(s.backend.liveWidgetTypeName(for: zStack) ?? "nil")")
        } else {
            r.check("layout.zstack-overlay", false, "Missing ZStack nodes")
        }

        let tapWrapper = r.findHandle(s) { h, d in
            d.kind == .group && s.backend.children(of: h).contains {
                s.backend.descriptor(for: $0)?.properties.text?.hasPrefix("Taps:") == true
            }
        }
        let tapsLbl = r.find(s) { $0.kind == .text && ($0.properties.text?.hasPrefix("Taps:") ?? false) }
        if let tapWrapper, let tapsLbl {
            s.backend.emitNativeTapGesture(for: tapWrapper)
            s.pump(ticks: 4)
            r.check("layout.tap-gesture", s.backend.liveLabelText(for: tapsLbl) == "Taps: 1",
                    "Got \(s.backend.liveLabelText(for: tapsLbl) ?? "nil")")
        } else {
            r.check("layout.tap-gesture", false, "Missing tap gesture target")
        }
    }

    // MARK: - 3. showcase
    private static func runShowcase(_ r: ScenarioRunner) {
        let s = GTK4HarnessSession(title: "showcase", width: 960, height: 700)
        defer { s.close() }
        r.mountAndCapture(s, TepShowcaseView())

        let tabView = r.find(s) { $0.kind == .tabView }
        r.check("tabs.adaptive", tabView != nil && s.backend.liveTabViewIsSidebar(for: tabView!) == true,
                "Expected sidebar TabView on Linux desktop")
        if let tabView {
            s.backend.emitNativeTabSelect(for: tabView, index: 1)
            s.pump(ticks: 4)
            let toggle = r.find(s) { $0.kind == .toggle }
            r.check("showcase.tab-controls", toggle != nil, "Controls tab should mount Toggle")
            s.backend.emitNativeTabSelect(for: tabView, index: 2)
            s.pump(ticks: 4)
            let canvas = r.find(s) { $0.kind == .canvas }
            r.check("showcase.tab-graphics", canvas != nil && (s.bounds(of: canvas!)?.size.height ?? 0) >= 100,
                    "Graphics tab should mount allocated Canvas")
        }
    }

    // MARK: - 4. spacer (`layout.*`)
    private static func runSpacer(_ r: ScenarioRunner) {
        let s = GTK4HarnessSession(title: "spacer", width: 700, height: 720)
        defer { s.close() }
        r.mountAndCapture(s, TepSpacerDemoView())

        // layout.spacer.push-trailing
        if let lead = r.findText(s, "Leading"), let trail = r.findText(s, "Trailing"),
           let bL = s.bounds(of: lead), let bT = s.bounds(of: trail) {
            r.check("layout.spacer.push-trailing", bT.origin.x > bL.origin.x + 300,
                    "Leading x=\(bL.origin.x), Trailing x=\(bT.origin.x)")
        } else {
            r.check("layout.spacer.push-trailing", false, "Missing Leading/Trailing")
        }

        // layout.spacer.center-between
        if let c = r.findText(s, "Centered by spacers"), let bc = s.bounds(of: c) {
            let winW = s.windowSize().width
            let center = bc.origin.x + bc.size.width / 2.0
            r.check("layout.spacer.center-between", abs(center - winW / 2.0) <= 30.0,
                    "center=\(center) vs winW/2=\(winW / 2.0)")
        } else {
            r.check("layout.spacer.center-between", false, "Missing centered label")
        }

        // layout.flexible.textfield-fills-row
        if let tf = r.find(s, matching: { $0.kind == .textField }), let btf = s.bounds(of: tf) {
            r.check("layout.flexible.textfield-fills-row", btf.size.width >= 400,
                    "TextField width=\(btf.size.width)")
        } else {
            r.check("layout.flexible.textfield-fills-row", false, "Missing TextField")
        }

        // layout.flexible.equal-max-width
        if let a = r.find(s, matching: { $0.kind == .button && $0.properties.title == "Half A" }),
           let b = r.find(s, matching: { $0.kind == .button && $0.properties.title == "Half B" }),
           let ba = s.bounds(of: a), let bb = s.bounds(of: b) {
            r.check("layout.flexible.equal-max-width",
                    abs(ba.size.width - bb.size.width) <= 8.0 && ba.size.width >= 200,
                    "Half A w=\(ba.size.width), Half B w=\(bb.size.width)")
        } else {
            r.check("layout.flexible.equal-max-width", false, "Missing Half A/B")
        }

        // layout.spacer.min-length
        if let cr = r.findText(s, "Cramped label that is wide"), let b = r.findText(s, "B"),
           let bCr = s.bounds(of: cr), let bB = s.bounds(of: b) {
            let gap = bB.origin.x - (bCr.origin.x + bCr.size.width)
            r.check("layout.spacer.min-length", gap >= 36.0, "gap=\(gap)")
        } else {
            r.check("layout.spacer.min-length", false, "Missing cramped row")
        }

        // layout.spacer.push-footer
        if let top = r.findText(s, "Top"), let foot = r.findText(s, "Footer"),
           let bTop = s.bounds(of: top), let bFoot = s.bounds(of: foot) {
            r.check("layout.spacer.push-footer", bFoot.origin.y - bTop.origin.y >= 100.0,
                    "Top y=\(bTop.origin.y), Footer y=\(bFoot.origin.y)")
        } else {
            r.check("layout.spacer.push-footer", false, "Missing Top/Footer")
        }

        // layout.frame.center & layout.frame.alignment
        if let fc = r.findText(s, "Framed center"), let bc = s.bounds(of: fc) {
            r.check("layout.frame.center", bc.size.width >= 210 && bc.size.height >= 55 && s.backend.liveLabelXAlign(for: fc) == 0.5,
                    "bounds=\(bc.size.width)x\(bc.size.height), xalign=\(s.backend.liveLabelXAlign(for: fc) ?? -1)")
        } else {
            r.check("layout.frame.center", false, "Missing Framed center")
        }
        if let fl = r.findText(s, "Framed leading"), let bl = s.bounds(of: fl) {
            r.check("layout.frame.alignment", bl.size.width >= 210 && s.backend.liveLabelXAlign(for: fl) == 0.0,
                    "bounds=\(bl.size.width)x\(bl.size.height), xalign=\(s.backend.liveLabelXAlign(for: fl) ?? -1)")
        } else {
            r.check("layout.frame.alignment", false, "Missing Framed leading")
        }
    }

    // MARK: - 5. presentation (`present.*`)
    private static func runPresentation(_ r: ScenarioRunner) {
        let s = GTK4HarnessSession(title: "presentation", width: 700, height: 550)
        defer { s.close() }
        r.mountAndCapture(s, TepPresentationDemoView())

        let alertHost = r.find(s) { $0.kind == .alert }
        let dialogHost = r.find(s) { $0.kind == .confirmationDialog }
        let sheetHost = r.find(s) { $0.kind == .sheet }
        let popHost = r.find(s) { $0.kind == .popover }
        let statusLbl = r.find(s) { $0.kind == .text && ($0.properties.text?.hasPrefix("Status:") ?? false) }
        let dismissLbl = r.find(s) { $0.kind == .text && ($0.properties.text?.hasPrefix("Sheet dismissals:") ?? false) }
        let popLbl = r.find(s) { $0.kind == .text && ($0.properties.text?.hasPrefix("Popover:") ?? false) }

        r.check("present.inline-free",
                alertHost != nil && dialogHost != nil && sheetHost != nil && popHost != nil &&
                s.backend.liveHostInlineChildCount(for: alertHost!) == 1 &&
                s.backend.liveHostInlineChildCount(for: sheetHost!) == 1 &&
                s.backend.liveHostInlineChildCount(for: popHost!) == 1,
                "Modal children must not leak inline")

        if let alertHost, let statusLbl, let showBtn = s.backend.children(of: alertHost).first {
            s.backend.emitNativeClick(for: showBtn)
            s.pump(ticks: 4)
            let labels = s.backend.liveAlertResponseLabels(for: alertHost)
            let open = s.backend.livePresentationIsDialogOpen(for: alertHost) == true
            s.backend.emitNativeAlertChoice(for: alertHost, label: "Delete")
            s.pump(ticks: 4)
            r.check("present.alert.actions", open && labels == ["Cancel", "Delete"] && s.backend.liveLabelText(for: statusLbl) == "Status: deleted",
                    "open=\(open) labels=\(labels) status=\(s.backend.liveLabelText(for: statusLbl) ?? "nil")")

            s.backend.emitNativeClick(for: showBtn)
            s.pump(ticks: 3)
            s.backend.emitNativeAlertEscape(for: alertHost)
            s.pump(ticks: 3)
            let closedAfterEsc = s.backend.livePresentationIsDialogOpen(for: alertHost) == false
            s.backend.emitNativeClick(for: showBtn)
            s.pump(ticks: 3)
            let reopened = s.backend.livePresentationIsDialogOpen(for: alertHost) == true
            s.backend.emitNativeAlertEscape(for: alertHost)
            s.pump(ticks: 3)
            r.check("present.alert.escape", closedAfterEsc && reopened && s.backend.liveLabelText(for: statusLbl) == "Status: deleted",
                    "closed=\(closedAfterEsc) reopened=\(reopened)")
        }

        if let dialogHost, let statusLbl, let pickBtn = s.backend.children(of: dialogHost).first {
            s.backend.emitNativeClick(for: pickBtn)
            s.pump(ticks: 4)
            let labels = s.backend.liveAlertResponseLabels(for: dialogHost)
            s.backend.emitNativeAlertChoice(for: dialogHost, label: "Green")
            s.pump(ticks: 4)
            r.check("present.confirmation.many-choices", labels == ["Cancel", "Red", "Green", "Blue"] && s.backend.liveLabelText(for: statusLbl) == "Status: Green",
                    "labels=\(labels) status=\(s.backend.liveLabelText(for: statusLbl) ?? "nil")")
        }

        if let sheetHost, let dismissLbl, let showBtn = s.backend.children(of: sheetHost).first {
            s.backend.emitNativeClick(for: showBtn)
            s.pump(ticks: 4)
            let doneBtn = r.find(s) { $0.kind == .button && $0.properties.title == "Done" }
            if let doneBtn {
                s.backend.emitNativeClick(for: doneBtn)
                s.pump(ticks: 10)
            }
            let afterDone = s.backend.liveLabelText(for: dismissLbl)
            s.backend.emitNativeClick(for: showBtn)
            s.pump(ticks: 10)
            s.backend.emitNativeDialogClose(for: sheetHost)
            for _ in 0..<40 {
                if s.backend.liveLabelText(for: dismissLbl) == "Sheet dismissals: 2" { break }
                s.pump(ticks: 3)
            }
            let afterClose = s.backend.liveLabelText(for: dismissLbl)
            r.check("present.sheet.dismiss", afterDone == "Sheet dismissals: 1" && afterClose == "Sheet dismissals: 2",
                    "afterDone=\(afterDone ?? "nil") afterClose=\(afterClose ?? "nil")")
        }

        if let popHost, let popLbl, let showBtn = s.backend.children(of: popHost).first {
            s.backend.emitNativeClick(for: showBtn)
            s.pump(ticks: 4)
            let openState = s.backend.livePopoverIsVisible(for: popHost) == true && s.backend.liveLabelText(for: popLbl) == "Popover: open"
            s.backend.emitNativePopoverDismiss(for: popHost)
            s.pump(ticks: 4)
            let closedState = s.backend.livePopoverIsVisible(for: popHost) == false && s.backend.liveLabelText(for: popLbl) == "Popover: closed"
            r.check("present.popover.anchor", openState && closedState, "open=\(openState) closed=\(closedState)")
        }
    }

    // MARK: - 6. grid (`grid.*`)
    private static func runGrid(_ r: ScenarioRunner) {
        let s = GTK4HarnessSession(title: "grid", width: 800, height: 680)
        defer { s.close() }
        r.mountAndCapture(s, TepGridDemoView())

        // grid.columns-align
        if let v1 = r.findText(s, "Value"), let v2 = r.findText(s, "1"),
           let b1 = s.bounds(of: v1), let b2 = s.bounds(of: v2) {
            r.check("grid.columns-align", abs(b1.origin.x - b2.origin.x) <= 2.0 && b1.origin.x > 80.0,
                    "Value x=\(b1.origin.x), '1' x=\(b2.origin.x)")
        } else {
            r.check("grid.columns-align", false, "Missing Grid cells")
        }

        // grid.lazy.flexible-3
        if let c1 = r.findText(s, "Cell 1"), let c2 = r.findText(s, "Cell 2"),
           let c3 = r.findText(s, "Cell 3"), let c4 = r.findText(s, "Cell 4"),
           let b1 = s.bounds(of: c1), let b2 = s.bounds(of: c2),
           let b3 = s.bounds(of: c3), let b4 = s.bounds(of: c4) {
            let sameRow = abs(b1.origin.y - b2.origin.y) <= 2.0 && abs(b2.origin.y - b3.origin.y) <= 2.0
            let nextRow = b4.origin.y > b1.origin.y + 10.0 && abs(b4.origin.x - b1.origin.x) <= 2.0
            r.check("grid.lazy.flexible-3", sameRow && nextRow, "b1=\(b1.origin) b3=\(b3.origin) b4=\(b4.origin)")
        } else {
            r.check("grid.lazy.flexible-3", false, "Missing LazyVGrid flexible cells")
        }

        // grid.lazy.adaptive
        if let t1 = r.findText(s, "Tile 1"), let t3 = r.findText(s, "Tile 3"), let t4 = r.findText(s, "Tile 4"),
           let b1 = s.bounds(of: t1), let b3 = s.bounds(of: t3), let b4 = s.bounds(of: t4) {
            r.check("grid.lazy.adaptive", abs(b1.origin.y - b3.origin.y) <= 2.0 && b4.origin.y > b1.origin.y + 10.0,
                    "t1=\(b1.origin) t3=\(b3.origin) t4=\(b4.origin)")
        } else {
            r.check("grid.lazy.adaptive", false, "Missing adaptive tiles")
        }

        // grid.table.columns / select / sort
        if let table = r.find(s, matching: { $0.kind == .table }),
           let selLbl = r.find(s, matching: { $0.kind == .text && ($0.properties.text?.hasPrefix("Selected:") ?? false) }) {
            let headers = s.backend.liveTableHeaderButtonLabels(for: table)
            r.check("grid.table.columns", headers == ["Name", "Kind"], "headers=\(headers)")

            let firstRow = s.backend.children(of: table).first
            if let firstRow {
                s.backend.emitNativeTableRowClick(for: firstRow)
                s.pump(ticks: 4)
                r.check("grid.table.select", s.backend.liveLabelText(for: selLbl) == "Selected: b",
                        "sel=\(s.backend.liveLabelText(for: selLbl) ?? "nil")")
            }

            s.backend.emitNativeTableHeaderSort(for: table, columnIndex: 0)
            s.pump(ticks: 4)
            let sortedFirst = s.backend.children(of: s.backend.children(of: table)[0])[0]
            r.check("grid.table.sort", s.backend.liveLabelText(for: sortedFirst) == "alpha.png" &&
                    s.backend.liveTableHeaderButtonLabels(for: table) == ["Name ▲", "Kind"],
                    "first=\(s.backend.liveLabelText(for: sortedFirst) ?? "nil")")
        } else {
            r.check("grid.table.columns", false, "Missing Table")
        }
    }

    // MARK: - 7. search (`search.*`)
    private static func runSearch(_ r: ScenarioRunner) {
        let s = GTK4HarnessSession(title: "search", width: 700, height: 550)
        defer { s.close() }
        r.mountAndCapture(s, TepSearchDemoView())

        let nav = r.find(s) { $0.kind == .navigationStack }
        let searchBar = r.find(s) { $0.kind == .searchBar }
        let matchesLbl = r.find(s) { $0.kind == .text && ($0.properties.text?.hasPrefix("Matches:") ?? false) }
        r.check("search.nav-title", nav != nil && s.backend.liveNavStackTitle(for: nav!) == "Fruit",
                "navTitle=\(nav.flatMap { s.backend.liveNavStackTitle(for: $0) } ?? "nil")")
        r.check("search.prompt", searchBar != nil && s.backend.liveSearchPlaceholder(for: searchBar!) == "Search fruit",
                "prompt=\(searchBar.flatMap { s.backend.liveSearchPlaceholder(for: $0) } ?? "nil")")
        r.check("search.content-visible", matchesLbl != nil && (s.bounds(of: matchesLbl!)?.size.height ?? 0) > 0 &&
                s.backend.liveLabelText(for: matchesLbl!) == "Matches: 5",
                "matches=\(matchesLbl.flatMap { s.backend.liveLabelText(for: $0) } ?? "nil")")

        if let searchBar, let matchesLbl {
            s.backend.emitNativeTextEdit(for: searchBar, text: "ap")
            s.pump(ticks: 4)
            r.check("search.filter", s.backend.liveLabelText(for: matchesLbl) == "Matches: 3",
                    "after 'ap': \(s.backend.liveLabelText(for: matchesLbl) ?? "nil")")
            s.backend.emitNativeTextEdit(for: searchBar, text: "")
            s.pump(ticks: 4)
            r.check("search.clear", s.backend.liveLabelText(for: matchesLbl) == "Matches: 5",
                    "after clear: \(s.backend.liveLabelText(for: matchesLbl) ?? "nil")")
        }
    }

    // MARK: - 8. split (`split.*`)
    private static func runSplit(_ r: ScenarioRunner) {
        let s = GTK4HarnessSession(title: "split", width: 900, height: 600)
        defer { s.close() }
        r.mountAndCapture(s, TepSplitViewDemoView())

        let split = r.find(s) { $0.kind == .navigationSplitView }
        let pickLbl = r.findText(s, "Pick a category")
        let cartBtn = r.find(s) { $0.kind == .button && ($0.properties.title?.hasPrefix("Cart") ?? false) }
        let links = r.findAll(s) { $0.kind == .navigationLink }

        r.check("split.panes", split != nil && pickLbl != nil &&
                s.backend.liveSplitViewSidebarTitle(for: split!) == "Menu" &&
                (s.bounds(of: pickLbl!)?.origin.x ?? 0) > 150,
                "sidebarTitle=\(split.flatMap { s.backend.liveSplitViewSidebarTitle(for: $0) } ?? "nil")")
        r.check("split.rows", links.count == 3 && links.allSatisfy { s.backend.liveWidgetHasCSSClass("flat", for: $0) },
                "links=\(links.count)")

        if let drinksLink = links.dropFirst().first {
            s.backend.emitNativeClick(for: drinksLink)
            s.pump(ticks: 4)
            let showing = r.findText(s, "Showing Drinks")
            r.check("split.select", showing != nil && s.backend.liveWidgetHasCSSClass("accent", for: drinksLink),
                    "showing=\(showing != nil)")
        } else {
            r.check("split.select", false, "Missing Drinks link")
        }

        if let cartBtn {
            s.backend.emitNativeClick(for: cartBtn)
            s.pump(ticks: 4)
            r.check("split.toolbar", s.backend.liveButtonLabel(for: cartBtn) == "Cart (1)",
                    "cart=\(s.backend.liveButtonLabel(for: cartBtn) ?? "nil")")
        } else {
            r.check("split.toolbar", false, "Missing Cart toolbar button")
        }
    }

    // MARK: - 9. navigation (`nav.*`)
    private static func runNavigation(_ r: ScenarioRunner) {
        let s = GTK4HarnessSession(title: "navigation", width: 700, height: 500)
        defer { s.close() }
        r.mountAndCapture(s, TepNavigationDemoView())

        let nav = r.find(s) { $0.kind == .navigationStack }
        let deleteBtn = r.find(s) { $0.kind == .button && $0.properties.title == "Delete all" }
        let openLink = r.find(s) { $0.kind == .navigationLink }

        r.check("nav.title", nav != nil && s.backend.liveNavStackTitle(for: nav!) == "Inbox" &&
                s.backend.liveNavStackBackButtonVisible(for: nav!) == false,
                "title=\(nav.flatMap { s.backend.liveNavStackTitle(for: $0) } ?? "nil")")
        r.check("nav.destructive", deleteBtn != nil && s.backend.liveWidgetHasCSSClass("destructive-action", for: deleteBtn!),
                "destructive-action CSS class expected")

        if let nav, let openLink {
            s.backend.emitNativeClick(for: openLink)
            s.pump(ticks: 4)
            let pushedTitle = s.backend.liveNavStackTitle(for: nav)
            let backVis = s.backend.liveNavStackBackButtonVisible(for: nav) == true
            let msgLbl = r.findText(s, "Message: Hello")
            r.check("nav.push", pushedTitle == "Message" && backVis && msgLbl != nil,
                    "pushedTitle=\(pushedTitle ?? "nil") backVis=\(backVis)")

            s.backend.emitNativeNavStackBack(for: nav)
            s.pump(ticks: 4)
            r.check("nav.pop", s.backend.liveNavStackTitle(for: nav) == "Inbox" &&
                    s.backend.liveNavStackBackButtonVisible(for: nav) == false,
                    "after pop title=\(s.backend.liveNavStackTitle(for: nav) ?? "nil")")
        }
    }

    // MARK: - 10. theme (`theme.*`)
    private static func runTheme(_ r: ScenarioRunner) {
        GTK4ColorSchemeObserver.setAdwaitaColorSchemeOverride(-1)
        let s = GTK4HarnessSession(title: "theme", width: 600, height: 500)
        defer {
            s.close()
            GTK4ColorSchemeObserver.setAdwaitaColorSchemeOverride(0)
        }
        r.mountAndCapture(s, TepThemeDemoView())

        let sec = r.findText(s, "Secondary text")
        let ter = r.findText(s, "Tertiary text")
        let shapes = r.findAll(s) { $0.kind == .shape }
        r.check("theme.secondary-text", sec != nil && ter != nil && (s.bounds(of: sec!)?.size.height ?? 0) > 0,
                "Secondary/Tertiary labels allocated")
        r.check("theme.backgrounds", shapes.count >= 4 && shapes.allSatisfy { (s.bounds(of: $0)?.size.width ?? 0) >= 150 },
                "shapes=\(shapes.count)")
        r.check("theme.material", shapes.count >= 3, "Material shape mounted")
        r.check("theme.separator", r.find(s) { $0.kind == .divider } != nil, "Divider mounted")

        GTK4ColorSchemeObserver.setAdwaitaColorSchemeOverride(1)
        s.pump(ticks: 6)
        let darkPNG = "\(r.outDir)/theme-dark.png"
        let darkOK = s.saveScreenshotPNG(to: darkPNG)
        r.check("theme.switch", darkOK && FileManager.default.fileExists(atPath: darkPNG),
                "Dark mode screenshot captured cleanly")
    }

    // MARK: - 11. unavailable (`unavailable.*`)
    private static func runUnavailable(_ r: ScenarioRunner) {
        let s = GTK4HarnessSession(title: "unavailable", width: 700, height: 700)
        defer { s.close() }
        r.mountAndCapture(s, TepContentUnavailableDemoView())

        let pages = r.findAll(s) { $0.kind == .contentUnavailable }
        r.check("unavailable.standard", pages.count == 3 &&
                s.backend.liveStatusPageTitle(for: pages[0]) == "No Mail" &&
                s.backend.descriptor(for: pages[0])?.properties.subtitle == "New messages appear here.",
                "pages=\(pages.count)")

        let retryBtn = r.find(s) { $0.kind == .button && $0.properties.title == "Retry" }
        let retriesLbl = r.find(s) { $0.kind == .text && ($0.properties.text?.hasPrefix("Retries:") ?? false) }
        if let retryBtn, let retriesLbl {
            s.backend.emitNativeClick(for: retryBtn)
            s.pump(ticks: 4)
            r.check("unavailable.custom", s.backend.liveLabelText(for: retriesLbl) == "Retries: 1",
                    "retries=\(s.backend.liveLabelText(for: retriesLbl) ?? "nil")")
        } else {
            r.check("unavailable.custom", false, "Missing Retry button")
        }

        if pages.count >= 3 {
            let searchTitle = s.backend.liveStatusPageTitle(for: pages[2]) ?? ""
            r.check("unavailable.search", searchTitle.contains("zzz"), "searchTitle=\(searchTitle)")
        }
    }

    // MARK: - 12. decor (`decor.*`)
    private static func runDecor(_ r: ScenarioRunner) {
        let s = GTK4HarnessSession(title: "decor", width: 700, height: 600)
        defer { s.close() }
        r.mountAndCapture(s, TepDecorationDemoView())

        let chip = r.findText(s, "Chip")
        let tight = r.findText(s, "Tight")
        let cardTitle = r.findText(s, "Card title")
        let linear = r.findAll(s) { $0.kind == .linearGradient }
        let radial = r.findAll(s) { $0.kind == .radialGradient }
        let raised = r.findText(s, "Raised")
        let glow = r.findText(s, "Glow")

        if let chip, let tight, let bc = s.bounds(of: chip), let bt = s.bounds(of: tight) {
            r.check("decor.chip", bc.size.width > 30 && bc.size.height >= 30, "chip=\(bc.size)")
            r.check("decor.padding-order", bc.size.height > bt.size.height, "chip h=\(bc.size.height) vs tight h=\(bt.size.height)")
        } else {
            r.check("decor.chip", false, "Missing Chip/Tight")
            r.check("decor.padding-order", false, "Missing Chip/Tight")
        }
        r.check("decor.card", cardTitle != nil && (s.bounds(of: cardTitle!)?.size.width ?? 0) > 0, "Card rendered")
        r.check("decor.gradient", linear.count == 2 && radial.count == 1 &&
                linear.allSatisfy { (s.bounds(of: $0)?.size.width ?? 0) >= 75 } &&
                (s.bounds(of: radial[0])?.size.width ?? 0) >= 35,
                "linear=\(linear.count) radial=\(radial.count)")
        r.check("decor.shadow", raised != nil && glow != nil, "Shadow views rendered")
    }

    // MARK: - 13. symbols (`symbols.*`)
    private static func runSymbols(_ r: ScenarioRunner) {
        let s = GTK4HarnessSession(title: "symbols", width: 900, height: 700)
        defer { s.close() }
        r.mountAndCapture(s, TepSymbolGalleryDemoView())

        let images = r.findAll(s) { $0.kind == .image }
        r.check("symbols.gallery", images.count >= 50 && images.allSatisfy { (s.bounds(of: $0)?.size.width ?? 0) > 0 },
                "images=\(images.count)")
        let hasFilled = ["heart.fill", "star.fill", "circle.fill"].allSatisfy { name in
            !GTK4AdwaitaBackend.freedesktopIconName(for: name).isEmpty
        }
        r.check("symbols.fill", hasFilled, "Filled symbols resolve to freedesktop icons")
    }

    // MARK: - 14. toolbar (`toolbar.*`)
    private static func runToolbar(_ r: ScenarioRunner) {
        let s = GTK4HarnessSession(title: "toolbar", width: 800, height: 600)
        defer { s.close() }
        r.mountAndCapture(s, TepToolbarDemoView())

        let tb = r.find(s) { $0.kind == .toolbar }
        let lead = r.find(s) { $0.kind == .button && $0.properties.title == "Lead" }
        let principal = r.findText(s, "Principal")
        let addBtn = r.find(s) { $0.kind == .button && $0.properties.title == "Add" }
        let archiveBtn = r.find(s) { $0.kind == .button && $0.properties.title == "Archive" }
        let kbdBtn = r.find(s) { $0.kind == .button && $0.properties.title == "Done typing" }

        r.check("toolbar.bar", tb != nil && s.backend.liveToolbarHasTopBar(for: tb!) == true &&
                s.backend.liveToolbarTopSlotCounts(for: tb!) != nil,
                "topBar=\(tb.flatMap { s.backend.liveToolbarHasTopBar(for: $0) } ?? false)")
        if let lead, let principal, let addBtn,
           let bL = s.bounds(of: lead), let bP = s.bounds(of: principal), let bA = s.bounds(of: addBtn) {
            r.check("toolbar.placement", bL.origin.x < bP.origin.x && bP.origin.x < bA.origin.x,
                    "x: lead=\(bL.origin.x) principal=\(bP.origin.x) add=\(bA.origin.x)")
        } else {
            r.check("toolbar.placement", false, "Missing toolbar items")
        }
        if let archiveBtn, let addBtn, let bArch = s.bounds(of: archiveBtn), let bAdd = s.bounds(of: addBtn) {
            r.check("toolbar.bottom", bArch.origin.y > bAdd.origin.y + 100,
                    "archive y=\(bArch.origin.y) vs add y=\(bAdd.origin.y)")
        } else {
            r.check("toolbar.bottom", false, "Missing bottom bar")
        }
        r.check("toolbar.keyboard", kbdBtn == nil || s.backend.liveWidgetIsMapped(for: kbdBtn!) == false,
                "keyboard item must not be mapped in desktop window")
        if let addBtn {
            s.backend.emitNativeClick(for: addBtn)
            s.pump(ticks: 4)
            r.check("toolbar.content", r.findText(s, "Message 3") != nil, "Add button should append Message 3")
        }
    }

    // MARK: - 15. a11y (`a11y.*`)
    private static func runA11y(_ r: ScenarioRunner) {
        let s = GTK4HarnessSession(title: "a11y", width: 600, height: 450)
        defer { s.close() }
        r.mountAndCapture(s, TepAccessibilityDemoView())

        let vol = r.findText(s, "Volume")
        let louder = r.find(s) { $0.kind == .button && $0.properties.title == "Louder" }
        let star = r.find(s) { $0.kind == .image && $0.properties.systemImage == "star" }
        let decA = r.findText(s, "Decorative A")
        let decB = r.findText(s, "Decorative B")
        let announced = r.findText(s, "Announced")

        if let vol, let louder {
            let before = s.backend.liveAccessibilityValue(for: vol)
            s.backend.emitNativeClick(for: louder)
            s.pump(ticks: 4)
            let after = s.backend.liveAccessibilityValue(for: vol)
            r.check("a11y.value", before == "50 percent" && after == "60 percent",
                    "before=\(before ?? "nil") after=\(after ?? "nil")")
        } else {
            r.check("a11y.value", false, "Missing Volume/Louder")
        }

        r.check("a11y.hidden",
                star != nil && decA != nil && decB != nil && announced != nil &&
                s.backend.liveAccessibilityHidden(for: star!) == true &&
                s.backend.liveAccessibilityHidden(for: decA!) == true &&
                s.backend.liveAccessibilityHidden(for: decB!) == true &&
                s.backend.liveAccessibilityHidden(for: announced!) == false,
                "Recursive accessibilityHidden verification")
    }

    // MARK: - 16. commands (`commands.*`)
    private static func runCommands(_ r: ScenarioRunner) {
        let s = GTK4HarnessSession(title: "commands", width: 700, height: 500)
        defer { s.close() }
        r.mountAndCapture(s, makeTepCommandsDemoView())

        let root = s.backend.currentRoot!
        r.check("commands.menubar", s.backend.liveCommandMenuBarIsHorizontal(for: root) == true &&
                (s.backend.liveCommandMenuBarCount(for: root) ?? 0) >= 3,
                "menubar count=\(s.backend.liveCommandMenuBarCount(for: root) ?? -1)")

        let runTool = r.find(s) { $0.kind == .button && $0.properties.title == "Run Tool" }
        let deepTool = r.find(s) { $0.kind == .button && $0.properties.title == "Deep Tool" }
        let lastCmd = r.find(s) { $0.kind == .text && ($0.properties.text?.hasPrefix("Last command:") ?? false) }
        let showSidebarToggle = r.find(s) { $0.kind == .toggle && $0.properties.title == "Show Sidebar" }
        let sidebarLbl = r.find(s) { $0.kind == .text && ($0.properties.text?.hasPrefix("Sidebar ") ?? false) }

        r.check("commands.shortcut", runTool != nil && s.backend.liveShortcutAccel(for: runTool!) == "<Control><Shift>r",
                "accel=\(runTool.flatMap { s.backend.liveShortcutAccel(for: $0) } ?? "nil")")
        if let deepTool, let lastCmd {
            s.backend.emitNativeClick(for: deepTool)
            s.pump(ticks: 4)
            r.check("commands.invoke", s.backend.liveLabelText(for: lastCmd) == "Last command: Deep Tool",
                    "lastCmd=\(s.backend.liveLabelText(for: lastCmd) ?? "nil")")
        } else {
            r.check("commands.invoke", false, "Missing Deep Tool button")
        }
        if let showSidebarToggle, let sidebarLbl {
            s.backend.emitNativeSwitchToggle(for: showSidebarToggle, isOn: false)
            s.pump(ticks: 4)
            r.check("commands.toggle", s.backend.liveLabelText(for: sidebarLbl) == "Sidebar hidden",
                    "sidebarLbl=\(s.backend.liveLabelText(for: sidebarLbl) ?? "nil")")
        } else {
            r.check("commands.toggle", false, "Missing Show Sidebar toggle")
        }
    }

    // MARK: - 17. styles (`styles.*`)
    private static func runStyles(_ r: ScenarioRunner) {
        let s = GTK4HarnessSession(title: "styles", width: 860, height: 600)
        defer { s.close() }
        r.mountAndCapture(s, TepStylesDemoView())

        let pickers = r.findAll(s) { $0.kind == .picker }
        let summary = r.find(s) { $0.kind == .text && ($0.properties.text?.hasPrefix("Size:") ?? false) }
        if pickers.count >= 2, let summary {
            s.backend.emitNativePickerOptionSelect(for: pickers[0], index: 2)
            s.pump(ticks: 4)
            r.check("styles.picker-segmented", s.backend.liveLabelText(for: summary) == "Size: 2 Flavor: 0",
                    "got \(s.backend.liveLabelText(for: summary) ?? "nil")")
            s.backend.emitNativePickerOptionSelect(for: pickers[1], index: 1)
            s.pump(ticks: 4)
            r.check("styles.picker-inline", s.backend.liveLabelText(for: summary) == "Size: 2 Flavor: 1",
                    "got \(s.backend.liveLabelText(for: summary) ?? "nil")")
        } else {
            r.check("styles.picker-segmented", false, "Missing segmented picker")
            r.check("styles.picker-inline", false, "Missing inline picker")
        }

        let tfs = r.findAll(s) { $0.kind == .textField }
        r.check("styles.textfield", tfs.count >= 2 &&
                s.backend.liveWidgetHasCSSClass("flat", for: tfs[0]) == true &&
                s.backend.liveWidgetHasCSSClass("flat", for: tfs[1]) == false,
                "tfs=\(tfs.count)")

        let toggle = r.find(s) { $0.kind == .toggle }
        r.check("styles.tint", toggle != nil && s.backend.descriptor(for: toggle!)?.properties.tintColor != nil,
                "Toggle tint wired")

        let list = r.find(s) { $0.kind == .list }
        r.check("styles.list-inset", list != nil && s.backend.liveWidgetHasCSSClass("boxed-list", for: list!),
                "boxed-list class on inset List")

        let inbox = r.find(s) { $0.kind == .text && $0.properties.text == "Inbox" }
        r.check("styles.badge", inbox != nil && s.backend.liveLabelText(for: inbox!) == "Inbox (3)",
                "inbox=\(inbox.flatMap { s.backend.liveLabelText(for: $0) } ?? "nil")")

        let pics = r.findAllHandles(s) { h, d in
            d.kind == .image && s.backend.liveWidgetTypeName(for: h) == "GtkPicture"
        }
        r.check("styles.image-mode", pics.count >= 2 &&
                s.backend.liveImageHasTexture(for: pics[0]) == true &&
                s.backend.liveImageContentFit(for: pics[0]) == "contain" &&
                s.backend.liveImageHasTexture(for: pics[1]) == true &&
                s.backend.liveImageContentFit(for: pics[1]) == "cover",
                "pics=\(pics.count)")
    }

    // MARK: - 18. motion (`motion.*`)
    private static func runMotion(_ r: ScenarioRunner) {
        let s = GTK4HarnessSession(title: "motion", width: 700, height: 500)
        defer { s.close() }
        r.mountAndCapture(s, TepMotionDemoView())

        let dimBtn = r.find(s) { $0.kind == .button && $0.properties.title == "Dim" }
        let fading = r.findText(s, "Fading text")
        let detailsBtn = r.find(s) { $0.kind == .button && $0.properties.title == "Details" }
        let dragMe = r.findText(s, "Drag me")
        let dropTarget = r.find(s) { $0.properties.acceptsDrop == true }

        if let dimBtn, let fading {
            s.backend.emitNativeClick(for: dimBtn)
            var seen: [Double] = []
            let end = Date().addingTimeInterval(3)
            while Date() < end, seen.last != 0.3 {
                s.pump(ticks: 1)
                let opacity = s.backend.descriptor(for: fading)?.properties.opacity ?? -1
                if seen.last != opacity { seen.append(opacity) }
            }
            r.check("motion.animation-modifier", seen.last == 0.3 && seen.filter { $0 > 0.35 && $0 < 0.95 }.count > 5,
                    "\(seen.count) frames, last \(seen.last ?? -1)")
        } else {
            r.check("motion.animation-modifier", false, "Missing Dim/Fading text")
        }

        if let detailsBtn {
            let footerBefore = r.findText(s, "Footer").flatMap { s.bounds(of: $0)?.origin.y } ?? 0
            s.backend.emitNativeClick(for: detailsBtn)
            s.pump(ticks: 6)
            let detailsShown = r.findText(s, "Details panel") != nil
            let footerAfter = r.findText(s, "Footer").flatMap { s.bounds(of: $0)?.origin.y } ?? 0
            r.check("motion.with-animation", detailsShown && footerAfter > footerBefore + 5.0,
                    "footerY: \(footerBefore) -> \(footerAfter)")
            r.check("motion.transition", detailsShown, "Details panel inserted with .transition(.scale)")
        } else {
            r.check("motion.with-animation", false, "Missing Details button")
            r.check("motion.transition", false, "Missing Details button")
        }

        r.check("motion.drag-source", dragMe != nil && s.backend.liveDragPayload(for: dragMe!) == "tepui payload",
                "payload=\(dragMe.flatMap { s.backend.liveDragPayload(for: $0) } ?? "nil")")
        r.check("motion.drop-destination", dropTarget != nil && s.backend.liveHasDropTarget(for: dropTarget!) == true,
                "dropTarget=\(dropTarget != nil)")
    }

    // MARK: - 19. table (`table.*`)
    private static func runTable(_ r: ScenarioRunner) {
        let s = GTK4HarnessSession(title: "table", width: 800, height: 550)
        defer { s.close() }
        r.mountAndCapture(s, TepTableDemoView())

        let table = r.find(s) { $0.kind == .table }
        let selLbl = r.find(s) { $0.kind == .text && ($0.properties.text?.hasPrefix("Selected:") ?? false) }

        if let table, let selLbl {
            let initialHeaders = s.backend.liveTableHeaderButtonLabels(for: table)
            r.check("table.window", s.backend.children(of: table).count == 50 &&
                    s.backend.descriptor(for: table)?.properties.totalRowCount == 1000,
                    "materialized=\(s.backend.children(of: table).count)")

            _ = s.backend.emitNativeTableKeyPress(for: table, keyval: 0xFF54) // Down -> 0
            s.pump(ticks: 3)
            _ = s.backend.emitNativeTableKeyPress(for: table, keyval: 0xFF54) // Down -> 1
            s.pump(ticks: 3)
            let afterDown = s.backend.liveLabelText(for: selLbl)
            _ = s.backend.emitNativeTableKeyPress(for: table, keyval: 0xFF57) // End -> 999
            s.pump(ticks: 4)
            let afterEnd = s.backend.liveLabelText(for: selLbl)
            r.check("table.keyboard", afterDown == "Selected: 1" && afterEnd == "Selected: 999",
                    "afterDown=\(afterDown ?? "nil") afterEnd=\(afterEnd ?? "nil")")

            s.backend.emitNativeTableColumnToggle(for: table, columnID: "kind")
            s.pump(ticks: 4)
            let afterShow = s.backend.liveTableHeaderButtonLabels(for: table)
            r.check("table.columns", initialHeaders == ["Name", "Size"] && afterShow == ["Name", "Size", "Kind"],
                    "before=\(initialHeaders) after=\(afterShow)")
        } else {
            r.check("table.window", false, "Missing Table")
            r.check("table.keyboard", false, "Missing Table")
            r.check("table.columns", false, "Missing Table")
        }
    }

    // MARK: - 20. controls (`controls.*`)
    private static func runControls(_ r: ScenarioRunner) {
        let s = GTK4HarnessSession(title: "controls", width: 820, height: 680)
        defer { s.close() }
        r.mountAndCapture(s, TepControlsDemoView())

        r.check("controls.slider", r.find(s) { $0.kind == .slider } != nil, "Missing Slider")
        r.check("controls.stepper", r.find(s) { $0.kind == .stepper } != nil, "Missing Stepper")
        let progresses = r.findAll(s) { $0.kind == .progress }
        r.check("controls.progress-styles", progresses.count >= 2, "Expected linear + circular ProgressView, got \(progresses.count)")
        r.check("controls.gauge", r.find(s) { $0.kind == .gauge } != nil, "Missing Gauge")
        r.check("controls.pickers", r.find(s) { $0.kind == .datePicker } != nil && r.find(s) { $0.kind == .colorPicker } != nil, "Missing DatePicker/ColorPicker")
        r.check("controls.editor-link", r.find(s) { $0.kind == .textEditor } != nil && r.find(s) { $0.kind == .link } != nil, "Missing TextEditor/Link")
        r.check("controls.groupbox", r.find(s) { $0.kind == .groupBox } != nil && r.findText(s, "Grouped metrics") != nil, "Missing GroupBox")
        let disabledBtn = r.find(s) { $0.kind == .button && $0.properties.title == "Disabled Action" }
        r.check("controls.disabled-help",
                disabledBtn.flatMap { s.backend.descriptor(for: $0)?.properties.isDisabled } == true &&
                disabledBtn.flatMap { s.backend.descriptor(for: $0)?.properties.helpText } == "Unavailable right now",
                "Disabled/help props missing")

        let toggleAdv = r.find(s) { $0.kind == .button && $0.properties.title == "Toggle Advanced" }
        r.check("controls.disclosure-collapsed", r.findText(s, "Secret detail") == nil, "DisclosureGroup should start collapsed")
        if let toggleAdv {
            s.backend.emitNativeClick(for: toggleAdv)
            s.pump(ticks: 4)
            r.check("controls.disclosure-expanded", r.findText(s, "Secret detail") != nil, "DisclosureGroup should reveal content")
        }
    }

    // MARK: - 21. drawing (`drawing.*`)
    private static func runDrawing(_ r: ScenarioRunner) {
        let s = GTK4HarnessSession(title: "drawing", width: 820, height: 640)
        defer { s.close() }
        r.mountAndCapture(s, TepDrawingDemoView())

        let canvases = r.findAll(s) { $0.kind == .canvas }
        r.check("drawing.canvas-and-gradients", canvases.count >= 3 && r.find(s) { $0.kind == .radialGradient } != nil,
                "Expected Canvas + AngularGradient + MeshGradient (canvases=\(canvases.count)) and RadialGradient")
        if let firstCanvas = canvases.first, let b = s.bounds(of: firstCanvas) {
            r.check("drawing.canvas-bounds", b.size.width >= 150 && b.size.height >= 40, "Canvas bounds=\(b)")
        } else {
            r.check("drawing.canvas-bounds", false, "Missing Canvas bounds")
        }
        let glass = r.findText(s, "Glass Card")
        let blur = r.findText(s, "Soft Blur")
        let transformed = r.findText(s, "Transformed")
        r.check("drawing.effects",
                glass.flatMap { s.backend.descriptor(for: $0)?.properties.glassEffect } == true &&
                (blur.flatMap { s.backend.descriptor(for: $0)?.properties.blurRadius } ?? 0) > 0 &&
                (transformed.flatMap { s.backend.descriptor(for: $0)?.properties.scaleX } ?? 0) > 1.0,
                "Missing glass/blur/transform props")
        r.check("drawing.layout-modifiers",
                r.findText(s, "Priority High") != nil &&
                r.findText(s, "Fits Compact") != nil &&
                r.find(s, matching: { $0.kind == .text && ($0.properties.text?.hasPrefix("Viewport:") ?? false) }) != nil &&
                r.findText(s, "Relative Box") != nil,
                "Missing layoutPriority/ViewThatFits/GeometryReader/containerRelativeFrame output")
    }

    // MARK: - 22. gestures (`gestures.*`)
    private static func runGestures(_ r: ScenarioRunner) {
        let s = GTK4HarnessSession(title: "gestures", width: 800, height: 640)
        defer { s.close() }
        r.mountAndCapture(s, TepGesturesDemoView())

        // Pump .task async completion
        for _ in 0..<25 {
            if r.findText(s, "Appeared: yes | Task: ready") != nil { break }
            s.pump(ticks: 3)
            usleep(10_000)
        }
        r.check("gestures.lifecycle-task", r.findText(s, "Appeared: yes | Task: ready") != nil, "Missing onAppear + .task")

        if let bump = r.find(s, matching: { $0.kind == .button && $0.properties.title == "Bump Observable" }) {
            s.backend.emitNativeClick(for: bump)
            s.pump(ticks: 4)
        }
        r.check("gestures.observable-onchange", r.findText(s, "Observable: 1 | Change: count=1") != nil, "Missing @Observable + .onChange update")

        if let dragHost = r.find(s, matching: { $0.kind == .group && $0.properties.gestureKind == "drag" }) {
            s.backend.handleNativeDrag(dragHost, phase: .ended, startX: 0, startY: 0, x: 42, y: 0)
            s.pump(ticks: 4)
        }
        r.check("gestures.drag", r.findText(s, "Drag dx: 42") != nil, "DragGesture did not update Drag dx")

        if let zoomHost = r.find(s, matching: { $0.kind == .group && $0.properties.gestureKind == "magnification" }) {
            s.backend.handleNativeZoom(zoomHost, phase: .changed, scale: 1.5)
            s.pump(ticks: 4)
        }
        r.check("gestures.magnification", r.findText(s, "Zoom: 150%") != nil, "MagnificationGesture did not update Zoom")

        let hero = r.findText(s, "Hero Badge")
        r.check("gestures.namespace-timeline",
                (hero.flatMap { s.backend.descriptor(for: $0)?.properties.matchedGeometryID }?.hasSuffix(":hero") == true) &&
                r.findText(s, "Timeline Ready") != nil,
                "Missing matchedGeometryID or TimelineView")
    }

    // MARK: - 23. stateflow (`stateflow.*`)
    private static func runStateFlow(_ r: ScenarioRunner) {
        let s = GTK4HarnessSession(title: "stateflow", width: 820, height: 680)
        defer { s.close() }
        r.mountAndCapture(s, TepStateFlowDemoView())
        s.pump(ticks: 4)

        r.check("stateflow.initial-objects",
                r.findText(s, "Observed: 0 | EnvObj: 0") != nil &&
                r.findText(s, "Focused: ActiveDoc | Flag: on") != nil &&
                r.findText(s, "Scene: draft | Pref: ready") != nil,
                "Missing initial StateObject/ObservedObject/EnvironmentObject/FocusedValue/PreferenceKey state")

        if let bump = r.find(s, matching: { $0.kind == .button && $0.properties.title == "Bump StateObject" }) {
            s.backend.emitNativeClick(for: bump)
            s.pump(ticks: 4)
        }
        r.check("stateflow.object-receive-scene",
                r.findText(s, "Observed: 1 | EnvObj: 1") != nil &&
                r.findText(s, "Scene: saved-1 | Pref: ready") != nil &&
                r.findText(s, "Disappeared: no | Received: 1") != nil,
                "Bump StateObject did not update Observed/EnvObj/SceneStorage/onReceive")

        if let toggleTransient = r.find(s, matching: { $0.kind == .button && $0.properties.title == "Toggle Transient" }) {
            s.backend.emitNativeClick(for: toggleTransient)
            s.pump(ticks: 4)
        }
        r.check("stateflow.on-disappear",
                r.findText(s, "Disappeared: yes | Received: 1") != nil,
                ".onDisappear did not fire when transient child unmounted")

        let checkToggle = r.find(s, matching: { $0.kind == .toggle && $0.properties.toggleStyleName == "checkbox" })
        let chipToggle = r.find(s, matching: { $0.kind == .toggle && $0.properties.toggleStyleName == "button" })
        r.check("stateflow.toggle-styles-and-inputs",
                checkToggle != nil && chipToggle != nil &&
                r.findText(s, "LongPress: 0") != nil &&
                r.findText(s, "Key: none") != nil,
                "Missing checkbox/button toggle styles or input targets")
    }

    // MARK: - 24. containers (`containers.*`)
    private static func runContainers(_ r: ScenarioRunner) {
        let s = GTK4HarnessSession(title: "containers", width: 860, height: 720)
        defer { s.close() }
        r.mountAndCapture(s, TepContainersDemoView())

        r.check("containers.layout-and-splits",
                r.findText(s, "Transform tx: 12 | Refreshed: 0") != nil &&
                r.findText(s, "Layout A") != nil &&
                r.findText(s, "Layout B") != nil &&
                r.findText(s, "Chip 0") != nil &&
                r.findText(s, "Left Split") != nil &&
                r.findText(s, "Top Right") != nil &&
                r.findText(s, "Bottom Right") != nil &&
                r.findText(s, "Row Alpha") != nil &&
                r.find(s, matching: { $0.kind == .hSplitView }) != nil &&
                r.find(s, matching: { $0.kind == .vSplitView }) != nil,
                "Missing AnyLayout/LazyHStack/HSplitView/VSplitView/List/CGAffineTransform")

        if let toggleInsp = r.find(s, matching: { $0.kind == .button && $0.properties.title == "Toggle Inspector" }) {
            s.backend.emitNativeClick(for: toggleInsp)
            s.pump(ticks: 4)
        }
        r.check("containers.inspector",
                r.findText(s, "Inspector Panel") != nil,
                ".inspector did not present Inspector Panel")

        if let showCover = r.find(s, matching: { $0.kind == .button && $0.properties.title == "Show Cover" }) {
            s.backend.emitNativeClick(for: showCover)
            s.pump(ticks: 4)
        }
        r.check("containers.full-screen-cover",
                r.findText(s, "Full Screen Cover Body") != nil,
                ".fullScreenCover did not present cover content")
    }

    // MARK: - 25. scenes (`scenes.*`)
    /// An app that is started, quits, and is started again.
    private static func runRelaunch(_ r: ScenarioRunner) {
        struct Probe: View {
            static var seen: [String] = []
            let window: String
            @SceneStorage("launches") private var launches = 0
            @Environment(\.openWindow) private var openWindow
            var body: some View {
                Text("Launches \(launches)").onAppear {
                    Self.seen.append("\(window) \(launches)")
                    launches += 1
                    if window == "main" { openWindow(id: "other") }
                }
            }
        }
        struct RelaunchApp: App {
            var body: some Scene {
                WindowGroup { Probe(window: "main") }
                Window("Other", id: "other") { Probe(window: "other") }
            }
        }
        let state = FileManager.default.temporaryDirectory.appendingPathComponent("tepui-relaunch-\(ProcessInfo.processInfo.processIdentifier)")
        setenv("XDG_STATE_HOME", state.path, 1)
        setenv("TEPUI_AUTO_EXIT_MS", "500", 1)
        defer {
            unsetenv("XDG_STATE_HOME")
            unsetenv("TEPUI_AUTO_EXIT_MS")
            try? FileManager.default.removeItem(at: state)
        }
        for _ in 0..<2 {
            GTK4AppHost(applicationID: "dev.tepui.harness.relaunch", title: "Relaunch").run(app: RelaunchApp())
        }
        r.check("relaunch.scene-storage", Probe.seen == ["main 0", "other 0", "main 1", "other 1"], "\(Probe.seen)")
    }

    /// The window of a document with unsaved changes is closed.
    private static func runDocuments(_ r: ScenarioRunner) {
        struct Note: FileDocument {
            static let readableContentTypes: [UTType] = [.plainText]
            var text = "New"
            init() {}
            init(configuration: ReadConfiguration) throws {}
            func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
                FileWrapper(regularFileWithContents: Data(text.utf8))
            }
        }
        struct DocumentApp: App {
            var body: some Scene {
                DocumentGroup(newDocument: Note()) { file in
                    Text(file.document.text).onAppear { file.document.text = "Changed" }
                }
            }
        }
        let host = GTK4AppHost(applicationID: "dev.tepui.harness.documents", title: "Documents")
        var steps: [String] = []
        func pause() async { try? await Task.sleep(for: .milliseconds(400)) }
        func handle(_ backend: GTK4AdwaitaBackend, _ matches: @escaping (WidgetHandle, WidgetDescriptor) -> Bool) -> WidgetHandle? {
            backend.currentRoot.flatMap { r.find(in: backend, root: $0, matching: matches) }
        }
        func answer(_ label: String, window: Int) async {
            await pause()
            guard host.backends.indices.contains(window) else { return steps.append("no window \(window)") }
            let backend = host.backends[window]
            let alert = handle(backend) { handle, _ in
                backend.liveAlertHeading(for: handle)?.hasPrefix("Do you want to save") == true && backend.livePresentationIsDialogOpen(for: handle)
            }
            guard let alert else { return steps.append("no question in \(window)") }
            steps.append("\(label) \(window)")
            backend.emitNativeAlertChoice(for: alert, label: label)
            await pause()
        }
        let driver = Task { @MainActor in
            await pause()
            guard let main = host.backends.first, let new = handle(main, { $1.kind == .button && $1.properties.title == "New" }) else {
                return steps.append("no menu")
            }
            main.emitNativeClick(for: new)
            await pause()
            steps.append("\(host.backends.count) windows")
            TepPlatformWindowBridge.shared.requestClose()
            await answer("Cancel", window: 0)
            TepPlatformWindowBridge.shared.requestClose()
            await answer("Don't Save", window: 0)
            // The other document keeps the app going.
            NSApplication.shared.terminate(nil)
            await answer("Don't Save", window: 1)
            await pause()
            if !Task.isCancelled { steps.append("still open") }
        }
        setenv("TEPUI_AUTO_EXIT_MS", "10000", 1)
        defer { unsetenv("TEPUI_AUTO_EXIT_MS") }
        host.run(app: DocumentApp())
        driver.cancel()
        r.check("documents.windows", steps == ["2 windows", "Cancel 0", "Don't Save 0", "Don't Save 1"], "\(steps)")
    }

    /// The documents of a window as tabs, in an app.
    private static func runWindowTabs(_ r: ScenarioRunner) {
        struct TabsApp: App {
            var body: some Scene { WindowGroup { TepWindowTabsDemoView() } }
        }
        let host = GTK4AppHost(applicationID: "dev.tepui.harness.windowtabs", title: "Notes", defaultWidth: 700, defaultHeight: 320)
        var left: Double?, size = CGSize.zero, tabs: WindowTabsDescriptor?
        let driver = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(500))
            if let main = host.backends.first, let root = main.currentRoot,
               let strip = r.find(in: main, root: root, matching: { $1.properties.windowTabs != nil }) {
                (left, size, tabs) = (main.liveLeft(of: strip), main.liveSize(of: strip), main.descriptor(for: strip)?.properties.windowTabs)
            }
        }
        setenv("TEPUI_AUTO_EXIT_MS", "1200", 1)
        setenv("TEPUI_AUTO_SCREENSHOT_PATH", "\(r.outDir)/window-tabs.png", 1)
        defer {
            unsetenv("TEPUI_AUTO_EXIT_MS")
            unsetenv("TEPUI_AUTO_SCREENSHOT_PATH")
        }
        host.run(app: TabsApp())
        driver.cancel()
        r.check("window-tabs.fills-window", tabs?.tabs.count == 4 && left == 0 && size.width > 650 && size.height > 200,
                "\(tabs?.tabs.count ?? 0) tabs, left \(left as Any), size \(size)")
    }

    /// An app that starts with a welcome window, which opens others in its place and closes.
    private static func runWindows(_ r: ScenarioRunner) {
        struct Actions {
            var open: OpenWindowAction, push: PushWindowAction, dismiss: DismissWindowAction
        }
        @MainActor final class Shared {
            static var actions: Actions?
            static var active: [String: Bool] = [:]
            static var links: [String] = []
        }
        struct Note: View {
            let name: String
            @Environment(\.appearsActive) private var isActive
            var body: some View {
                Text(name)
                    .onChange(of: isActive, initial: true) { Shared.active[name] = isActive }
                    .onOpenURL { _ in Shared.links.append(name) }
            }
        }
        struct Welcome: View {
            @Environment(\.openWindow) private var openWindow
            @Environment(\.pushWindow) private var pushWindow
            @Environment(\.dismissWindow) private var dismissWindow
            var body: some View {
                Note(name: "Welcome").onAppear { Shared.actions = Actions(open: openWindow, push: pushWindow, dismiss: dismissWindow) }
            }
        }
        struct WindowsApp: App {
            var body: some Scene {
                WindowGroup("Project", id: "project", for: Int.self) { number in
                    Note(name: "Project \(number.wrappedValue ?? 0)")
                        .frame(minWidth: 200, minHeight: 100)
                        .windowDismissBehavior(.disabled).windowMinimizeBehavior(.disabled).windowResizeBehavior(.disabled)
                }
                .defaultSize(width: 420, height: 300)
                .windowBackgroundDragBehavior(.enabled)
                Window("Welcome", id: "welcome") { Welcome() }
                    .defaultLaunchBehavior(.presented)
                    .defaultWindowPlacement { content, context in
                        let size = content.sizeThatFits(.unspecified)
                        return WindowPlacement(width: max(size.width, 340), height: context.defaultDisplay.bounds.height / 4)
                    }
                UtilityWindow("Tools", id: "tools") { Text("Tools") }.defaultLaunchBehavior(.presented)
            }
        }
        let host = GTK4AppHost(applicationID: "dev.tepui.harness.windows", title: "Welcome")
        func pause() async { try? await Task.sleep(for: .milliseconds(400)) }
        let driver = Task { @MainActor in
            await pause()
            // The welcome window is one of two that are presented, and the first by its place.
            let start = host.windowStates
            r.check("windows.start", start.keys.sorted() == ["", "tools"] && start["tools"]?.isAboveMain == true, "\(start)")
            r.check("windows.placement", abs((start[""]?.width ?? 0) - 340) <= 12 && (100..<500).contains(start[""]?.height ?? 0), "\(start[""] as Any)")
            r.check("windows.allowed", start[""]?.canClose != false && start[""]?.canMinimize != false && start[""]?.canResize == true, "\(start)")
            guard let actions = Shared.actions else { return r.check("windows.actions", false, "no welcome window") }

            actions.push(id: "project", value: 1)
            await pause()
            var now = host.windowStates
            let project = now["project 1"]
            r.check("windows.push", project?.isVisible == true && now[""]?.isVisible == false, "\(now)")
            r.check("windows.limits", project?.canClose != true && project?.canMinimize == false && project?.canResize == false, "\(project as Any)")
            // Without what is around the window, where it could be resized.
            r.check("windows.fixed-size", abs((project?.width ?? 0) - 420) <= 12 && abs((project?.height ?? 0) - 300) <= 12, "\(project as Any)")
            host.pressClose("project 1")
            await pause()
            r.check("windows.cannot-close", host.windowStates["project 1"] != nil, "a person closed it")
            actions.dismiss(id: "project", value: 1)
            await pause()
            now = host.windowStates
            r.check("windows.push-returns", now["project 1"] == nil && now[""]?.isVisible == true, "\(now)")

            actions.open(value: 2)
            await pause()
            // Without a window manager, no window may get the focus.
            if Shared.active.values.contains(false) {
                r.check("windows.active", Shared.active["Project 2"] == true && Shared.active["Welcome"] == false, "\(Shared.active)")
                TepPlatformIncomingURLCenter.shared.deliver(URL(string: "harness://note")!)
                r.check("windows.link", Shared.links == ["Project 2"], "\(Shared.links)")
            }
            actions.open(value: 2)
            actions.dismiss(id: "welcome")
            await pause()
            now = host.windowStates
            r.check("windows.goes-on", now["project 2"]?.isVisible == true && now[""]?.isVisible == false, "\(now)")
            // The tools don't keep the app.
            actions.dismiss(id: "project")
        }
        setenv("TEPUI_AUTO_EXIT_MS", "8000", 1)
        defer { unsetenv("TEPUI_AUTO_EXIT_MS") }
        let started = Date()
        host.run(app: WindowsApp())
        driver.cancel()
        r.check("windows.quits", Date().timeIntervalSince(started) < 7, "the app went on without a window")
    }

    /// The app's delegate refuses to quit, then takes its time, and then agrees.
    private static func runQuitting(_ r: ScenarioRunner) {
        final class Delegate: NSObject, NSApplicationDelegate {
            static var steps: [String] = []
            static var answers: [NSApplication.TerminateReply] = [.terminateCancel, .terminateLater, .terminateLater]
            func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
                Self.steps.append("asked")
                return Self.answers.isEmpty ? .terminateNow : Self.answers.removeFirst()
            }
            func applicationWillTerminate(_ notification: Notification) { Self.steps.append("quits") }
        }
        struct QuittingApp: App {
            @NSApplicationDelegateAdaptor(Delegate.self) private var delegate
            var body: some Scene { WindowGroup { Text("Stay") } }
        }
        let host = GTK4AppHost(applicationID: "dev.tepui.harness.quitting", title: "Quitting")
        func pause() async { try? await Task.sleep(for: .milliseconds(300)) }
        let driver = Task { @MainActor in
            await pause()
            UIApplication.shared.isIdleTimerDisabled = true
            for reply in [nil, false, true] as [Bool?] {
                NSApplication.shared.terminate(nil)
                await pause()
                Delegate.steps.append("\(host.backends.count) windows")
                if let reply { NSApplication.shared.reply(toApplicationShouldTerminate: reply) }
                await pause()
            }
            if !Task.isCancelled { Delegate.steps.append("still open") }
        }
        setenv("TEPUI_AUTO_EXIT_MS", "10000", 1)
        defer { unsetenv("TEPUI_AUTO_EXIT_MS") }
        host.run(app: QuittingApp())
        driver.cancel()
        UIApplication.shared.isIdleTimerDisabled = false
        r.check("quitting.delegate", Delegate.steps == ["asked", "1 windows", "asked", "1 windows", "asked", "1 windows", "quits"], "\(Delegate.steps)")
    }

    /// The menu items that `Settings` and `SidebarCommands` add, in an app with a `NavigationView`.
    private static func runAppMenus(_ r: ScenarioRunner) {
        struct GardenApp: App {
            var body: some Scene {
                WindowGroup {
                    NavigationView {
                        NavigationLink("Rose", destination: Text("Rose page"))
                        Text("Pick a plant")
                    }
                }
                .commands { SidebarCommands() }
                Settings { Text("Preferences") }
            }
        }
        let host = GTK4AppHost(applicationID: "dev.tepui.harness.menus", title: "Garden", defaultWidth: 800, defaultHeight: 500)
        var finished = false
        func find(_ backend: GTK4AdwaitaBackend?, _ kind: WidgetKind, _ title: String) -> WidgetHandle? {
            backend.flatMap { backend in
                backend.currentRoot.flatMap {
                    r.find(in: backend, root: $0) { $1.kind == kind && ($1.properties.title == title || $1.properties.text == title) }
                }
            }
        }
        func press(_ kind: WidgetKind, _ title: String) async {
            if let main = host.backends.first, let handle = find(main, kind, title) { main.emitNativeClick(for: handle) }
            try? await Task.sleep(for: .milliseconds(400))
        }
        let driver = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(400))
            let main = host.backends.first
            /// Where a text or link is in the window; nil if it isn't shown.
            @MainActor func x(_ kind: WidgetKind, _ title: String) -> Double? {
                find(main, kind, title).flatMap { main?.liveLeft(of: $0) }
            }
            let link = x(.navigationLink, "Rose"), detail = x(.text, "Pick a plant")
            await press(.navigationLink, "Rose")
            let page = x(.text, "Rose page")
            r.check("menus.navigation-view", link != nil && detail ?? 0 > link! && page ?? 0 > link!, "link \(link as Any), detail \(detail as Any), page \(page as Any)")
            await press(.button, "Toggle Sidebar")
            let hidden = find(main, .navigationLink, "Rose") == nil
            let widerPage = x(.text, "Rose page")
            await press(.button, "Toggle Sidebar")
            r.check("menus.toggle-sidebar", hidden && widerPage ?? .infinity < page ?? 0 && find(main, .navigationLink, "Rose") != nil,
                    "hidden \(hidden), page from \(page as Any) to \(widerPage as Any)")
            await press(.button, "Settings…")
            r.check("menus.settings", host.backends.count == 2 && find(host.backends.last, .text, "Preferences") != nil,
                    "\(host.backends.count) windows")
            finished = true
            NSApplication.shared.terminate(nil)
        }
        setenv("TEPUI_AUTO_EXIT_MS", "10000", 1)
        defer { unsetenv("TEPUI_AUTO_EXIT_MS") }
        host.run(app: GardenApp())
        driver.cancel()
        r.check("menus.finished", finished, "the app ended first")
    }

    private static func runScenes(_ r: ScenarioRunner) {
        let s = GTK4HarnessSession(title: "scenes", width: 820, height: 680)
        defer { s.close() }
        r.mountAndCapture(s, TepScenesAndMediaDemoView())

        r.check("scenes.descriptors-and-media",
                r.find(s, matching: { $0.kind == .text && ($0.properties.text?.contains("conformance-aux") ?? false) }) != nil &&
                r.findText(s, "Async Placeholder") != nil &&
                r.findText(s, "Phase Ready") != nil &&
                r.findText(s, "Keyframe 100%") != nil &&
                r.findText(s, "Visual Effect") != nil &&
                r.findText(s, "Scroll Transition") != nil &&
                r.findText(s, "Material Card") != nil &&
                r.find(s, matching: { $0.kind == .nativeHost }) != nil,
                "Missing scenes/AsyncImage/PhaseAnimator/KeyframeAnimator/Material/NativeHost")

        if let renameBtn = r.find(s, matching: { $0.kind == .button && $0.properties.title == "Rename" }) {
            s.backend.emitNativeClick(for: renameBtn)
            s.pump(ticks: 4)
        }
        r.check("scenes.rename-and-multidate",
                r.findText(s, "Renamed: 1 | Pasted: none") != nil &&
                r.findText(s, "28") != nil,
                "RenameButton or MultiDatePicker did not render/update")
    }
}

@MainActor
final class ScenarioRunner {
    let name: String
    let outDir: String
    var passedCount = 0
    var failures: [String] = []
    private var logLines: [String] = []

    init(name: String, outDir: String) {
        self.name = name
        self.outDir = outDir
        logLines.append("=== GTK4Harness scenario: \(name) ===")
    }

    func mountAndCapture<V: View>(_ s: GTK4HarnessSession, _ view: V) {
        let allocated = s.mountAndPresent(view)
        let size = s.windowSize()
        check("\(name).window-allocated", allocated && size.width > 0 && size.height > 0,
              "allocated=\(allocated) size=\(size.width)x\(size.height)")
        let pngPath = "\(outDir)/\(name).png"
        let pngOK = s.saveScreenshotPNG(to: pngPath)
        check("\(name).screenshot-png", pngOK && FileManager.default.fileExists(atPath: pngPath),
              "Failed to write \(pngPath)")
        let treePath = "\(outDir)/\(name).tree.txt"
        try? s.dumpVisualTree().write(toFile: treePath, atomically: true, encoding: .utf8)
    }

    func check(_ caseID: String, _ condition: Bool, _ detail: String) {
        if condition {
            passedCount += 1
            logLines.append("PASS \(caseID)")
        } else {
            failures.append("\(caseID): \(detail)")
            logLines.append("FAIL \(caseID): \(detail)")
        }
    }

    func writeLog() {
        let path = "\(outDir)/\(name).log"
        try? (logLines.joined(separator: "\n") + "\n").write(toFile: path, atomically: true, encoding: .utf8)
    }

    func find(_ s: GTK4HarnessSession, matching predicate: (WidgetDescriptor) -> Bool) -> WidgetHandle? {
        findHandle(s) { _, d in predicate(d) }
    }

    func findHandle(_ s: GTK4HarnessSession, matching predicate: (WidgetHandle, WidgetDescriptor) -> Bool) -> WidgetHandle? {
        guard let root = s.backend.currentRoot else { return nil }
        return find(in: s.backend, root: root, matching: predicate)
    }

    func findAll(_ s: GTK4HarnessSession, matching predicate: (WidgetDescriptor) -> Bool) -> [WidgetHandle] {
        findAllHandles(s) { _, d in predicate(d) }
    }

    func findAllHandles(_ s: GTK4HarnessSession, matching predicate: (WidgetHandle, WidgetDescriptor) -> Bool) -> [WidgetHandle] {
        guard let root = s.backend.currentRoot else { return [] }
        var out: [WidgetHandle] = []
        collect(in: s.backend, root: root, matching: predicate, into: &out)
        return out
    }

    func findText(_ s: GTK4HarnessSession, _ text: String) -> WidgetHandle? {
        find(s) { $0.kind == .text && $0.properties.text == text }
    }

    func find(
        in backend: GTK4AdwaitaBackend,
        root: WidgetHandle,
        matching predicate: (WidgetHandle, WidgetDescriptor) -> Bool
    ) -> WidgetHandle? {
        if let d = backend.descriptor(for: root), predicate(root, d) { return root }
        for child in backend.children(of: root) {
            if let hit = find(in: backend, root: child, matching: predicate) { return hit }
        }
        return nil
    }

    private func collect(
        in backend: GTK4AdwaitaBackend,
        root: WidgetHandle,
        matching predicate: (WidgetHandle, WidgetDescriptor) -> Bool,
        into out: inout [WidgetHandle]
    ) {
        if let d = backend.descriptor(for: root), predicate(root, d) { out.append(root) }
        for child in backend.children(of: root) {
            collect(in: backend, root: child, matching: predicate, into: &out)
        }
    }
}
#endif
