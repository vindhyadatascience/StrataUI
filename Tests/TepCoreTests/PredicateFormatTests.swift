import Foundation
import Testing
@testable import TepCore

@Suite("NSPredicate(format:)")
struct PredicateFormatTests {
    nonisolated(unsafe) private static let person: [String: Any] = [
        "name": "José Smith", "age": 41, "score": 2.5, "isMember": true, "tags": ["red", "Blue"], "home": ["city": "Oslo"],
        "born": Date(timeIntervalSince1970: 1000), "pets": [["name": "Rex", "age": 3], ["name": "Tom", "age": 12]],
    ]

    /// On a Mac each answer is compared with that of Apple's own.
    @Test("Formats mean what they do on a Mac", arguments: [
        ("SELF.name == 'José Smith'", true), ("name ==[c] \"josé smith\"", true), ("name ==[cd] 'jose smith'", true), ("name == 'Jose Smith'", false),
        ("age > 40 AND age <= 41", true), ("age => 42 || score = 2.5", true), ("NOT (age < 50)", false), ("!(age == 1) && isMember == YES", true),
        ("age == 1 OR age == 41 AND score > 3", false), ("(age == 41 OR age == 1) AND score > 3", false),
        ("name BEGINSWITH 'Jos'", true), ("name BEGINSWITH[c] 'jos'", true), ("name ENDSWITH 'smith'", false), ("name CONTAINS[cd] 'E S'", true),
        ("name LIKE 'J*th'", true), ("name LIKE 'J?sé*'", true), ("name LIKE '*.*'", false),
        ("name MATCHES '[A-Z][a-zé]+ [A-Z][a-z]+'", true), ("name MATCHES 'Jos'", false), ("name MATCHES[c] 'JOS.*'", true),
        ("age IN {40, 41}", true), ("name IN {'a', 'b'}", false), ("'Blue' IN tags", true), ("tags CONTAINS 'red'", true), ("tags CONTAINS[c] 'blue'", false), ("'blue' IN[c] tags", false), ("'SMITH' IN[c] name", true),
        ("age BETWEEN {41, 50}", true), ("age BETWEEN {1, 40}", false), ("home.city == 'Oslo'", true), ("street == nil", true), ("street != NULL", false),
        ("tags.@count == 2", true), ("ANY pets.age > 10", true), ("ALL pets.age > 10", false), ("NONE pets.name == 'Max'", true),
        ("TRUEPREDICATE", true), ("FALSEPREDICATE", false), ("age != -41", true), ("score < 1e2", true),
    ])
    func means(_ format: String, _ expected: Bool) throws {
        #expect(try _PredicateFormat.test(format, [])(Self.person) == expected)
        #expect(NSPredicate(format: format, argumentArray: []).evaluate(with: Self.person) == expected)
    }

    @Test("Arguments stand for values and names")
    func arguments() throws {
        let mail = "[A-Z0-9a-z._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,64}"
        #expect(NSPredicate(format: "SELF MATCHES %@", mail).evaluate(with: "me@example.org"))
        #expect(!NSPredicate(format: "SELF MATCHES %@", mail).evaluate(with: "me@example"))
        #expect(try _PredicateFormat.test("SELF MATCHES %@", [mail])("me@example.org"))
        let test = try _PredicateFormat.test("%K >= %d AND %K IN %@ AND born < %@", ["age", 41, "name", ["José Smith"], Date()])
        #expect(test(Self.person))
        #expect(throws: (any Error).self) { try _PredicateFormat.test("age > %d", []) }
        for wrong in ["age >", "age ~ 3", "(age > 3", "age > 3 age", "name == 'x", "$x == 3"] {
            #expect(throws: (any Error).self, "\(wrong)") { try _PredicateFormat.test(wrong, []) }
        }
    }

    private class Animal { var name: String? = "Rex"; init() {} }
    private final class Dog: Animal { let age = 3 }

    @Test("Properties of the app's own types are found, in filters as well")
    func properties() throws {
        #expect(try _PredicateFormat.test("name == 'Rex' AND age == 3", [])(Dog()))
        #if !canImport(ObjectiveC)
        #expect(([Dog(), Dog()] as NSArray).filtered(using: NSPredicate(format: "age > 3")).isEmpty)
        #endif
    }
}
