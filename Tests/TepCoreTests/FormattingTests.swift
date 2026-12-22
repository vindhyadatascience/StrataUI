import Foundation
import Testing
@testable import TepCore

@Suite("Measurements, names and item providers")
struct FormattingTests {
    static let measurements: [(Double, Dimension, String, String, String, String, String)] = [
        // value, unit; as provided in English: wide, abbreviated, narrow; general in the US and in Germany
        (1, UnitLength.meters, "1 meter", "1 m", "1m", "3.3 ft", "1 m"),
        (1234.567, UnitLength.meters, "1,234.567 meters", "1,234.567 m", "1,234.567m", "4,050 ft", "1,2 km"),
        (0.256, UnitLength.miles, "0.256 miles", "0.256 mi", "0.256mi", "1,352 ft", "412 m"),
        (3, UnitLength.inches, "3 inches", "3 in", "3″", "3 in", "7,6 cm"),
        (1, UnitLength.feet, "1 foot", "1 ft", "1′", "1 ft", "30 cm"),
        (21.55, UnitTemperature.celsius, "21.55 degrees Celsius", "21.55°C", "21.55°C", "70.79°F", "21,55 °C"),
        (72, UnitTemperature.fahrenheit, "72 degrees Fahrenheit", "72°F", "72°", "72°F", "22,222222 °C"),
        (2, UnitMass.grams, "2 grams", "2 g", "2g", "0.071 oz", "2 g"),
        (2, UnitMass.pounds, "2 pounds", "2 lb", "2#", "2 lb", "907 g"),
        (90, UnitSpeed.kilometersPerHour, "90 kilometers per hour", "90 km/h", "90km/h", "56 mph", "90 km/h"),
        (1200, UnitArea.squareKilometers, "1,200 square kilometers", "1,200 km²", "1,200km²", "463 sq mi", "1.200 km²"),
        (12, UnitArea.squareFeet, "12 square feet", "12 sq ft", "12ft²", "12 sq ft", "1,1 m²"),
        (12, UnitArea.hectares, "12 hectares", "12 ha", "12ha", "30 ac", "12 ha"),
        (90, UnitDuration.minutes, "90 minutes", "90 min", "90m", "90 min", "90 min"),
        (3, UnitInformationStorage.megabytes, "3 megabytes", "3 MB", "3MB", "3 MB", "3 MB"),
    ]

    @Test("Measurements read as they do on Apple platforms", arguments: 0..<measurements.count)
    func measurement(index: Int) {
        let (value, unit, wide, abbreviated, narrow, american, german) = Self.measurements[index]
        let (us, de) = (Locale(identifier: "en_US"), Locale(identifier: "de_DE"))
        #expect(MeasurementText.string(value, unit, width: .wide, convert: false, locale: us) == wide)
        #expect(MeasurementText.string(value, unit, width: .abbreviated, convert: false, locale: us) == abbreviated)
        #expect(MeasurementText.string(value, unit, width: .narrow, convert: false, locale: us) == narrow)
        #expect(MeasurementText.string(value, unit, width: .abbreviated, convert: true, locale: us) == american)
        #expect(MeasurementText.string(value, unit, width: .abbreviated, convert: true, locale: de) == german)
        #if canImport(Darwin)
        func check<U: Dimension>(_ unit: U) {
            let measurement = Measurement(value: value, unit: unit)
            func apple(_ width: Measurement<U>.FormatStyle.UnitWidth, _ usage: MeasurementFormatUnitUsage<U>, _ locale: Locale) -> String {
                measurement.formatted(Measurement<U>.FormatStyle(width: width, locale: locale, usage: usage))
            }
            #expect(apple(.wide, .asProvided, us) == wide)
            #expect(apple(.abbreviated, .asProvided, us) == abbreviated)
            #expect(apple(.narrow, .asProvided, us) == narrow)
            #expect(apple(.abbreviated, .general, us) == american)
            if !(unit is UnitDuration) { #expect(apple(.abbreviated, .general, de) == german) } // "90 Min.": German words aren't known here
        }
        // Apple's needs the unit's own type to know what to convert to.
        switch unit {
        case let unit as UnitLength: check(unit)
        case let unit as UnitTemperature: check(unit)
        case let unit as UnitMass: check(unit)
        case let unit as UnitSpeed: check(unit)
        case let unit as UnitArea: check(unit)
        case let unit as UnitDuration: check(unit)
        case let unit as UnitInformationStorage: check(unit)
        default: Issue.record("not compared with Apple's: \(unit.symbol)")
        }
        #endif
    }

    @Test("Formatted measurements and names, as apps ask for them")
    func formatted() {
        let us = Locale(identifier: "en_US")
        #expect(Measurement(value: 3.14159, unit: UnitLength.meters).formatted(
            .measurement(width: .abbreviated, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(2))).locale(us)) == "3.14 m")
        #expect(Measurement(value: 72, unit: UnitTemperature.fahrenheit).formatted(.measurement(width: .narrow, usage: .weather).locale(us)) == "72°")

        var name = PersonNameComponents(givenName: "Ada", familyName: "Lovelace")
        #expect(name.formatted() == "Ada Lovelace")
        #expect(name.formatted(.name(style: .short)) == "Ada")
        name.namePrefix = "Dr."; name.middleName = "King"; name.nameSuffix = "PhD"; name.nickname = "Addy"
        #expect(name.formatted(.name(style: .short)) == "Addy")
        #expect(name.formatted(.name(style: .long)) == "Dr. Ada King Lovelace PhD")
        #expect(name.formatted(.name(style: .abbreviated)) == "AL")
        let japanese = PersonNameComponents(givenName: "太郎", familyName: "山田")
        #expect(japanese.formatted() == "山田太郎")
        for name in [name, japanese, PersonNameComponents(), PersonNameComponents(familyName: "Li")] {
            #expect(PersonNameText.string(name, .short) == name.formatted(.name(style: .short)))
            #expect(PersonNameText.string(name, .medium) == name.formatted(.name(style: .medium)))
            #expect(PersonNameText.string(name, .long) == name.formatted(.name(style: .long)))
            #expect(PersonNameText.string(name, .abbreviated) == name.formatted(.name(style: .abbreviated)))
        }
    }

    #if !canImport(Darwin)
    @Test("An item provider hands over the data registered for a type")
    func itemProvider() {
        final class Box: @unchecked Sendable { var data: Data?; var error: (any Error)?; var item: Any? }
        let box = Box()
        let provider = NSItemProvider()
        provider.registerDataRepresentation(forTypeIdentifier: "com.example.plant", visibility: .all) { $0(Data("fern".utf8), nil); return nil }
        #expect(provider.hasItemConformingToTypeIdentifier("com.example.plant"))
        #expect(!provider.hasItemConformingToTypeIdentifier("public.png"))
        provider.loadDataRepresentation(forTypeIdentifier: "com.example.plant") { data, _ in box.data = data }
        #expect(box.data == Data("fern".utf8))
        provider.loadDataRepresentation(forTypeIdentifier: "public.png") { data, error in (box.data, box.error) = (data, error) }
        #expect(box.data == nil && box.error != nil)
        let text = NSItemProvider(object: "Hello")
        #expect(text.hasItemConformingToTypeIdentifier("public.text")) // which plain text conforms to
        text.loadItem(forTypeIdentifier: "public.plain-text") { item, _ in box.item = item }
        #expect(box.item as? String == "Hello")
    }
    #endif
}
