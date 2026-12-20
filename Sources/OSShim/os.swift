// Non-Apple `os` drop-in shim:
// Re-exports `TepOSLog` so unmodified `import os` (`Logger`, `OSLog`, `os_log`) compiles
// cleanly on Linux, Windows, and Android.

@_exported import TepOSLog
