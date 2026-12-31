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

    @State private var launchAtLogin = false
    /// Why Launch at Login didn't turn on, or nil.
    @State private var loginProblem: String?
    /// Copies of Sparkle's own settings, so the controls redraw. sync() fills
    /// them in; the defaults live in Info.plist.
    @State private var autoUpdate = false
    @State private var updateCheckDays = 7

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
                    .foregroundStyle(.quiet)
            }

            Divider()

            Toggle("Auto-update", isOn: Binding(
                get: { autoUpdate },
                set: {
                    // Off = no checks at all, so the app makes no network calls.
                    updater.automaticallyChecksForUpdates = $0
                    updater.automaticallyDownloadsUpdates = $0
                    autoUpdate = $0
                }
            ))
            .toggleStyle(.checkbox)

            HStack {
                Text("Check for updates")
                    .foregroundStyle(autoUpdate ? .primary : .secondary)
                Spacer(minLength: Pad.row)
                Picker("Check for updates", selection: Binding(
                    get: { updateCheckDays },
                    set: {
                        updater.updateCheckInterval = Double($0) * 86_400
                        updateCheckDays = $0
                    }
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
                .foregroundStyle(.quiet)

            Divider()

            HStack {
                Text("Time Left v\(appVersion)")
                    .foregroundStyle(.quiet)
                Spacer()
                Link(destination: URL(string: "https://github.com/sabuz796/time-left")!) {
                    if let mark = Self.githubMark {
                        Image(nsImage: mark)
                            .resizable()
                            .frame(width: 16, height: 16)
                            .frame(width: 24, height: 24, alignment: .trailing) // easier to click
                            .contentShape(Rectangle())
                    } else {
                        Text("GitHub")
                    }
                }
                .foregroundStyle(.quiet)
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
        // Never "in 2 days" after a clock change, and in English like the rest of the app.
        return min(date, now).formatted(.relative(presentation: .named).locale(Locale(identifier: "en")))
    }

    /// Sparkle's own update window and System Settings can change these behind
    /// our back, so re-read them each time settings open.
    private func sync() {
        syncLogin()
        autoUpdate = updater.automaticallyChecksForUpdates
        // The nearest choice, so the menu is never blank whatever was saved.
        let days = updater.updateCheckInterval / 86_400
        updateCheckDays = days < 4 ? 1 : days < 18 ? 7 : 30
    }

    private func syncLogin() {
        let status = SMAppService.mainApp.status
        launchAtLogin = status == .enabled
        loginProblem = status == .requiresApproval ? "Allow it in System Settings › Login Items." : nil
    }

    private func toggleLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            syncLogin()
        } catch {
            NSLog("Launch at Login toggle failed: \(error.localizedDescription)")
            syncLogin()
            loginProblem = loginProblem ?? "Couldn't change this. Try again."
        }
    }
}
