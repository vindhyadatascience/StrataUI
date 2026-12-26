# Moving off Apple-only frameworks

TepUI brings SwiftUI to Android, Windows and Linux. It doesn't bring MapKit, HealthKit or Firebase. This guide says what
to do about each of those when you move an existing app, and what the people using your app get on each platform.

For what TepUI's own SwiftUI covers, see [What works where](conformance/COMPATIBILITY_MATRIX.md).

## Pick a path

Go down this list and stop at the first one that fits:

1. **TepUI has a stand-in.** Add the product and leave your code alone. See [Stand-ins](#stand-ins).
2. **A Swift package does the same on every platform.** Swap the import, as with `CryptoKit` and `swift-crypto`.
3. **SwiftUI can do it.** `ShareLink`, `Link`, `.fileImporter` and `PhotosPicker` replace a lot of UIKit code.
4. **Each system has its own way.** Put a small protocol in front of it and write one adapter per platform. See
   [Services](#services-one-protocol-an-adapter-per-platform).
5. **Nothing comparable exists.** Leave the feature out on that platform, and hide the way in to it.

Path 5 is a fair answer. An app without its Home Screen widget is still useful; a button that does nothing isn't.

## Order of work

1. **List the imports**, with the number of files for each:

   ```bash
   grep -rhoE "^ *(@[a-zA-Z_]+ +)*import +[A-Za-z_]+" Sources --include='*.swift' | awk '{print $NF}' | sort | uniq -c | sort -rn
   ```

2. **Start with shared models.** One `CLLocation` in a model breaks every screen that uses the model, so a few fixes here
   often clear most of the errors. Do them before you judge how much is left.
3. **Move system calls behind services**, one framework at a time. The Apple app keeps working throughout, so each step
   can be merged by itself.
4. **Build for one other platform after each step**, with `tepui build --target android --arch arm64 --target-name MyAppUI`.
   When counting errors, add `-Xswiftc -continue-building-after-errors` to `swift build`. Otherwise the compiler may stop
   early, and the files it never reached look fine.
5. **Write the adapters last.** Until then a service is `nil` on the new platforms and its feature is hidden, so the app
   already runs there.

Files that can't move, such as an `AppIntent` or a widget, belong in a target that only the Apple app depends on. If a file
has to stay, wrap all of it in `#if canImport(AppIntents)` … `#endif`.

## Models: use your own types

Store what the app needs rather than the framework's type:

<!-- sample: model -->
```swift
/// Where something is. Shared models use this in place of `CLLocation`.
public struct Coordinate: Codable, Hashable, Sendable {
    public var latitude: Double
    public var longitude: Double

    public init(latitude: Double, longitude: Double) {
        self.latitude = latitude
        self.longitude = longitude
    }
}
```

Convert to `CLLocation` in the Apple adapter, where the framework is imported anyway. The same goes for a `UIImage`
(store `Data`), a `UIColor` (store its components), a `CMTime` (store seconds) and a StoreKit `Product` (store the
identifier, name and price text).

## Services: one protocol, an adapter per platform

Describe what the app needs in its own words, and put it in the environment:

<!-- sample: service -->
```swift
/// What the app needs from the system, in the app's own words.
public protocol LocationProviding: Sendable {
    func currentLocation() async throws -> Coordinate
}

public extension EnvironmentValues {
    /// `nil` where the app has no way to find the location.
    @Entry var locationProvider: (any LocationProviding)? = nil
}
```

Views ask for the service, and leave the feature out when there is none:

<!-- sample: view -->
```swift
public struct NearbyButton: View {
    @Environment(\.locationProvider) private var locationProvider
    @State private var failed = false
    private let found: @MainActor (Coordinate) -> Void

    public init(found: @escaping @MainActor (Coordinate) -> Void) {
        self.found = found
    }

    public var body: some View {
        // Without a provider there is no button, rather than one that does nothing.
        if let locationProvider {
            Button("Find places near me") {
                Task {
                    do {
                        found(try await locationProvider.currentLocation())
                    } catch {
                        failed = true
                    }
                }
            }
            .alert("Your location isn't available", isPresented: $failed) {
                Button("OK") {}
            }
        }
    }
}
```

The Apple adapter is the only code that knows about the framework:

<!-- sample: adapter -->
```swift
#if os(iOS) || os(macOS)
import CoreLocation

public struct CoreLocationProvider: LocationProviding {
    public init() {}

    public func currentLocation() async throws -> Coordinate {
        let manager = CLLocationManager()
        defer { withExtendedLifetime(manager) {} }
        manager.requestWhenInUseAuthorization()
        for try await update in CLLocationUpdate.liveUpdates() {
            if [.denied, .restricted].contains(manager.authorizationStatus) { break }
            if let found = update.location?.coordinate {
                return Coordinate(latitude: found.latitude, longitude: found.longitude)
            }
        }
        throw CancellationError()
    }
}
#endif
```

Set it where the app starts:

| Platform | Where |
| --- | --- |
| Apple, Linux | in your `App`: `ContentView().environment(\.locationProvider, CoreLocationProvider())` |
| Android, Windows | in your `App` too, if the bridge target starts from it with `createAppSession(MyApp())`; otherwise on the root view inside `createSession { … }` |

How an adapter reaches the system:

- **Android:** most system features need Kotlin and a `Context`. Write a small Kotlin class and call it from Swift through
  JNI, in your bridge target. TepUI has no ready-made channel for this.
- **Windows:** call a C or C++ API from Swift, or write C# in the host app and hand Swift a function pointer.
- **Linux:** call the C library through a system library target, or talk to the service over D-Bus with GIO.

## Framework by framework

"Leave out" means that we know of no good counterpart. The names in the platform columns are where to start in an
adapter; TepUI doesn't wrap them.

### Location, maps and devices

| Apple | Shared code | Android | Windows | Linux |
| --- | --- | --- | --- | --- |
| **CoreLocation** | own `Coordinate` type and a service (above) | `LocationManager`, or Google's fused provider | `Windows.Devices.Geolocation` | GeoClue; the location portal in Flatpak |
| **MapKit** | TepUI's stand-in with OpenStreetMap or a server you choose ([below](#maps)) | same, or a provider's control | same, or a provider's control | same |
| **CoreBluetooth** | service | `BluetoothLeScanner` | `Windows.Devices.Bluetooth` | BlueZ over D-Bus |
| **CoreMotion** | service | `SensorManager` | `Windows.Devices.Sensors` | leave out |
| **HealthKit** | service | Health Connect | leave out | leave out |

### Signing in and keeping secrets

| Apple | Shared code | Android | Windows | Linux |
| --- | --- | --- | --- | --- |
| **AuthenticationServices** | service that returns your own session type ([below](#signing-in)) | browser sign-in; Credential Manager for passkeys | browser sign-in | browser sign-in |
| **LocalAuthentication** | service | `BiometricPrompt` | `UserConsentVerifier` | leave out |
| **Security** (Keychain) | service with read, write and delete | Android Keystore | Credential Locker | Secret Service (libsecret) |
| **CryptoKit** | [`swift-crypto`](https://github.com/apple/swift-crypto): `import Crypto` | same | same | same |

`SecRandomCopyBytes` needs no adapter: `SystemRandomNumberGenerator` is in the standard library. `swift-crypto` has nothing
for the Secure Enclave.

### Notifications, widgets and system features

| Apple | Shared code | Android | Windows | Linux |
| --- | --- | --- | --- | --- |
| **UserNotifications**, local | service with allow, schedule and cancel | `NotificationManager`; needs permission from Android 13 | `AppNotificationManager` | `GNotification` |
| **UserNotifications**, push | the same service passes your server a token | Firebase Cloud Messaging | Windows Push Notification Services | leave out |
| **WidgetKit**, **ActivityKit** | share the models only | Jetpack Glance, in Kotlin | leave out at first | leave out |
| **AppIntents** | plain functions that the intent calls | app shortcuts | leave out | leave out |
| **TipKit** | TepUI's stand-in ([below](#tips)) | same | same | same |
| **BackgroundTasks** | service | WorkManager | leave out at first | leave out |
| **CoreSpotlight**, **Handoff** | leave out | | | |

### Data and servers

| Apple | Shared code |
| --- | --- |
| **SwiftData** | TepUI's stand-in; [what it covers](SwiftData.md) |
| **CoreData** | move to SwiftData, or to SQLite behind a repository protocol |
| **CloudKit** | a service. Other platforms need your own server, or CloudKit's web API |
| **Network** | `URLSession` for requests. Instead of asking `NWPathMonitor` first, make the request and handle the failure. For sockets, SwiftNIO |
| **Firebase** | a service for each product you use. Its Swift SDK is for Apple platforms. Use its Kotlin SDK on Android; on Windows and Linux, its REST API, or its [C++ SDK](https://firebase.google.com/docs/cpp/learn-more), whose desktop support is meant for development |
| **Analytics, crash reports** | one `TelemetryService` that does nothing by default, which also suits tests |

### Buying things

`import StoreKit` works for `requestReview`. Purchases don't exist in TepUI, so put them behind a service that lists
products, buys one, and says what the person owns.

- **Android:** Google Play Billing. Check Google Play's rules on which goods have to use it.
- **Windows:** `Windows.Services.Store` for apps from the Microsoft Store.
- **Linux:** no store API to call; sell through your website.

Keep a record of purchases on your own server if people should have them on every device.

### Media, documents and graphics

| Apple | Shared code |
| --- | --- |
| **AVKit** `VideoPlayer` | TepUI's stand-in for simple playback from a URL |
| **AVFoundation** | a service for recording, editing or custom playback: Media3 and CameraX on Android, `MediaPlayer` and `MediaCapture` on Windows, GStreamer on Linux |
| **PDFKit**, `UIGraphicsPDFRenderer` | show a PDF by opening it in the system's viewer. To make one, use a service: `PdfDocument` on Android, Cairo on Linux; on Windows use a library |
| **Metal**, **MetalKit** | [TepWebGPU](../Packages/TepWebGPU/README.md), an optional package: a renderer in Swift and WGSL for all platforms but Windows (`strata-7rca`). A view of your own can host `GtkGLArea` on Linux, a `SurfaceView` or `TextureView` on Android and a `SwapChainPanel` on Windows, with a [`TepNativeViewRepresentable`](#uikit-and-appkit). Shaders in Metal's language have to be written again |
| **SwiftUI shaders** (`colorEffect`, `layerEffect`, `distortionEffect`) | not covered yet. `saturation`, `brightness`, `contrast`, `hueRotation`, `colorInvert`, gradients and `Canvas` need no shader |
| **`TextRenderer`**, `Text.customAttribute` | work, also animated: the host says where the characters are, and a `Canvas` draws them. The context's filters, such as `blur`, have no effect |
| **`TextEditor` for an `AttributedString`** | works, with selections, typing attributes and formatting definitions |
| **Find and replace** (`.findNavigator`) | a bar over the text editors in the view, or under them on a phone. The app has the button or menu item that opens it: no key opens it by itself. |
| **QuickLook** | open the file in the system's own app |
| **Vision**, **CoreML**, **Speech** | a service. ML Kit and LiteRT on Android; ONNX Runtime runs on all three |
| **RealityKit**, **ARKit**, **GroupActivities** | leave out |

### UIKit and AppKit

Colors, images, fonts, paths, the clipboard and haptics have stand-ins that come with `import SwiftUI`. A file that says
`import UIKit` outright needs `TepUIKit` and a compiler flag for its target; the
[adoption skill](../.agents/skills/tepui-adopt/SKILL.md) shows how. For the rest:

`UIPasteboard` and `NSPasteboard` take texts, links and images (PNG, JPEG, GIF or WebP) to and from other programs, as
`PasteButton`, `.copyable` and `.pasteDestination` do. On Windows other programs get the text only, so far.
`setItems(_:options:)` lets a text expire. A `localOnly` one stays out of the clipboard's history and off other devices on
Windows; Android doesn't show it when it is copied, and clipboard managers that follow KDE's hint for passwords skip it on
Linux. On Android an app in the background can't clear the clipboard: the text goes once the app is in front again.

| UIKit or AppKit | Instead |
| --- | --- |
| `UIDocumentPickerViewController`, `NSOpenPanel`, `NSSavePanel` | `.fileImporter`, `.fileExporter` |
| `UIActivityViewController`, `NSSharingServicePicker` | `ShareLink` |
| `UIImagePickerController` | `PhotosPicker` |
| `SFSafariViewController` | `Link` or `@Environment(\.openURL)` |
| `MFMailComposeViewController` | a `mailto:` link |
| `UIApplicationDelegate`, `NSApplicationDelegate` | keep it with its adaptor, see below; links go to `.onOpenURL` |
| `UIHostingController`, `NSHostingController`, `NSHostingView` | work inside a representable, which then shows their SwiftUI view. For a window of its own, use a scene and `openWindow` |
| `UIHostingConfiguration`, `NSHostingMenu` | for cells and menus that UIKit and AppKit draw: a `List` or a `Menu` |
| `UIGestureRecognizerRepresentable`, `NSGestureRecognizerRepresentable` | work with the tap, pan, press, pinch and rotation recognizers. One of your own that reads touches: `DragGesture(minimumDistance: 0)` |
| `UITraitBridgedEnvironmentKey` | an `EnvironmentKey` alone: there are no traits to bridge |
| `sendAction(#selector(UIResponder.resignFirstResponder), …)` to hide the keyboard | `@FocusState`, set to `false` or `nil`. `#selector` needs Objective-C |
| `.onCommand(#selector(…))` | `.onCopyCommand`, `.onCutCommand`, `.onPasteCommand`, `.onDeleteCommand`, `.onMoveCommand` or `.onExitCommand` (also Back on Android) for those; `.keyboardShortcut` or `.onKeyPress` for others. There are no selectors without the Objective-C runtime. |
| `UIViewRepresentable`, `NSViewRepresentable` | rebuild it in SwiftUI if you can, with `Canvas` for custom drawing |

**App delegates.** `@UIApplicationDelegateAdaptor(AppDelegate.self) var delegate` and the AppKit one compile as they are,
if the class is based on `NSObject` or `UIResponder`. TepUI creates it once and calls:

| Called | Where |
| --- | --- |
| `willFinishLaunching`, `didFinishLaunching` (without options), `configurationForConnecting` and the scene delegate's `willConnectTo` | everywhere |
| becoming active, resigning, entering the background and foreground, for the app and its scene | Linux and Android |
| `applicationWillTerminate` | Linux, and Windows, as the last window goes |
| `applicationShouldTerminate`, with `reply(toApplicationShouldTerminate:)` for later | Linux, when the main window closes; Windows, when the last window closes; both, and Android, for `NSApplication.shared.terminate(_:)` |

On Android and Windows, start from the `App` for this, as `tepui init` does: `createAppSession(MyApp())` rather than
`createSession { ContentView() }`, which shows only that view.

`registerForRemoteNotifications()` reports a failure to the delegate, as there is no push service behind it. Quick actions
and background fetches aren't called. Changing the app's icon throws an error.

**The screen and vibration.** `UIApplication.shared.isIdleTimerDisabled = true` keeps the screen on while the app shows, as
does the Mac's `ProcessInfo.processInfo.beginActivity(options: .idleDisplaySleepDisabled, reason:)`, on Linux, Android and
Windows.
`UIImpactFeedbackGenerator` and the like, `NSHapticFeedbackManager` and `.sensoryFeedback` vibrate on Android, if the phone
has such effects and the person hasn't turned touch feedback off.

**Sounds.** `NSSound(named:)` plays a sound file of the app or, for the Mac's own names such as "Tink", the nearest sound
of the system: Android has only the one that the person chose for notifications, and Linux those of the freedesktop sound
theme, if it is installed. `NSSound(contentsOf:byReference:)` plays a file. `play()` returns false where there is nothing to
play.

`AVAudioPlayer` comes with `TepAVKit`. It plays, pauses, repeats, and tells its delegate of the end; it has no `duration` and
no levels. On Linux the kinds of files depend on the GStreamer plug-ins of the computer. Windows plays WAV files, one at a
time, without volume, repeats or an end that the delegate hears of (`strata-0vmi`).

**Pictures of views.** `ImageRenderer` draws on Linux and Android; on Windows its images are nil. On Android it needs a
window of the app, and what loads later, such as `AsyncImage`, isn't in the picture. `render` draws pixels.

`TepNativeViewRepresentable` shows a control of your own. On Linux, `makeNativeView` returns an object that conforms to
`TepGTKWidget` and holds a `GtkWidget`, which `updateNativeView` keeps up to date. Give it a `frame`.

On Android the control is a composable, registered under the view's `nativeViewTypeName`. It shows what the Swift view
gives in `nativeViewData`, and what it sends arrives in `nativeViewSent(_:context:)`:

```kotlin
TepNativeViewRegistry.register("PlaceMap") { node, _, bridge ->
    MyMap(node.nativeViewData["place"], onTap = { bridge.sendToSwift(node.handle, it) })
}
```

On Windows it is any WinUI control, or a whole page in C#. Register it once, before the first window opens; it is then
there in every window. Say your Swift code has this view:

```swift
struct CustomerPage: TepNativeViewRepresentable {
    let name: String
    let save: (String) -> Void

    var nativeViewData: [String: String] { ["name": name] }
    func nativeViewSent(_ message: String, context: TepNativeViewContext<Void>) { save(message) }

    // Only Linux shows what these make.
    func makeNativeView(context: TepNativeViewContext<Void>) -> NSObject { NSObject() }
    func updateNativeView(_ nativeView: NSObject, context: TepNativeViewContext<Void>) {}
}
```

Then the C# program that hosts it has the page, here a `UserControl` of your own:

```csharp
protected override void OnTepLaunched(LaunchActivatedEventArgs args)
{
    TepWinUINativeViews.Register("CustomerPage",
        make: send => new CustomerPage(send),                 // send("…") arrives in nativeViewSent
        update: (page, data) => page.ShowName(data["name"]),  // at first, and when the data changes
        close: page => page.StopTimers());                    // the view is gone, or its window closed
    OpenSessionWindow("My app", create_session()).Activate();
}
```

The page stays the same object while its data changes, so what a person typed in it stays. A page that is to fill its place
asks for it in Swift, with `.frame(maxWidth: .infinity, maxHeight: .infinity)`. Values are strings: for more than a few,
send JSON in one of them. [`CustomerPage.cs`](../Sources/TepWinUI/WinUIHost/TepWinUI.Harness/CustomerPage.cs) is a full example.

## Recipes

### Maps

`import MapKit` can stay: add the `MapKit` product, and TepUI draws `Map` with tiles from
[OpenStreetMap](https://www.openstreetmap.org), which is free and needs no key. `Marker`, `Annotation`, `MapCircle`,
`MapPolyline`, `MapPolygon`, `MapCameraPosition`, selection, `MapReader`, `onMapCameraChange` and the older
`Map(coordinateRegion:)` work. People drag and pinch, double-tap to zoom in, turn the wheel, or use the zoom buttons on Linux and Windows.

**Which maps you use is up to you.** OpenStreetMap is only what you get if you don't choose. Its public server is
[run on donations](https://operations.osmfoundation.org/policies/tiles/), promises nothing, and may refuse an app that uses it
a lot, so choose a server before you have many users. Any server with tiles in the usual `z/x/y` numbering will do:

```swift
#if !os(iOS) && !os(macOS)
import MapKit

extension View {
    func ourMaps() -> some View {
        mapTileSource(MapTileSource(
            urlTemplate: "https://tiles.example.com/{z}/{x}/{y}.png?key=…",
            credit: "© Example Maps, © OpenStreetMap contributors",
            creditURL: URL(string: "https://example.com/copyright")))
    }
}
#endif
```

If the address comes from your own server, you can change it without an update of the app. A provider's own Android or Windows
control fits in a [`TepNativeViewRepresentable`](#uikit-and-appkit).

What is different:

- The credit is always on the map, as providers ask. Tiles are kept on the device for as long as their server says, or a week.
- Maps are flat, with north up. `heading`, `pitch` and `mapStyle` have no effect, and a new position is jumped to.
- Nothing shows where the device is: `UserAnnotation` and `MapUserLocationButton` are empty, and `.userLocation(fallback:)` is
  its fallback.
- Search, directions, Look Around and the details of places are Apple's services. `MKLocalSearch`, `MKDirections` and
  `MKMapView` aren't there, and `MKMapItemRequest` always fails.
- `openInMaps()` opens OpenStreetMap's website.

### Signing in

Signing in through the browser works on every platform, for your own accounts as well as Google's and Apple's:

1. Open your sign-in page with `@Environment(\.openURL)`.
2. The page returns to the app through a link of its own, such as `myapp://signed-in?code=…`.
3. Receive it in `.onOpenURL` and swap the code for a session on your server. Use PKCE, so a code caught by another app
   is worthless.

Tell each system which links are yours. For `myapp://…`:

| Platform | How |
| --- | --- |
| Android | `tepui init` or `tepui add android` with `--url-scheme myapp`, or add the [intent filter](Packaging.md#links-that-open-the-app) yourself |
| macOS, Linux | `tepui package --url-scheme myapp`; in an Xcode project, add it under URL Types |
| Windows | `linkSchemes` in `tepui-app.json`, and a scheme that your installer or manifest [registers](Packaging.md#links-that-open-the-app) |

### Tips

`import TipKit` can stay: add the `TipKit` product, and TepUI draws the tips. `TipView`, `popoverTip`, `TipGroup`, rules with
`@Parameter` and events, actions, options and styles work, and what people have closed is kept with the app's preferences.

Call `Tips.configure()` when the app starts, as on Apple platforms; no tip shows before that. A few things differ:

- No arrow points from a tip to what it is about, so `arrowEdge` and `tipAnchor` have no effect.
- Tips stay on the device: `cloudKitContainer` has no effect, and App Groups throw an error.
- An event keeps its last 1000 donations, unless you give it a `donationLimit`.

### Documents

`DocumentGroup` takes values (`FileDocument`), objects (`ReferenceFileDocument`) and, with Swift 6.4 or later, the documents of the 2027 systems
(`Document`, with a reader and a writer of its own). A few things differ:

- A document is one file. A folder that looks like a file, as `.pages` does, can't be saved.
- Nothing is saved by itself. The menu has Save, and the app asks before changes are lost. It finds them by comparing what
  the document would write, so no undo actions are needed for that.
- Android ends apps in the background without asking. Unsaved changes are kept in the app's own folder until its next start,
  which shows them again, still unsaved.
- Your own reader and writer get a file, and `previous` is always nil: each time the whole document is written.
- `\.undoManager` belongs to its window, and in an editor to its document. Apps with `.commands` and document apps get
  Undo and Redo in the Edit menu of each window. An app without menus has to offer its own button. Sheets share the
  undo manager of their window
- `DocumentGroupLaunchScene` has no effect. The app starts with a new document, or with a button to open one.
  `DocumentLaunchView` shows its page.

### `NSPredicate(format:)`

Foundation has no `NSPredicate(format:)` outside Apple platforms; TepUI adds it, for files that import `SwiftUI`.
It reads comparisons, `BEGINSWITH`, `ENDSWITH`, `CONTAINS`, `LIKE` and `MATCHES` (with `[c]` and `[d]`), `IN`, `BETWEEN`,
`ANY`, `ALL` and `NONE`, `AND`, `OR` and `NOT`, `SELF`, key paths, `%@` and `%K`. It doesn't read arithmetic, functions,
`SUBQUERY` or variables. As on Apple platforms, a format that it can't read ends the app.

## Smaller things that stop a build

| Error | Fix |
| --- | --- |
| `Color` has no member `searchBox` | Xcode makes these names from the asset catalog. Elsewhere TepUI's plugin does: add `TepResourceSymbols` to the target that has the catalog (see "`Color.searchBox`" in GettingStarted.md) |
| cannot find `LocalizedStringResource` or `NSItemProvider` | add `import SwiftUI` to the file (`strata-r6o`) |
| unknown attribute `Observable`, or `URLSession` is unavailable | see [Files that import only Foundation](GettingStarted.md#files-that-import-only-foundation) |
| cannot find `PrimitiveButtonStyle` | use `ButtonStyle` if the style only changes how the button looks (`strata-7i6`) |
| `$value` of a `@FocusedBinding` not found | read `value`, and build a `Binding` from it (`strata-7i6`) |
| `scaleEffect(CGSize)` | `scaleEffect(x:y:)` (`strata-7i6`) |
| a style or view inside `#if os(iOS)` isn't found | the file has a branch for iOS and one for macOS, and the others fall through. Give the shared branch no condition |

## Parts of SwiftUI for Apple's hardware and services

What an app for iPhone, iPad and Mac uses without a condition compiles and does nothing, as it does on an iPhone without
that hardware: `onPencilDoubleTap`, `onPencilSqueeze`, `handGestureShortcut`, `interactionActivityTrackingTag`, the scene
`AssistiveAccess`, and `isSceneCaptured`, which is false. The names below are left out. Most of them are for one kind of
device, so your code has a condition around them already. Put `#if os(iOS)` or the like around the others.

| Left out | For | Instead |
| --- | --- | --- |
| `ImmersiveSpace` and its styles, actions and environment values, `RemoteImmersiveSpace`, `CompositorContent`, `ornament`, `Alignment3D`, `DepthAlignment`, `ViewDimensions3D`, `Viewpoint3D`, `SpatialEventGesture`, `preferredSurroundingsEffect`, `upperLimbVisibility`, `WorldTrackingLimitation` | Apple Vision Pro | a window. An ornament can be an `overlay` or a toolbar |
| `digitalCrownRotation`, `digitalCrownAccessory`, `accessibilityQuickAction`, `listRowPlatterColor`, `CarouselListStyle`, `EllipticalListStyle`, `CarouselTabViewStyle`, `SnapshotData` | Apple Watch | a `Slider` or `Stepper` for the crown |
| `onPlayPauseCommand`, `pageCommand`, `CardButtonStyle` | Apple TV | `onKeyPress` |
| `touchBar` and its parts | older MacBook Pros | toolbars and commands |
| `exportableToServices`, `importableFromServices` | the Services menu of macOS | `ShareLink`, `copyable`, `pasteDestination` |
| `Widget`, `WidgetBundle`, `ControlWidget` and their configurations | WidgetKit | see [widgets](#notifications-widgets-and-system-features) |
| `FetchRequest`, `SectionedFetchRequest`, `managedObjectContext` | Core Data | [SwiftData](SwiftData.md) |
| `UIHostingSceneDelegate`, `NSHostingSceneRepresentation` | scenes in a UIKit or AppKit app | the `App` protocol |
| `sceneAccessory`, `CameraCaptureAccessory` | parts of some iPhones | leave out |
| `FrameResizePosition`, `FrameResizeDirection` | pointers at the edge of a view, on macOS | `pointerStyle` with another style |
| `isUserAuthenticationEnabled` | Apple's sign-in to the device | a service, see [Signing in](#signing-in-and-keeping-secrets) |

## Stand-ins

These products let the import stay as it is: `SwiftUI`, `Combine`, `Charts`, `PhotosUI`, `AVKit`,
`UniformTypeIdentifiers`, `OSLog`, `os`, `CoreGraphics`, `CoreTransferable`, `Accessibility`, `StoreKit` (`requestReview`
only), `CoreLocation` (coordinates and distances), `CoreMedia` (`CMTime`), `TipKit`, `MapKit` (maps, not search) and `SwiftData`. `TepWebKit`, `TepUIKit` and `TepAppKit` have names of their own.
[Getting Started](GettingStarted.md#3-choosing-your-import-strategy) shows how to add them.

The `Charts` stand-in draws bars, lines, areas, points, rules, rectangles and sectors, with stacks, axis marks, scales,
legends, annotations, overlays and `ChartProxy`. Labels and annotations show the texts in their views, but no images or
views of your own. `LinePlot`, `BarPlot` and the others draw a collection, and `LinePlot` and `AreaPlot` a function. Axes can
be logarithmic, bent or reversed. Numbers in `foregroundStyle(by:)` and `symbolSize(by:)` are scales, names take turns.
A legend and axis titles can be views of your own, at any side of the chart. `chartPlotStyle` and the styles of the axes
give the plot a size, a background and a border. All of it is drawn behind the marks, so an overlay there doesn't cover
them and a clip shape doesn't cut them. 3D charts are missing.

Charts scroll with `chartScrollableAxes`, `chartXVisibleDomain`, `chartScrollPosition` and `.valueAligned` stops, and select
with `chartXSelection`, `chartYSelection` and `chartAngleSelection`. On Linux and Windows a value is selected by pointing at
it, a range by dragging, and a click takes the range back. On Android hold a finger on the chart, then move it; a chart with
both a value and a range selects the range. `chartGesture` puts a gesture of your own in place of these.

The `CoreLocation` stand-in is for models that hold a `CLLocation` or a `CLLocationCoordinate2D`. Its `CLLocationManager`
always says that access was denied, so the app does what it does when someone says no. To get real locations, use
[a service](#services-one-protocol-an-adapter-per-platform). With a stand-in, `canImport` of its name is true on every
platform, so put `#if os(iOS) || os(macOS)` around code that needs Apple's own framework.

If your app needs a framework that isn't here, or a path that turned out differently, please open an issue.
