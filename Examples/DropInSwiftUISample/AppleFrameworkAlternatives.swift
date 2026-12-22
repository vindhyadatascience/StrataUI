// The sample code of docs/AppleFrameworks.md. CI compiles this file on every platform, and a test checks that the
// guide shows the same code.

import Foundation
import SwiftUI

// [guide: model]
/// Where something is. Shared models use this in place of `CLLocation`.
public struct Coordinate: Codable, Hashable, Sendable {
    public var latitude: Double
    public var longitude: Double

    public init(latitude: Double, longitude: Double) {
        self.latitude = latitude
        self.longitude = longitude
    }
}
// [end]

// [guide: service]
/// What the app needs from the system, in the app's own words.
public protocol LocationProviding: Sendable {
    func currentLocation() async throws -> Coordinate
}

public extension EnvironmentValues {
    /// `nil` where the app has no way to find the location.
    @Entry var locationProvider: (any LocationProviding)? = nil
}
// [end]

// [guide: view]
public struct NearbyButton: View {
    @Environment(\.locationProvider) private var locationProvider
    @State private var failed = false
    private let found: @MainActor (Coordinate) -> Void

    public init(found: @escaping @MainActor (Coordinate) -> Void) {
        self.found = found
    }

    public var body: some View {
        // Without a provider there is no button, rather than one that does nothing.
        if let locationProvider {
            Button("Find places near me") {
                Task {
                    do {
                        found(try await locationProvider.currentLocation())
                    } catch {
                        failed = true
                    }
                }
            }
            .alert("Your location isn't available", isPresented: $failed) {
                Button("OK") {}
            }
        }
    }
}
// [end]

// [guide: adapter]
#if canImport(CoreLocation)
import CoreLocation

public struct CoreLocationProvider: LocationProviding {
    public init() {}

    public func currentLocation() async throws -> Coordinate {
        let manager = CLLocationManager()
        defer { withExtendedLifetime(manager) {} }
        manager.requestWhenInUseAuthorization()
        for try await update in CLLocationUpdate.liveUpdates() {
            if [.denied, .restricted].contains(manager.authorizationStatus) { break }
            if let found = update.location?.coordinate {
                return Coordinate(latitude: found.latitude, longitude: found.longitude)
            }
        }
        throw CancellationError()
    }
}
#endif
// [end]

// [guide: map]
#if canImport(MapKit)
import MapKit
#endif

public struct PlaceMap: View {
    private let name: String
    private let place: Coordinate

    public init(name: String, place: Coordinate) {
        self.name = name
        self.place = place
    }

    public var body: some View {
        #if canImport(MapKit)
        Map(initialPosition: .region(MKCoordinateRegion(center: center, latitudinalMeters: 1000, longitudinalMeters: 1000))) {
            Marker(name, coordinate: center)
        }
        #else
        Link("Show \(name) on a map", destination: place.mapPage)
        #endif
    }

    #if canImport(MapKit)
    private var center: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: place.latitude, longitude: place.longitude)
    }
    #endif
}

public extension Coordinate {
    /// A web page with this place in the middle of a map.
    var mapPage: URL {
        URL(string: "https://www.openstreetmap.org/?mlat=\(latitude)&mlon=\(longitude)#map=16/\(latitude)/\(longitude)")!
    }
}
// [end]

// [guide: tip]
/// A tip that stays away once it is closed, in place of TipKit's `TipView`.
public struct TipCard: View {
    @AppStorage private var closed: Bool
    private let title: LocalizedStringKey
    private let message: LocalizedStringKey

    public init(id: String, title: LocalizedStringKey, message: LocalizedStringKey) {
        _closed = AppStorage(wrappedValue: false, "tip.\(id).closed")
        self.title = title
        self.message = message
    }

    public var body: some View {
        if !closed {
            HStack(alignment: .top) {
                VStack(alignment: .leading) {
                    Text(title).font(.headline)
                    Text(message).font(.subheadline)
                }
                Spacer()
                Button("Close") { closed = true }
            }
            .padding()
        }
    }
}
// [end]

// [guide: email]
public extension String {
    /// In place of `NSPredicate(format: "SELF MATCHES %@", ...)`.
    var looksLikeEmail: Bool {
        wholeMatch(of: /[A-Z0-9a-z._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,64}/) != nil
    }
}
// [end]
