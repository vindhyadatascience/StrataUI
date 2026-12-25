import Stock
import SwiftUI
import Weather

public struct BarnView: View {
    @StateObject private var shelf = Shelf()

    public init() {}

    public var body: some View {
        Label("\(stock.count) kinds, \(forecast(for: "farm"))", systemImage: "house").onTapGesture { shelf.count += 1 }
    }
}
