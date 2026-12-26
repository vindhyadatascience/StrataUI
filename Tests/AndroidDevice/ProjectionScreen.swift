import SwiftUI

/// Views drawn through matrices that no turning and scaling makes.
struct ProjectionScreen: View {
    private var far: ProjectionTransform {
        var result = ProjectionTransform()
        result.m13 = 0.01
        return result
    }

    var body: some View {
        VStack(spacing: 30) {
            Text("projections")
            Color(red: 1, green: 0, blue: 0).frame(width: 100, height: 100)
                .transformEffect(CGAffineTransform(a: 1, b: 0, c: 1, d: 1, tx: 0, ty: 0))
                .frame(width: 200, height: 100, alignment: .leading).background(Color.white).named("sheared")
            Color(red: 0, green: 0, blue: 1).frame(width: 100, height: 100).projectionEffect(far)
                .frame(width: 200, height: 100, alignment: .leading).background(Color.white).named("far")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color.white)
    }
}
