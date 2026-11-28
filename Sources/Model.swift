import SwiftUI
import ServiceManagement

enum DisplayMode: String, CaseIterable {
    case iconOnly, iconAndNumber, numberOnly
    var label: String {
        switch self {
        case .iconOnly: return "Icon only (compact)"
        case .iconAndNumber: return "Icon and number"
        case .numberOnly: return "Number only"
        }
    }
}

final class Model: ObservableObject {
    @Published var gain = Gain()
    @Published var status: RTKStatus = .checking
    enum Problem { case unsupported, failed }
    @Published var problem: Problem?
    @Published var history: [Int] = []
    @Published var interval: Double = UserDefaults.standard.object(forKey: "interval") as? Double ?? 5 {
        didSet { UserDefaults.standard.set(interval, forKey: "interval"); restart() }
    }
    @Published var loginStatus: SMAppService.Status = SMAppService.mainApp.status
    @Published var loginError: String?
    @Published var pinned = false
    @Published var displayMode: DisplayMode = DisplayMode(rawValue: UserDefaults.standard.string(forKey: "displayMode") ?? "") ?? .iconAndNumber {
        didSet { UserDefaults.standard.set(displayMode.rawValue, forKey: "displayMode") }
    }

    var onUpdate: ((Gain) -> Void)?
    private var timer: Timer?
    private var rtkPath: String? {
        if case .installed(let p, _) = status { return p }
        return nil
    }

    init() { recheck() }

    func recheck() {
        status = .checking
        DispatchQueue.global(qos: .userInitiated).async {
            let s = RTK.check()
            DispatchQueue.main.async { self.status = s; self.restart() }
        }
    }

    func restart() {
        timer?.invalidate(); timer = nil
        guard rtkPath != nil else { return }
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in self?.refresh() }
    }

    func refresh() {
        guard let path = rtkPath else { return }
        DispatchQueue.global(qos: .utility).async {
            let result = RTK.gain(path: path)
            DispatchQueue.main.async {
                let g: Gain
                switch result {
                case .unsupported: self.problem = .unsupported; return
                case .failed: self.problem = .failed; return
                case .ok(let v): g = v
                }
                self.problem = nil; self.gain = g
                self.history.append(g.saved); if self.history.count > 40 { self.history.removeFirst() }
                self.onUpdate?(g)
            }
        }
    }

    // MARK: Login item
    var startsAtLogin: Bool { loginStatus == .enabled }

    func setStartAtLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            loginError = nil
        } catch { loginError = error.localizedDescription }
        loginStatus = SMAppService.mainApp.status
    }
    func refreshLoginStatus() { loginStatus = SMAppService.mainApp.status }
}

func fmt(_ n: Int) -> String {
    let d = Double(n)
    if d >= 1e6 { return String(format: "%.2fM", d / 1e6) }
    if d >= 1e4 { return String(format: "%.1fK", d / 1e3) }
    return NumberFormatter.localizedString(from: NSNumber(value: n), number: .decimal)
}

/// Short form for the menu bar: 482, 4.1K, 41K, 412K, 1.2M, 3.4B.
func fmtCompact(_ n: Int) -> String {
    func trim(_ v: Double, _ suffix: String) -> String {
        let s = v < 100 ? String(format: "%.1f", v) : String(format: "%.0f", v)
        return (s.hasSuffix(".0") ? String(s.dropLast(2)) : s) + suffix
    }
    let d = Double(n)
    switch abs(d) {
    case ..<1_000: return String(n)
    case ..<999_950: return trim(d / 1_000, "K")
    case ..<999_950_000: return trim(d / 1_000_000, "M")
    default: return trim(d / 1_000_000_000, "B")
    }
}
