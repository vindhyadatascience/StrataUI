import SwiftUI
import TepWebGPU

public struct ContentView: View {
    @State private var speed = 1.0
    @State private var turns = true

    public init() {}

    public var body: some View {
        VStack(spacing: 16) {
            Text("WebGPU in TepUI").font(.title2).bold()
            GPUView(speed: turns ? speed : 0) { try TriangleRenderer(gpu: $0, format: $1) }
                .frame(width: 300, height: 300)
            Toggle("Turn", isOn: $turns)
            Slider(value: $speed, in: 0...4)
            Text("Speed \(speed, specifier: "%.1f")")
        }
        .padding()
    }
}
