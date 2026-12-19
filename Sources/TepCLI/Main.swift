import Foundation
import TepCLICore

@main
struct TepExecutable {
    static func main() {
        let cli = TepCLI()
        let code = cli.run(arguments: Array(CommandLine.arguments.dropFirst()))
        Foundation.exit(code)
    }
}
