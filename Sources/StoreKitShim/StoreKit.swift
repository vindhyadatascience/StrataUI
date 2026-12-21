// Non-Apple StoreKit drop-in shim:
// Re-exports `TepCore` (`RequestReviewAction` and the `requestReview` environment value) so an
// unmodified `import StoreKit` for review prompts compiles cleanly on Android, Linux, and Windows.
// Purchases and App Store transactions have no counterpart here.

@_exported import TepCore
