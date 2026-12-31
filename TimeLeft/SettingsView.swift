import ServiceManagement
import Sparkle
import SwiftUI

/// The panel's other side, opened with the gear.
struct SettingsView: View {
    @Binding var isOpen: Bool
    /// Unused below, but a new value redraws the view and so "Last checked".
    let now: Date
    let updater: SPUUpdater
    let checkForUpdates: () -> Void

    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    /// Why Launch at Login didn't turn on, or nil.
    @State private var loginProblem: String?
    /// Sparkle keeps its own settings in UserDefaults; these mirror them so
    /// the checkbox and picker redraw when changed. Defaults live in Info.plist.
    @State private var autoUpdate: Bool
    @State private var updateCheckDays: Int

    init(isOpen: Binding<Bool>, now: Date, updater: SPUUpdater, checkForUpdates: @escaping () -> Void) {
        _isOpen = isOpen
        self.now = now
        self.updater = updater
        self.checkForUpdates = checkForUpdates
        // The checkbox follows "checks" only: that's the setting that makes
        // network calls, so "off" really means no network.
        _autoUpdate = State(initialValue: updater.automaticallyChecksForUpdates)
        _updateCheckDays = State(initialValue: Self.checkDays(updater))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Button {
                    isOpen = false
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.callout.weight(.semibold))
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(CapsulePress())
                .accessibilityLabel("Back")
                Spacer()
                Text("Settings")
                    .font(.headline)
                Spacer()
                // Balances the back button so the title stays centred.
                Color.clear.frame(width: 24, height: 24)
            }

            Toggle("Launch at Login", isOn: Binding(
                get: { launchAtLogin },
                set: { toggleLaunchAtLogin($0) }
            ))
            .toggleStyle(.checkbox)

            if let loginProblem {
                Text(loginProblem)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Divider()

            Toggle("Auto-update", isOn: Binding(
                get: { autoUpdate },
                set: { setAutoUpdate($0) }
            ))
            .toggleStyle(.checkbox)

            HStack {
                Text("Check for updates")
                    .foregroundStyle(autoUpdate ? .primary : .secondary)
                Spacer(minLength: Pad.row)
                Picker("Check for updates", selection: Binding(
                    get: { updateCheckDays },
                    set: { setUpdateCheckDays($0) }
                )) {
                    Text("Daily").tag(1)
                    Text("Weekly").tag(7)
                    Text("Monthly").tag(30)
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .fixedSize()
                .disabled(!autoUpdate)
            }

            Button(action: checkForUpdates) {
                Label("Check for updates now", systemImage: "arrow.triangle.2.circlepath")
                    .frame(maxWidth: .infinity)
                    .greyCapsule()
            }
            .buttonStyle(CapsulePress())

            Text("Last checked: \(lastCheckedText)")
                .font(.caption)
                .foregroundStyle(.secondary)

            Divider()

            HStack {
                Text("Time Left v\(appVersion)")
                    .foregroundStyle(.secondary)
                Spacer()
                Link(destination: URL(string: "https://github.com/sabuz796/time-left")!) {
                    if let mark = Self.githubMark {
                        Image(nsImage: mark)
                            .resizable()
                            .frame(width: 16, height: 16)
                    } else {
                        Text("GitHub")
                    }
                }
                .foregroundStyle(.secondary)
                .accessibilityLabel("GitHub")
                .help("Open Time Left on GitHub")
            }
            .font(.caption)
        }
        .onChange(of: isOpen) { if $0 { sync() } }
    }

    /// Template image, so it takes the text colour in light and dark mode.
    private static let githubMark: NSImage? = {
        let image = Bundle.main.image(forResource: "github-mark")
        image?.isTemplate = true
        return image
    }()

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
    }

    /// Re-read on every redraw; `now` ticks at least once a minute.
    private var lastCheckedText: String {
        guard let date = updater.lastUpdateCheckDate else { return "Never" }
        return date.formatted(.relative(presentation: .named))
    }

    private static func checkDays(_ updater: SPUUpdater) -> Int {
        max(1, Int((updater.updateCheckInterval / 86_400).rounded()))
    }

    /// Sparkle's own update window and System Settings can change these behind
    /// our back, so re-read them each time settings open.
    private func sync() {
        launchAtLogin = SMAppService.mainApp.status == .enabled
        loginProblem = nil
        autoUpdate = updater.automaticallyChecksForUpdates
        updateCheckDays = Self.checkDays(updater)
    }

    /// Off = no checks at all, so the app makes no network calls.
    private func setAutoUpdate(_ enabled: Bool) {
        updater.automaticallyChecksForUpdates = enabled
        updater.automaticallyDownloadsUpdates = enabled
        autoUpdate = enabled
    }

    private func setUpdateCheckDays(_ days: Int) {
        updater.updateCheckInterval = Double(days) * 86_400
        updateCheckDays = days
    }

    private func toggleLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            loginProblem = nil
        } catch {
            NSLog("Launch at Login toggle failed: \(error.localizedDescription)")
            loginProblem = "Couldn't change this. Try again."
        }
        let status = SMAppService.mainApp.status
        launchAtLogin = status == .enabled
        if enabled && status == .requiresApproval {
            loginProblem = "Allow it in System Settings › Login Items."
        }
    }
}
