# StrataAndroid (Native Swift + Jetpack Compose Material 3 Backend)

`StrataAndroid` implements `StrataCore.StrataBackend` on Android by compiling your Swift 6 app natively via the official **Swift SDK for Android** and streaming batched widget diffs over JNI to a lightweight, reactive Kotlin Jetpack Compose host (`Android/StrataComposeHost.kt`).

See [docs/RFC-0002-Android-Compose.md](../../docs/RFC-0002-Android-Compose.md) for the full design, Material 3 adaptive phone/tablet mappings, and incremental Skip interoperability guide.
