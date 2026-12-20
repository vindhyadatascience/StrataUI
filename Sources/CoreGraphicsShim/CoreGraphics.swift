// Non-Apple CoreGraphics drop-in shim:
// Re-exports `TepCoreGraphics` (`CGImage`, `CGColorSpace`, `CGDataProvider`, `CGBitmapInfo`,
// `CGImageAlphaInfo`, `CGImageByteOrderInfo`) so unmodified `import CoreGraphics` compiles and
// renders live pixels through `Image(decorative: cgImage, scale:)` on Android, Linux, and Windows.

@_exported import TepCoreGraphics
