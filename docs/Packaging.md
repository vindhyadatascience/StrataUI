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

# Linux .deb or AppImage, from any machine. On a Mac or PC this needs Docker.
swift run tepui package --target linux --arch arm64 --format deb \
  --product GTK4Demo --app-name TepDemo --bundle-id org.tepui.Demo \
  --icon Assets/linux/tepui-512.png --out dist/linux

# A Flatpak, on a Linux machine with flatpak-builder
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

> **Linux GTK4 / libadwaita Note:** A `.deb` or Flatpak uses the GTK and libadwaita of the system or the GNOME runtime. Bundle only the Swift runtime libraries (`libswiftCore.so`, `libFoundation.so`, `libdispatch.so`, etc.) with it.

---

## 2. Linux Packaging

`tepui package --target linux` builds the app and collects the binary, the resources of its targets (`Bundle.module`), the Swift libraries, a desktop entry, an icon and the data that software centers show. On a Linux machine of the same architecture it uses that machine's tools. Elsewhere, or with `--container <image>`, it builds in a Docker container made from `swift:6.4.2-noble`; the first time takes a few minutes. Give `--icon` a 512×512 PNG: without one the app gets a plain blue placeholder.

| Format | GTK and libadwaita | Runs on |
| --- | --- | --- |
| `flatpak` | from the GNOME 51 runtime, which Flatpak installs | any distribution with Flatpak |
| `deb` | from the system, as a dependency | the distribution release it was built on, and newer |
| `appimage` | in the file (about 60 MB) | desktops with a C library as new as the build machine's (glibc 2.38 with the default container) |

**`.deb`:** the dependencies and their versions come from the libraries the build uses (`dpkg-shlibdeps`). The least are GTK 4.10 and libadwaita 1.5.

**AppImage:** graphics drivers, the C library and fonts come from the system. Without FUSE, start it with `APPIMAGE_EXTRACT_AND_RUN=1`.

**Flatpak:** it has to be built on Linux:

```bash
sudo apt install flatpak flatpak-builder elfutils
flatpak remote-add --user --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo
swift run tepui package --target linux --format flatpak --product GTK4Demo --app-name TepDemo --bundle-id org.tepui.Demo
flatpak install --user dist/TepDemo-x86_64.flatpak
flatpak run org.tepui.Demo
```

The sandbox allows the display, graphics and the network. File dialogs (`fileImporter` / `fileExporter`) work through `xdg-desktop-portal`, without access to the user's files. For Flathub, start from the generated manifest in `dist/<name>-flatpak/` or from [Packaging/linux/org.tepui.Demo.flatpak.yml](../Packaging/linux/org.tepui.Demo.flatpak.yml), and complete the generated `.metainfo.xml`: a description, a homepage, the license and screenshots.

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
