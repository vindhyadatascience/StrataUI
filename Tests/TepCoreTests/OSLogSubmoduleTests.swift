#if !canImport(Darwin)
import Testing
import os.log

@Test("import os.log finds the logging of TepUI")
func importsOSLog() {
    let log = OSLog(subsystem: "tests", category: "submodule")
    os_log("Loaded %{public}d of %d", log: log, type: .debug, 3, 4)
    os_log("Done")
    Logger(log).debug("Done")
}
#endif
