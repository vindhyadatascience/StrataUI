// Non-Apple Combine drop-in shim (strata-7f4.2, strata-7f4.15).
//
// On Apple platforms SwiftUI re-exports Combine, which is where ObservableObject, @Published,
// and publisher chains live. On Linux, Windows, and Android this module re-exports TepCombine
// — the exact same module TepCore re-exports — so `import Combine` gives model-only files full
// Combine publisher chains (`PassthroughSubject`, `CurrentValueSubject`, `AnyPublisher`, `Just`,
// `Empty`, `Fail`, `Future`, `Publishers.*`, `debounce`, `map`, `filter`, `combineLatest`,
// `merge`, `zip`, `sink`, `assign`, `Timer.publish`, `NotificationCenter.publisher`, etc.)
// with ONE unified `ObservableObject` protocol and zero SwiftUI view leakage.

@_exported import TepCombine
