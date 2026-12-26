#if os(Linux) && canImport(CGTK4Adwaita)
import CGTK4Adwaita
import Foundation
import Testing
@testable import TepCore
@testable import TepGTK

extension GTK4LiveBackendTests {
    @Test("An image that the app draws has its size and can fill another one")
    func drawnImages() throws {
        guard GTK4AdwaitaBackend(enableLiveDisplay: true).isLiveDisplayActive else { return }
        let bar = Image(size: CGSize(width: 40, height: 20)) { context in
            context.fill(Path(CGRect(x: 0, y: 0, width: 60, height: 10)), with: .color(Color(red: 1, green: 0, blue: 0)))
        }
        func reds(_ view: some View, _ points: [(Int, Int)]) throws -> [Bool] {
            let picture = try #require(_ViewPictures.draw?(AnyView(view.frame(width: 80, height: 80)), .unspecified, 1))
            #expect(picture.width == 80 && picture.height == 80)
            return points.map { x, y in
                let pixel = (y * picture.width + x) * 4
                return picture.rgba[pixel] > 200 && picture.rgba[pixel + 3] > 200
            }
        }
        #expect(try reds(bar, [(22, 32), (58, 38), (64, 34), (40, 45)]) == [true, true, false, false])
        #expect(try reds(bar.resizable(), [(2, 2), (77, 37), (40, 45)]) == [true, true, false])
        #expect(try reds(bar.resizable().scaledToFit(), [(2, 22), (77, 37), (40, 15), (40, 45)]) == [true, true, false, false])
        #expect(try reds(Canvas { context, _ in context.draw(bar, at: CGPoint(x: 40, y: 40)) }, [(22, 32), (58, 38), (64, 34), (40, 45)]) == [true, true, false, false])
    }
}
#endif
