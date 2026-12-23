import SwiftUI
import TepWebGPU
#if os(Linux)
import TepGTK
extension GPUPicture: TepGTKWidget { public var gtkWidget: UnsafeMutableRawPointer { widget } }
#endif

/// A view that a `GPURenderer` draws.
struct GPUView: View {
    var speed = 1.0
    @State private var stage: GPUStage

    init(speed: Double = 1, _ make: @escaping GPUStage.Make) {
        self.speed = speed
        _stage = State(wrappedValue: GPUStage(make))
    }

    var body: some View { Host(stage: stage, speed: speed) }

    private struct Host: TepNativeViewRepresentable {
        let stage: GPUStage
        let speed: Double
        var nativeViewTypeName: String { "GPUView" }
        var nativeViewData: [String: String] { ["stage": "\(stage.id)"] }

        func makeNativeView(context: TepNativeViewContext<Void>) -> AnyObject {
            #if os(Linux)
            return GPUPicture(stage)
            #else
            return stage
            #endif
        }

        func updateNativeView(_ view: AnyObject, context: TepNativeViewContext<Void>) { stage.speed = speed }
    }
}
