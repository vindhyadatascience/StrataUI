#if os(Linux) && canImport(CGTK4Adwaita)
import CGTK4Adwaita
import Foundation
import Testing
@testable import TepCore
@testable import TepGTK

extension GTK4LiveBackendTests {
    @Test("A changing text begins where the old text lies and ends where the new one lies on Linux", arguments: ["opacity", "numericText"])
    func textChange(_ name: String) throws {
        guard GTK4AdwaitaBackend(enableLiveDisplay: true).isLiveDisplayActive else { return }
        let transition = name == "opacity" ? ContentTransition.opacity : .numericText()
        /// The left, top, right and bottom of what is clearly red.
        func ink(_ view: some View) throws -> [Int] {
            let shown = view.font(.system(size: 40)).foregroundStyle(Color(red: 1, green: 0, blue: 0)).frame(width: 240, height: 100).background(.white)
            let picture = try #require(_ViewPictures.draw?(AnyView(shown), .unspecified, 1))
            let bytes = [UInt8](picture.rgba), width = bytes.count / 400
            let places = stride(from: 0, to: bytes.count, by: 4).filter { bytes[$0 + 1] < 120 }.map { $0 / 4 }
            let across = places.map { $0 % width }, down = places.map { $0 / width }
            return [across.min(), down.min(), across.max(), down.max()].map { $0 ?? -1 }
        }
        func change(_ progress: Double, _ seconds: Double) -> some View {
            Text(verbatim: "14567").environment(\.textRenderer, _TextChange(
                old: [TextPiece(text: "1289", style: TextStyle())], transition: transition, progress: progress, seconds: seconds, isUp: true))
        }
        func isNear(_ a: [Int], _ b: [Int]) -> Bool { a[0] > 0 && zip(a, b).allSatisfy { abs($0 - $1) <= 2 } }
        let (old, new) = (try ink(Text(verbatim: "1289")), try ink(Text(verbatim: "14567")))
        let (start, end) = (try ink(change(0, 0)), try ink(change(1, 9)))
        #expect(isNear(start, old), "\(start), not \(old)")
        #expect(isNear(end, new), "\(end), not \(new)")
        #expect(old[2] < new[2] - 4, "they differ")
    }
}
#endif
