// Non-Apple UniformTypeIdentifiers drop-in shim:
// Re-exports `TepUniformTypeIdentifiers` so unmodified `import UniformTypeIdentifiers`
// compiles cleanly on Linux, Windows, and Android and shares one `UTType` with `TepCore`.

@_exported import TepUniformTypeIdentifiers
