import Foundation

struct Gain { var commands = 0, input = 0, output = 0, saved = 0; var pct = 0.0 }

enum RTKStatus: Equatable {
    case checking
    case installed(path: String, version: String)
    case missing
}

enum RTK {
    static let candidates = ["/opt/homebrew/bin/rtk", "/usr/local/bin/rtk",
                             NSHomeDirectory() + "/.cargo/bin/rtk", NSHomeDirectory() + "/.local/bin/rtk"]

    static func run(_ path: String, _ args: [String]) -> Data? {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: path)
        p.arguments = args
        let out = Pipe(); p.standardOutput = out; p.standardError = Pipe()
        guard (try? p.run()) != nil else { return nil }
        let data = out.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        return p.terminationStatus == 0 ? data : nil
    }

    /// GUI apps get a minimal PATH, so also ask a login shell where rtk lives.
    static func locate() -> String? {
        if let c = candidates.first(where: { FileManager.default.isExecutableFile(atPath: $0) }) { return c }
        guard let d = run("/bin/zsh", ["-lc", "command -v rtk"]),
              let s = String(data: d, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines),
              s.hasPrefix("/"), FileManager.default.isExecutableFile(atPath: s) else { return nil }
        return s
    }

    static func check() -> RTKStatus {
        guard let path = locate() else { return .missing }
        let v = run(path, ["--version"]).flatMap { String(data: $0, encoding: .utf8) }?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? "unknown version"
        return .installed(path: path, version: v)
    }

    static func gain(path: String) -> Gain? {
        guard let data = run(path, ["gain", "-f", "json"]),
              let j = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let s = j["summary"] as? [String: Any] else { return nil }
        func i(_ k: String) -> Int { (s[k] as? NSNumber)?.intValue ?? 0 }
        return Gain(commands: i("total_commands"), input: i("total_input"), output: i("total_output"),
                    saved: i("total_saved"), pct: (s["avg_savings_pct"] as? NSNumber)?.doubleValue ?? 0)
    }
}
