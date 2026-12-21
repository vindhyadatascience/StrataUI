// Non-Apple Accessibility drop-in shim:
// Re-exports `TepCore` (`AXChartDescriptor`, `AXChartDescriptorRepresentable`, the axis, series
// and data-point descriptors) so unmodified `import Accessibility` compiles cleanly on Android,
// Linux, and Windows.

@_exported import TepCore
