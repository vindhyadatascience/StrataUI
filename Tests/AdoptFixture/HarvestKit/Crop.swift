import Foundation

public struct Crop: Identifiable, Sendable {
    public let id = UUID()
    public var name: String
    public var tons: Int

    public init(name: String, tons: Int) { (self.name, self.tons) = (name, tons) }
}
