// Non-Apple Combine drop-in shim (strata-7f4.2).
//
// On Apple platforms SwiftUI re-exports Combine, which is where ObservableObject and @Published
// live, so model files commonly `import Combine` (or just Foundation alongside SwiftUI files).
// On Linux, Windows and Android there is no Combine, so this module provides those names from
// StrataCore's Combine-free implementation, the same types the SwiftUI shim uses.
//
// Only the Combine side is re-exported: a file that imports Combine does not see SwiftUI views.
// Publisher chains (sink, debounce, map, assign, Timer.publish) are not provided: strata-7f4.15.

@_exported import protocol StrataCore.ObservableObject
@_exported import class StrataCore.Published
@_exported import class StrataCore.ObservableObjectPublisher
