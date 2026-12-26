#if os(Linux) && canImport(CGTK4Adwaita)
import CGTK4Adwaita
import Foundation
import Testing
@testable import TepCore
@testable import TepGTK

extension GTK4LiveBackendTests {
    @Test("Text is where its frame's alignment says, also from top to bottom")
    func textInHigherFrames() throws {
        guard GTK4AdwaitaBackend(enableLiveDisplay: true).isLiveDisplayActive else { return }
        /// The first and last of 90 lines with something on them.
        func inked(_ view: some View) throws -> ClosedRange<Int> {
            let picture = try #require(_ViewPictures.draw?(AnyView(view.frame(width: 100, height: 90)), .unspecified, 1))
            let lines = (0..<picture.height).filter { y in (0..<picture.width).contains { picture.rgba[(y * picture.width + $0) * 4 + 3] > 100 } }
            return try #require(lines.first)...(try #require(lines.last))
        }
        let text = Text("Hhg")
        #expect(try inked(text.frame(height: 90, alignment: .top)).upperBound < 25)
        #expect(try inked(text.frame(height: 90, alignment: .bottomLeading)).lowerBound > 65)
        #expect(try inked(text.frame(minHeight: 90, alignment: .bottom)).lowerBound > 65)
        #expect(try inked(text.frame(maxHeight: .infinity, alignment: .bottom)).lowerBound > 65)
        let middle = try inked(text.frame(height: 90))
        #expect(middle.lowerBound > 25 && middle.upperBound < 65)
    }

    @Test("A color behind a view keeps to it in a larger frame, and fills it where the view does")
    func colorsInFrames() throws {
        guard GTK4AdwaitaBackend(enableLiveDisplay: true).isLiveDisplayActive else { return }
        let red = Color(red: 1, green: 0, blue: 0)
        func reds(_ view: some View, _ points: [(Int, Int)]) throws -> [Bool] {
            let picture = try #require(_ViewPictures.draw?(AnyView(view.frame(width: 200, height: 80)), .unspecified, 1))
            #expect(picture.width == 200 && picture.height == 80)
            return points.map { x, y in
                let pixel = (y * picture.width + x) * 4
                return picture.rgba[pixel] > 200 && picture.rgba[pixel + 3] > 200
            }
        }
        #expect(try reds(Color.clear.frame(height: 40).background(red), [(5, 40), (195, 40), (100, 5), (100, 75)]) == [true, true, false, false])
        #expect(try reds(Color.clear.frame(width: 100, height: 40).background(red), [(60, 40), (140, 40), (5, 40), (100, 5)]) == [true, true, false, false])
        #expect(try reds(VStack { Text(" ") }.background(red), [(100, 40), (5, 40), (100, 5)]) == [true, false, false])
        #expect(try reds(HStack { Text(" "); Spacer() }.background(red), [(195, 40), (100, 5)]) == [true, false])
        #expect(try reds(red.onGeometryChange(for: CGSize.self) { $0.size } action: { _ in }, [(5, 5), (195, 75)]) == [true, true])
    }
}
#endif
