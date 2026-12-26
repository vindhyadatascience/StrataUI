import Foundation
import Testing
@testable import TepCore

@Suite("Margins of a container")
struct ContentMarginGuideTests {
    @Test("What a view is away from the edge counts")
    func margins() {
        let window = CGSize(width: 400, height: 800), guide = ContentMarginGuide.container
        #expect(guide.margins(at: CGRect(x: 0, y: 0, width: 400, height: 20), in: window, edges: .all) == EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 16))
        #expect(guide.margins(at: CGRect(x: 10, y: 0, width: 360, height: 20), in: window, edges: .all) == EdgeInsets(top: 0, leading: 6, bottom: 0, trailing: 0))
        #expect(guide.margins(at: CGRect(x: 0, y: 0, width: 400, height: 20), in: window, edges: .trailing) == EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 16))
    }
}
