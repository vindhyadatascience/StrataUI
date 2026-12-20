// Non-Apple CoreTransferable drop-in shim:
// Re-exports `TepCore` (`Transferable`, `TransferRepresentation`, `DataRepresentation`,
// `CodableRepresentation`, `FileRepresentation`, `ProxyRepresentation`) so unmodified
// `import CoreTransferable` compiles cleanly on Android, Linux, and Windows.

@_exported import TepCore
