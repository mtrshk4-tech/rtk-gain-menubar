import SwiftUI

/// Checks GitHub Releases for a newer version. It only reports; the user downloads manually.
final class Updater: ObservableObject {
    enum State: Equatable {
        case idle
        case checking
        case upToDate
        case available(version: String, url: URL)
        case failed
    }

    static let latestURL = URL(string: "https://api.github.com/repos/mtrshk4-tech/rtk-gain-menubar/releases/latest")!

    @Published var state: State = .idle
    @Published var autoCheck: Bool = UserDefaults.standard.object(forKey: "autoCheckUpdates") as? Bool ?? true {
        didSet { UserDefaults.standard.set(autoCheck, forKey: "autoCheckUpdates"); schedule() }
    }
    private var timer: Timer?

    init() { schedule() }

    /// Checks at launch and then once a day while auto-check is on.
    func schedule() {
        timer?.invalidate(); timer = nil
        guard autoCheck else { return }
        check()
        timer = Timer.scheduledTimer(withTimeInterval: 24 * 3600, repeats: true) { [weak self] _ in self?.check() }
    }

    func check() {
        state = .checking
        var req = URLRequest(url: Self.latestURL, timeoutInterval: 15)
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        req.setValue("RTKGainMenubar/\(appVersion)", forHTTPHeaderField: "User-Agent")
        URLSession.shared.dataTask(with: req) { data, resp, _ in
            var result: State = .failed
            if (resp as? HTTPURLResponse)?.statusCode == 200, let data,
               let j = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let tag = j["tag_name"] as? String,
               let page = (j["html_url"] as? String).flatMap(URL.init(string:)) {
                let latest = tag.hasPrefix("v") ? String(tag.dropFirst()) : tag
                result = Self.isNewer(latest, than: appVersion) ? .available(version: latest, url: page) : .upToDate
            }
            DispatchQueue.main.async { self.state = result }
        }.resume()
    }

    static func isNewer(_ a: String, than b: String) -> Bool {
        let pa = a.split(separator: ".").map { Int($0) ?? 0 }, pb = b.split(separator: ".").map { Int($0) ?? 0 }
        for i in 0..<max(pa.count, pb.count) {
            let x = i < pa.count ? pa[i] : 0, y = i < pb.count ? pb[i] : 0
            if x != y { return x > y }
        }
        return false
    }
}
