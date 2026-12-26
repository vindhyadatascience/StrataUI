#if os(Linux) && canImport(CGTK4Adwaita)
import CGTK4Adwaita
import Foundation
import Testing
@testable import TepCore
@testable import TepGTK

extension GTK4LiveBackendTests {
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
