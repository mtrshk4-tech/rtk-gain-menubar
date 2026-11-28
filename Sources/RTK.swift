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

    /// Runs a command with a timeout. Returns nil if it can't launch or times out.
    static func exec(_ path: String, _ args: [String], timeout: TimeInterval = 10) -> (code: Int32, data: Data)? {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: path)
        p.arguments = args
        let out = Pipe(); p.standardOutput = out; p.standardError = Pipe()
        guard (try? p.run()) != nil else { return nil }
        var timedOut = false
        let kill = DispatchWorkItem { timedOut = true; p.terminate() }
        DispatchQueue.global().asyncAfter(deadline: .now() + timeout, execute: kill)
        let data = out.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        kill.cancel()
        return timedOut ? nil : (p.terminationStatus, data)
    }

    static func run(_ path: String, _ args: [String]) -> Data? {
        guard let r = exec(path, args), r.code == 0 else { return nil }
        return r.data
    }

    /// GUI apps get a minimal PATH, so also ask a login shell where rtk lives.
    static func locate() -> String? {
        // Test hook: RTKGAIN_RTK_PATH=/path/to/fake-rtk
        if let o = ProcessInfo.processInfo.environment["RTKGAIN_RTK_PATH"], FileManager.default.isExecutableFile(atPath: o) { return o }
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

    enum GainResult { case ok(Gain), unsupported, failed }

    /// `unsupported` = rtk ran but doesn't understand `gain -f json` (unknown flag, changed/removed JSON shape).
    /// `failed` = couldn't run it at all, or a transient error.
    static func gain(path: String) -> GainResult {
        guard let r = exec(path, ["gain", "-f", "json"]) else { return .failed }
        if r.code == 2 { return .unsupported }          // clap: unknown flag / bad usage
        if r.code != 0 { return .failed }
        guard let j = try? JSONSerialization.jsonObject(with: r.data) as? [String: Any],
              let s = j["summary"] as? [String: Any],
              let saved = (s["total_saved"] as? NSNumber)?.intValue else { return .unsupported }
        func i(_ k: String) -> Int { (s[k] as? NSNumber)?.intValue ?? 0 }
        return .ok(Gain(commands: i("total_commands"), input: i("total_input"), output: i("total_output"),
                        saved: saved, pct: (s["avg_savings_pct"] as? NSNumber)?.doubleValue ?? 0))
    }
}
