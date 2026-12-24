import SwiftUI
import TepWebGPU

public struct ContentView: View {
    @State private var speed = 1.0
    @State private var turns = true
    @State private var problem: String?

    public init() {}

    public var body: some View {
        VStack(spacing: 16) {
            Text("WebGPU in TepUI").font(.title2).bold()
            GPUView(TriangleRenderer.self, scene: speed, isPaused: !turns) { problem = "\($0)" }
                .frame(width: 300, height: 300)
            if let problem { Text(problem).foregroundStyle(.red) }
            Toggle("Turn", isOn: $turns)
            Slider(value: $speed, in: 0...4)
            Text("Speed \(speed, specifier: "%.1f")")
        }
        .padding()
    }
}
