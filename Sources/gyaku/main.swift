import Foundation
import GyakuCore

let version = "0.1.0"

func printUsage() {
    print("""
    usage: gyaku [--config PATH] [--check-config] [--version]

    Reverses the scrolling direction of mouse wheels, and of trackpads if you
    ask. Run it as a launchd user agent.
    The default config is ~/.config/gyaku/config.json.
    """)
}

var args = Array(CommandLine.arguments.dropFirst())
var configPath = FileManager.default.homeDirectoryForCurrentUser
    .appendingPathComponent(".config/gyaku/config.json").path
var checkOnly = false

while let arg = args.first {
    args.removeFirst()
    switch arg {
    case "--version":
        print("gyaku \(version)")
        exit(0)
    case "--help", "-h":
        printUsage()
        exit(0)
    case "--check-config":
        checkOnly = true
    case "--config":
        guard let path = args.first else { printUsage(); exit(64) }
        args.removeFirst()
        configPath = path
    default:
        printUsage()
        exit(64)
    }
}

func loadConfig(_ path: String) -> Config {
    guard let data = FileManager.default.contents(atPath: path) else {
        logMessage("no config at \(path), using the defaults")
        return Config()
    }
    do {
        return try Config.decode(data)
    } catch {
        logMessage("invalid config at \(path): \(error)")
        exit(78)
    }
}

func logMessage(_ message: String) {
    FileHandle.standardError.write(Data("gyaku: \(message)\n".utf8))
}

let config = loadConfig(configPath)
if checkOnly {
    print("config OK")
    exit(0)
}

#if canImport(AppKit)
GyakuApp(config: config).run()
#else
logMessage("the event tap needs macOS")
exit(69)
#endif
