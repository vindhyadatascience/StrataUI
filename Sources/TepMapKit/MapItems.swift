// Places with a name, and the few other MapKit types that views use.

import Foundation
import TepCore

open class MKPlacemark: NSObject, @unchecked Sendable {
    public let coordinate: CLLocationCoordinate2D
    public var name: String?

    public init(coordinate: CLLocationCoordinate2D) { self.coordinate = coordinate }

    public var location: CLLocation? { CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude) }
}

open class MKAddress: NSObject, @unchecked Sendable {
    public let fullAddress: String
    public let shortAddress: String?

    public init?(fullAddress: String, shortAddress: String?) {
        guard !fullAddress.isEmpty else { return nil }
        self.fullAddress = fullAddress
        self.shortAddress = shortAddress
    }
}

open class MKMapItem: NSObject, Identifiable, @unchecked Sendable {
    public struct Identifier: Hashable, RawRepresentable, Codable, Sendable {
        public let rawValue: String
        public init?(rawValue: String) {
            guard !rawValue.isEmpty else { return nil }
            self.rawValue = rawValue
        }
    }

    public let placemark: MKPlacemark
    public let address: MKAddress?
    public var name: String?
    public var phoneNumber: String?
    public var url: URL?
    public var timeZone: TimeZone?
    public var pointOfInterestCategory: MKPointOfInterestCategory?
    /// Only Apple gives these out.
    public var identifier: Identifier? { nil }
    public var isCurrentLocation: Bool { false }
    public var location: CLLocation { CLLocation(latitude: placemark.coordinate.latitude, longitude: placemark.coordinate.longitude) }

    public init(placemark: MKPlacemark) {
        self.placemark = placemark
        address = nil
        name = placemark.name
    }

    public init(location: CLLocation, address: MKAddress?) {
        placemark = MKPlacemark(coordinate: location.coordinate)
        self.address = address
    }

    /// Opens OpenStreetMap's website.
    @MainActor @discardableResult
    open func openInMaps(launchOptions: [String: Any]? = nil) -> Bool {
        guard let url = websiteURL else { return false }
        EnvironmentValues().openURL(url)
        return true
    }

    var websiteURL: URL? {
        let place = "\(placemark.coordinate.latitude)", other = "\(placemark.coordinate.longitude)"
        return URL(string: "https://www.openstreetmap.org/?mlat=\(place)&mlon=\(other)#map=16/\(place)/\(other)")
    }
}

/// Always fails: only Apple can look up the places that these identifiers are for.
open class MKMapItemRequest: NSObject, @unchecked Sendable {
    public let mapItemIdentifier: MKMapItem.Identifier?

    public init(mapItemIdentifier: MKMapItem.Identifier) { self.mapItemIdentifier = mapItemIdentifier }

    open var mapItem: MKMapItem {
        get async throws { throw MKError(.placemarkNotFound) }
    }
}

public struct MKError: Error, Equatable, Sendable {
    public enum Code: UInt, Sendable {
        case unknown = 1, serverFailure, loadingThrottled, placemarkNotFound, directionsNotFound, decodingFailure
    }

    public let code: Code
    public init(_ code: Code) { self.code = code }
}

public struct MKPointOfInterestCategory: RawRepresentable, Hashable, Sendable {
    public let rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }

    public static let airport = Self(rawValue: "airport"), atm = Self(rawValue: "atm"), bakery = Self(rawValue: "bakery")
    public static let bank = Self(rawValue: "bank"), beach = Self(rawValue: "beach"), brewery = Self(rawValue: "brewery")
    public static let cafe = Self(rawValue: "cafe"), campground = Self(rawValue: "campground"), carRental = Self(rawValue: "carRental")
    public static let evCharger = Self(rawValue: "evCharger"), fireStation = Self(rawValue: "fireStation")
    public static let fitnessCenter = Self(rawValue: "fitnessCenter"), foodMarket = Self(rawValue: "foodMarket")
    public static let gasStation = Self(rawValue: "gasStation"), hospital = Self(rawValue: "hospital"), hotel = Self(rawValue: "hotel")
    public static let laundry = Self(rawValue: "laundry"), library = Self(rawValue: "library"), marina = Self(rawValue: "marina")
    public static let movieTheater = Self(rawValue: "movieTheater"), museum = Self(rawValue: "museum")
    public static let nationalPark = Self(rawValue: "nationalPark"), nightlife = Self(rawValue: "nightlife")
    public static let park = Self(rawValue: "park"), parking = Self(rawValue: "parking"), pharmacy = Self(rawValue: "pharmacy")
    public static let police = Self(rawValue: "police"), postOffice = Self(rawValue: "postOffice")
    public static let publicTransport = Self(rawValue: "publicTransport"), restaurant = Self(rawValue: "restaurant")
    public static let restroom = Self(rawValue: "restroom"), school = Self(rawValue: "school"), stadium = Self(rawValue: "stadium")
    public static let store = Self(rawValue: "store"), theater = Self(rawValue: "theater"), university = Self(rawValue: "university")
    public static let winery = Self(rawValue: "winery"), zoo = Self(rawValue: "zoo")
}

public struct PointOfInterestCategories: ExpressibleByArrayLiteral, Sendable {
    public static let all = Self(), excludingAll = Self()
    public static func including(_ categories: [MKPointOfInterestCategory]) -> Self { Self() }
    public static func excluding(_ categories: [MKPointOfInterestCategory]) -> Self { Self() }
    init() {}
    public init(arrayLiteral: MKPointOfInterestCategory...) {}
}

public enum MKOverlayLevel: Int, Sendable {
    case aboveRoads, aboveLabels
}
