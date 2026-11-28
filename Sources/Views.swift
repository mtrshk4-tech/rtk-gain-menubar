import SwiftUI
import ServiceManagement

struct Spark: View {
    let values: [Int]
    var body: some View {
        GeometryReader { geo in
            let lo = Double(values.min() ?? 0), hi = Double(values.max() ?? 1)
            let span = max(hi - lo, 1)
            Path { p in
                for (idx, v) in values.enumerated() {
                    let x = geo.size.width * CGFloat(idx) / CGFloat(max(values.count - 1, 1))
                    let y = geo.size.height * (1 - CGFloat((Double(v) - lo) / span))
                    idx == 0 ? p.move(to: CGPoint(x: x, y: y)) : p.addLine(to: CGPoint(x: x, y: y))
                }
            }.stroke(Color.green, lineWidth: 1.5)
        }
    }
}

struct PopoverView: View {
    @ObservedObject var m: Model
    @ObservedObject var u: Updater
    var openSettings: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("RTK GAIN").font(.system(size: 10, weight: .semibold)).foregroundStyle(.secondary)
                Spacer()
                Circle().fill(dot).frame(width: 6, height: 6)
                Button { m.pinned.toggle() } label: { Image(systemName: m.pinned ? "pin.fill" : "pin") }
                    .buttonStyle(.plain).focusable(false).help("Keep open (e.g. for screenshots)")
                Button(action: openSettings) { Image(systemName: "gearshape") }.buttonStyle(.plain).focusable(false)
            }
            if case .available(let v, let url) = u.state {
                Button { NSWorkspace.shared.open(url) } label: {
                    Label("Update \(v) available", systemImage: "arrow.down.circle.fill").font(.system(size: 11))
                }.buttonStyle(.plain).focusable(false).foregroundStyle(.green)
            }
            switch m.status {
            case .missing:
                Label("rtk not found", systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
                Text("Install rtk, then open Settings and press Re-check.")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
            case .checking:
                ProgressView().controlSize(.small)
            case .installed where m.problem == .unsupported:
                Label("rtk version not supported", systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange).font(.system(size: 12, weight: .semibold))
                Text("This rtk doesn't provide `rtk gain -f json` in the format this app expects. Please update rtk and RTK Gain Menubar.")
                    .font(.system(size: 11)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            case .installed where m.problem == .failed:
                Label("Can't read rtk stats", systemImage: "exclamationmark.circle.fill")
                    .foregroundStyle(.red).font(.system(size: 12, weight: .semibold))
                Text("`rtk gain` failed. It will retry automatically.")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
            case .installed:
                Text(fmt(m.gain.saved)).font(.system(size: 34, weight: .bold, design: .rounded)).monospacedDigit()
                Text("tokens saved · \(String(format: "%.1f", m.gain.pct))%")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
                ProgressView(value: min(m.gain.pct / 100, 1)).tint(.green)
                Spark(values: m.history).frame(height: 24)
                HStack {
                    Text("\(fmt(m.gain.commands)) cmds"); Spacer()
                    Text("\(fmt(m.gain.input))→\(fmt(m.gain.output))")
                }.font(.system(size: 10)).foregroundStyle(.secondary).monospacedDigit()
            }
        }
        .padding(14).frame(width: 200)
    }

    var dot: Color {
        switch m.status {
        case .installed: return m.problem == nil ? .green : (m.problem == .unsupported ? .orange : .red)
        case .missing: return .orange
        case .checking: return .gray
        }
    }
}

struct SettingsView: View {
    @ObservedObject var m: Model
    @ObservedObject var u: Updater

    enum Tab: String, CaseIterable { case general = "General", rtk = "rtk", about = "About" }
    @State private var tab: Tab = .general

    var body: some View {
        VStack(spacing: 0) {
            Picker("", selection: $tab) {
                ForEach(Tab.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented).labelsHidden().fixedSize()
            .padding(.top, 12)
            Group {
                switch tab {
                case .general: general
                case .rtk: rtkTab
                case .about: about
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(width: 440)
        .onAppear { m.refreshLoginStatus() }
    }

    var general: some View {
        Form {
            Toggle("Start at login", isOn: Binding(get: { m.startsAtLogin }, set: { m.setStartAtLogin($0) }))
            if m.loginStatus == .requiresApproval {
                HStack {
                    Text("Needs approval in System Settings.").font(.caption).foregroundStyle(.orange)
                    Button("Open Login Items") { SMAppService.openSystemSettingsLoginItems() }
                }
            }
            if let e = m.loginError { Text(e).font(.caption).foregroundStyle(.red) }
            Picker("Menu bar shows", selection: $m.displayMode) {
                ForEach(DisplayMode.allCases, id: \.self) { Text($0.label).tag($0) }
            }
            Picker("Refresh every", selection: $m.interval) {
                Text("1 second").tag(1.0); Text("5 seconds").tag(5.0)
                Text("30 seconds").tag(30.0); Text("1 minute").tag(60.0)
            }
            Toggle("Check for updates automatically", isOn: $u.autoCheck)
        }
        .formStyle(.grouped)
    }

    var rtkTab: some View {
        Form {
            switch m.status {
            case .checking: HStack { ProgressView().controlSize(.small); Text("Checking…") }
            case .installed(let path, let version):
                if m.problem == .unsupported {
                    Label("\(version) is not supported", systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                    Text("This rtk doesn't support `rtk gain -f json` in the expected format. Update rtk and RTK Gain Menubar (About tab).")
                        .font(.caption).foregroundStyle(.secondary)
                } else {
                    Label(version, systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                }
                LabeledContent("Path") { Text(path).foregroundStyle(.secondary).textSelection(.enabled) }
            case .missing:
                Label("rtk is not installed", systemImage: "xmark.circle.fill").foregroundStyle(.red)
                Text("Looked in Homebrew, ~/.cargo/bin, ~/.local/bin and your shell PATH.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Button("Re-check") { m.recheck() }
        }
        .formStyle(.grouped)
    }

    var about: some View {
        Form {
            LabeledContent("Version", value: appVersion)
            switch u.state {
            case .available(let v, let url):
                HStack {
                    Label("Version \(v) is available", systemImage: "arrow.down.circle.fill").foregroundStyle(.green)
                    Spacer()
                    Button("Download") { NSWorkspace.shared.open(url) }
                }
            case .upToDate: Label("You're up to date", systemImage: "checkmark.circle").foregroundStyle(.secondary)
            case .checking: HStack { ProgressView().controlSize(.small); Text("Checking…") }
            case .failed: Label("Couldn't check for updates", systemImage: "wifi.exclamationmark").foregroundStyle(.orange)
            case .idle: EmptyView()
            }
            Button("Check for Updates") { u.check() }.disabled(u.state == .checking)
        }
        .formStyle(.grouped)
    }
}

let appVersion: String = {
    let v = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
    return v
}()
