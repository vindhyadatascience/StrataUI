#if os(Linux) && canImport(CGTK4Adwaita)
import CGTK4Adwaita
import Foundation
import Testing
@testable import TepCore
@testable import TepGTK

extension GTK4LiveBackendTests {
    @Test("Active symbol effects scale and hide a symbol on Linux")
    func symbolEffects() throws {
        guard GTK4AdwaitaBackend(enableLiveDisplay: true).isLiveDisplayActive else { return }
        /// How many pixels are red.
        func red(_ view: some View) throws -> Int {
            let shown = view.font(.system(size: 60)).foregroundStyle(Color(red: 1, green: 0, blue: 0)).frame(width: 120, height: 120).background(.white)
            let picture = try #require(_ViewPictures.draw?(AnyView(shown), .unspecified, 1))
            let bytes = [UInt8](picture.rgba)
            return stride(from: 0, to: bytes.count, by: 4).count { bytes[$0] > 200 && bytes[$0 + 1] < 80 }
        }
        let star = Image(systemName: "star.fill")
        let plain = try red(star)
        #expect(plain > 300)
        let larger = Double(try red(star.symbolEffect(.scale.up))) / Double(plain)
        #expect(larger > 1.4 && larger < 1.8, "1.26 times as wide and high, not \(larger)")
        #expect(try red(star.symbolEffect(.disappear)) == 0)
    }
}
#endif
