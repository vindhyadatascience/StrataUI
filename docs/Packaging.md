# Packaging & Distribution Recipes

This guide covers packaging TepUI apps into native, distributable artifacts across **macOS**, **iOS / Simulator**, **Android (APK / AAB)**, **Windows (NSIS / Unpackaged ZIP / MSIX)**, and **Linux (`.deb`, Flatpak, AppImage)**.

Ready-to-customize template files live in [Packaging/](../Packaging/).

---

## 0. One-Command Cross-Platform Packaging (`tepui package`)

TepUI ships with a built-in toolchain manager and cross-platform packager CLI (`swift run tepui`).

Check your host toolchains and auto-discovered SDKs (Swift SDKs, Android NDK, JDK, Xcode, Docker, NSIS):

```bash
swift run tepui doctor
```

Package native artifacts directly from macOS (or Linux/Windows):

```bash
# macOS Universal (.app + signed compressed .dmg with .icns icon)
swift run tepui package --target macos --arch universal --format dmg -c release \
  --product CounterDemo --app-name TepCounter --bundle-id dev.tepui.counter \
  --icon Assets/TepUI.icns --out dist/macos

# Android Multi-ABI Universal APK or Google Play AAB (arm64-v8a + x86_64)
# Auto-discovers ANDROID_HOME, ANDROID_NDK_HOME, and JAVA_HOME when not exported
swift run tepui package --target android --arch universal --format apk -c release \
  --project Examples/AndroidDemo --product TepApp --app-name TepDemo \
  --swift-toolchain 6.4.4 --out dist/android

swift run tepui package --target android --arch universal --format aab -c release \
  --project Examples/AndroidDemo --product TepApp --app-name TepDemo \
  --swift-toolchain 6.4.4 --out dist/android

# Windows x64 / ARM64 NSIS Installer or Portable ZIP (add --dry-run to preview)
swift run tepui package --target windows --arch x86_64 --format nsis \
  --product TepApp --app-name TepDemo --version 1.0.0 \
  --icon Assets/TepUI.ico --out dist/windows

# Linux .deb, AppImage, or Flatpak (native or via --container swift:6.4.2-noble)
# Automatically stages the compiled binary + Swift runtime .so libraries while keeping GTK4/libadwaita dynamic
swift run tepui package --target linux --arch arm64 --format deb \
  --product GTK4Demo --app-name TepDemo --icon Assets/linux/tepui-512.png \
  --out dist/linux

swift run tepui package --target linux --arch arm64 --format flatpak \
  --product GTK4Demo --app-name TepDemo --bundle-id org.tepui.Demo \
  --out dist/linux
```

---

## 1. SwiftBundler (macOS, Linux, and Windows)

[SwiftBundler](https://github.com/stackotter/swift-bundler) can package SwiftPM executable targets directly into `.app` (macOS), `AppImage`/`.deb`/`.rpm` (Linux), and Windows app bundles.

1. Copy [Packaging/Bundler.toml.template](../Packaging/Bundler.toml.template) to `Bundler.toml` at your package root and update `identifier`, `product`, and `version`.
2. Run SwiftBundler for your target OS:

```bash
# macOS (.app bundle)
swift bundler bundle -c release

# Linux (AppImage or .deb)
swift bundler bundle -c release --bundler linuxAppImage
swift bundler bundle -c release --bundler linuxDeb

# Windows (directory bundle / MSI)
swift bundler bundle -c release --bundler windowsMSI
```

> **Linux GTK4 / libadwaita Note:** Keep `libgtk-4.so.1` and `libadwaita-1.so.0` dynamically linked from the host system (or GNOME Flatpak runtime) while bundling the Swift runtime libraries (`libswiftCore.so`, `libFoundationEssentials.so`, `libdispatch.so`, etc.) next to your binary.

---

## 2. Linux Packaging

### 2.1 Flatpak (Recommended for GNOME / Flathub)

Flatpak is the gold-standard distribution format for GTK4 + libadwaita apps because `org.gnome.Platform//47` already provides matching GTK4, libadwaita, portals (`GtkFileDialog`), and Adwaita icons out of the box.

Templates:
- [Packaging/linux/org.tepui.Demo.flatpak.yml](../Packaging/linux/org.tepui.Demo.flatpak.yml)
- [Packaging/linux/org.tepui.Demo.desktop](../Packaging/linux/org.tepui.Demo.desktop)

Build & install locally:

```bash
# One-time setup: install GNOME 47 runtime & SDK
flatpak remote-add --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo
flatpak install -y flathub org.gnome.Platform//47 org.gnome.Sdk//47

# Stage release binary + Swift runtime libraries into dist/linux/
swift build -c release --product GTK4Demo
mkdir -p dist/linux/bin dist/linux/lib
cp -f "$(swift build -c release --show-bin-path)/GTK4Demo" dist/linux/bin/tepui-demo
SWIFT_LIB_DIR="$(dirname "$(which swift)")/../lib/swift/linux"
cp -f "$SWIFT_LIB_DIR"/lib*.so* dist/linux/lib/

# Build and install Flatpak
flatpak-builder --force-clean --user --install build-flatpak \
  Packaging/linux/org.tepui.Demo.flatpak.yml

# Run inside the Flatpak sandbox
flatpak run org.tepui.Demo
```

**Sandbox Permissions:** The template grants `--socket=wayland`, `--socket=fallback-x11`, `--device=dri`, and `--share=ipc`. File open/save dialogs (`fileImporter` / `fileExporter`) work automatically inside the sandbox via `xdg-desktop-portal` without needing broad `--filesystem=host` access.

### 2.2 AppImage (Portable Single-File Linux Binary)

To produce a distro-independent `.AppImage`:

```bash
mkdir -p AppDir/usr/bin AppDir/usr/lib
cp -f "$(swift build -c release --show-bin-path)/GTK4Demo" AppDir/usr/bin/tepui-demo
SWIFT_LIB_DIR="$(dirname "$(which swift)")/../lib/swift/linux"
cp -f "$SWIFT_LIB_DIR"/lib*.so* AppDir/usr/lib/
cp -f Packaging/linux/org.tepui.Demo.desktop AppDir/org.tepui.Demo.desktop

cat <<'EOF' > AppDir/AppRun
#!/bin/sh
HERE="$(dirname "$(readlink -f "$0")")"
export LD_LIBRARY_PATH="$HERE/usr/lib:${LD_LIBRARY_PATH:-}"
exec "$HERE/usr/bin/tepui-demo" "$@"
EOF
chmod +x AppDir/AppRun

# Package with appimagetool (https://github.com/AppImage/appimagetool)
ARCH=x86_64 appimagetool AppDir TepDemo-x86_64.AppImage
```

---

## 3. Windows Packaging (WinUI 3)

WinUI 3 apps support two official deployment modes: **Unpackaged Self-Contained ZIP** (simplest for direct downloads / enterprise distribution) and **Signed MSIX** (Microsoft Store, auto-updates, clean uninstall).

### 3.1 Unpackaged Self-Contained ZIP

The included helper script [Packaging/windows/package-unpackaged.ps1](../Packaging/windows/package-unpackaged.ps1) builds both the Swift library (`--scratch-path C:\tepui\build` to stay under Windows `MAX_PATH`) and `TepWinUI.Host` with `WindowsPackageType=None` and `WindowsAppSDKSelfContained=true`, then stages the Swift runtime DLLs alongside the WinUI 3 host into a single self-contained ZIP:

```powershell
pwsh ./Packaging/windows/package-unpackaged.ps1 `
    -Configuration Release `
    -Platform x64 `
    -OutputDir "./dist/windows-x64"
```

What gets bundled in `dist/windows-x64/`:
- Your compiled Swift app DLL (exporting `tepui_winui_*` symbols)
- Swift Windows runtime DLLs (`swiftCore.dll`, `swiftWinSDK.dll`, `FoundationEssentials.dll`, `dispatch.dll`, `BlocksRuntime.dll`, etc. from `%SDKROOT%\..\Runtimes`)
- `TepWinUI.Host` self-contained `.NET 8` + Windows App SDK 1.8 WinUI 3 runtime (`Microsoft.UI.Xaml.dll`, Mica backdrop support, Segoe Fluent resources)

End users simply unzip and double-click the `.exe`—no separate .NET, Windows App Runtime, or Swift installation required.

### 3.2 Signed MSIX Package

1. Copy [Packaging/windows/Package.appxmanifest.template](../Packaging/windows/Package.appxmanifest.template) into your Windows host project as `Package.appxmanifest` and fill in your `Identity Name`, `Publisher`, and `Executable`.
2. Publish your Windows App SDK host with `WindowsPackageType=MSIX`:

```powershell
dotnet publish Sources/TepWinUI/WinUIHost/TepWinUI.Host/TepWinUI.Host.csproj `
    -c Release -p:Platform=x64 `
    -p:WindowsPackageType=MSIX `
    -p:WindowsAppSDKSelfContained=true `
    -o ./dist/msix-stage
```

3. Copy your compiled Swift app DLL and Swift runtime DLLs into `./dist/msix-stage/` alongside `Package.appxmanifest`.
4. Pack and sign with the Windows SDK tools:

```powershell
MakeAppx.exe pack /d ./dist/msix-stage /p ./dist/TepDemo_x64.msix /o
SignTool.exe sign /fd SHA256 /a /f ./certs/MyCodeSigningCert.pfx /p "$env:CERT_PASSWORD" ./dist/TepDemo_x64.msix
```

### 3.3 Pure-Swift WinUI 3 Single-EXE (via `swift-winrt`)

When using curated `swift-winrt` projections generated via [Tools/winui-projections/generate-winrt.ps1](../Tools/winui-projections/generate-winrt.ps1), your entire Windows app compiles into a single native Swift `.exe` with **no .NET runtime**:
- Bundle the Swift runtime DLLs + `Microsoft.WindowsAppRuntime.Bootstrap.dll` (or `WindowsAppSDKSelfContained` WinUI binaries) next to your `.exe`, or wrap the staging folder in MSIX using the same `Package.appxmanifest.template`.

---

## 4. Android Packaging (Jetpack Compose Material 3 + NDK)

The helper script [Packaging/android/build-android-libs.sh](../Packaging/android/build-android-libs.sh) automates cross-compiling your Swift target with the official Swift 6.4 Android SDK, staging Swift runtime `.so` libraries into `Sources/TepAndroid/Android/src/main/jniLibs/<abi>/`, and building the Android AAR via Gradle.

```bash
# Prerequisites:
# 1. Swift 6.4.4 toolchain + Android Swift SDK installed (`swift sdk list`)
# 2. ANDROID_NDK_HOME pointing to Android NDK r27+

./Packaging/android/build-android-libs.sh \
    --product TepAndroid \
    --abis arm64-v8a \
    --configuration release
```

### Integrating into Your Android App (APK / AAB)

1. Include `Sources/TepAndroid/Android` as a Gradle module (or publish the assembled `.aar` from `Sources/TepAndroid/Android/build/outputs/aar/`).
2. Ensure your app's `build.gradle.kts` enables Compose Material 3 and bundles the `jniLibs/<abi>/` directory containing:
   - Your Swift app shared library (`lib<AppName>.so`, exporting `tepui_android_*`)
   - The Swift Android runtime `.so` libraries from the Swift Android SDK (`libswiftCore.so`, `libswift_Concurrency.so`, `libFoundationEssentials.so`, `libdispatch.so`, `libc++_shared.so`, etc.)
   - `libtepui_jni.so` (automatically compiled by CMake from `Sources/TepAndroid/Android/src/main/cpp/tepui_jni.c`)
3. Mount `TepComposeHost(store, bridge)` inside your `ComponentActivity` (or incrementally inside a single tab/destination of an existing Skip or Kotlin/Compose app).

### Release Size & ABI Tips

- Build **Android App Bundles (`.aab`)** (`./gradlew bundleRelease`) so Google Play delivers only the user's device ABI (`arm64-v8a` vs `x86_64`) instead of shipping fat APKs.
- Strip debug symbols from Swift release `.so` binaries using `$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/*/bin/llvm-strip --strip-unneeded`.

---

## 5. Release Verification Checklist

Before cutting a release tag, confirm:
- [ ] `swift test` passes on macOS, Linux (`xvfb-run -a swift test`), and Windows (`--scratch-path C:\tepui\build`).
- [ ] `dotnet test Sources/TepWinUI/WinUIHost/TepWinUI.Core.Tests` and `dotnet build TepWinUI.Host` pass on Windows.
- [ ] `gradle -p Sources/TepAndroid/Android testDebugUnitTest assembleRelease` passes.
- [ ] `swift build --swift-sdk aarch64-unknown-linux-android28 -c release` succeeds cleanly.
- [ ] Unmodified `DropInSwiftUISample` compiles across all four platform toolchains.
