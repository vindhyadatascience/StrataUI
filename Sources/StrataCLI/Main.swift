import Foundation
import StrataCLICore

@main
struct StrataExecutable {
    static func main() {
        let cli = StrataCLI()
        let code = cli.run(arguments: Array(CommandLine.arguments.dropFirst()))
        Foundation.exit(code)
    }
}
