// Non-Apple OSLog drop-in shim:
// Re-exports `TepOSLog` so unmodified `import OSLog` compiles cleanly on Linux, Windows, and Android.

@_exported import TepOSLog
