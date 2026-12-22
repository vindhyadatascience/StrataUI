import SwiftUI
import Combine
import Charts
import os
public struct V: View { @State var n = 0
  public var body: some View { Chart { BarMark(x: .value("a", 1), y: .value("b", n)) }.onAppear { Logger().info("x") } } }
let real: NSHostingView<V>.Type = NSHostingView<V>.self
