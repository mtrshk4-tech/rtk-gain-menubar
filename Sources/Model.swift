import SwiftUI
import ServiceManagement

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
