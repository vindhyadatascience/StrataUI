#if os(Linux) && canImport(CGTK4Adwaita)
import CGTK4Adwaita
import Foundation
import Testing
@testable import TepCore
@testable import TepGTK

extension GTK4LiveBackendTests {
    @Test("A sheared view leans, and one in perspective has a matrix of four by four")
    func liveShear() throws {
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let view = Color(red: 1, green: 0, blue: 0).frame(width: 40, height: 40)
            .transformEffect(CGAffineTransform(a: 1, b: 0, c: 1, d: 1, tx: 0, ty: 0))
            .background(Color.clear).frame(width: 80, height: 40, alignment: .leading)
        var picture = try #require(_ViewPictures.draw?(AnyView(view), .unspecified, 1))
        func isRed(_ x: Int, _ y: Int) -> Bool {
            let at = (y * picture.width + x) * 4
            return picture.rgba[at] > 200 && picture.rgba[at + 1] < 50 && picture.rgba[at + 3] > 200
        }
        #expect(isRed(6, 2) && !isRed(6, 34) && isRed(70, 38) && !isRed(70, 4))

        let turned = CGAffineTransform(a: 0, b: 2, c: -1, d: 1, tx: 40, ty: 0)
        // (x, y) comes to (40 - y, 2x + y): a sheared view that is turned, stretched and moved.
        let other = Color(red: 1, green: 0, blue: 0).frame(width: 40, height: 40).transformEffect(turned)
            .background(Color.clear).frame(width: 40, height: 120, alignment: .top)
        picture = try #require(_ViewPictures.draw?(AnyView(other), .unspecified, 1))
        #expect(isRed(37, 6) && !isRed(4, 6) && isRed(20, 60) && isRed(4, 112) && !isRed(37, 100))

        var far = ProjectionTransform()
        far.m13 = 0.01
        var properties = WidgetProperties()
        properties.projection = far
        properties.transformAnchor = .topLeading
        let old = GTK4StyleRenderer.drawsInSpace
        defer { GTK4StyleRenderer.drawsInSpace = old }
        func css() -> String { GTK4StyleRenderer.cssRules(for: properties, handle: WidgetHandle(rawValue: 1), kind: .group) }
        GTK4StyleRenderer.drawsInSpace = true
        #expect(css().contains("matrix3d(1.00000000, 0.00000000, 0, 0.01000000"), "\(css())")
        GTK4StyleRenderer.drawsInSpace = false
        #expect(!css().contains("matrix3d"))
        // Seen from the side, as wide as it looks.
        let side = Color(red: 1, green: 0, blue: 0).frame(width: 40, height: 40).rotation3DEffect(.degrees(60), axis: (0, 1, 0))
        picture = try #require(_ViewPictures.draw?(AnyView(side), .unspecified, 1))
        #expect(isRed(20, 20) && isRed(12, 20) && !isRed(6, 20) && !isRed(34, 20))
    }
}
#endif
