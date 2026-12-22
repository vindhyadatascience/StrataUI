// Backs the `SwiftUI`, `Combine`, `Charts`, ... products while packages are resolved on a Mac, so a
// manifest that depends on them for Linux, Windows and Android also resolves there. The real
// targets cannot be declared on a Mac: their modules would hide Apple's frameworks.
#if !canImport(Darwin)
#error("Set TEPUI_SWIFTUI_SHIM=1 when cross-compiling from a Mac (`tepui build` does this for you).")
#endif
