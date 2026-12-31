import AppKit
import SwiftUI
import ServiceManagement
import Sparkle
import UserNotifications

extension Scope {
    /// Ring and bar colors. One hex per scope per appearance: the light-mode set
    /// is at least 3:1 on white, the dark set is lifted so the bars don't sink
    /// into a dark panel. No derived/interpolated values: these are the palette.
    var color: Color {
        switch self {
        case .day: adaptive(light: 0x5296D3, dark: 0x7BB8E8)
        case .week: adaptive(light: 0x9B7EBD, dark: 0xB39DDB)
        case .month: adaptive(light: 0x46A268, dark: 0x8FD4A8)
        case .year: adaptive(light: 0xE0675A, dark: 0xFFB3A1)
        case .timer: adaptive(light: 0xCD7F10, dark: 0xF7C56B)
        }
    }

    /// An NSColor that re-resolves against the current appearance, so the
    /// ring re-tints on the fly when the user switches system theme.
    private func adaptive(light: Int, dark: Int) -> Color {
        func rgb(_ hex: Int) -> NSColor {
            NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
                    green: CGFloat((hex >> 8) & 0xFF) / 255,
                    blue: CGFloat(hex & 0xFF) / 255,
                    alpha: 1)
        }
        return Color(NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
                ? rgb(dark)
                : rgb(light)
        })
    }
}

/// Press, hover and disabled states for the panel's custom capsule buttons.
/// `.plain` drops them entirely; the system styles bring a bezel that
/// double-stacks on our capsule fills. No focus ring (see .focusable()).
private struct CapsulePress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        Face(configuration: configuration)
    }

    private struct Face: View {
        let configuration: Configuration
        @Environment(\.isEnabled) private var isEnabled
        @State private var hovering = false

        var body: some View {
            configuration.label
                .opacity(!isEnabled ? 0.4 : configuration.isPressed ? 0.55 : hovering ? 0.8 : 1)
                .onHover { hovering = $0 }
        }
    }
}

/// Shows the "Time's up" banner even while the panel is open: without this,
/// macOS keeps notifications quiet for the app you are using.
private final class NotificationPresenter: NSObject, UNUserNotificationCenterDelegate {
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }
}

/// Tells the panel that an update is waiting. Sparkle installs on quit, which a
/// menu bar app may not do for weeks, and its own window opens behind others.
private final class UpdateReminder: NSObject, ObservableObject, SPUUpdaterDelegate, SPUStandardUserDriverDelegate {
    @Published var waiting = false
    /// Set once an update is downloaded: installs it and reopens the app.
    private(set) var installNow: (() -> Void)?

    func updater(_ updater: SPUUpdater, willInstallUpdateOnQuit item: SUAppcastItem,
                 immediateInstallationBlock immediateInstallHandler: @escaping () -> Void) -> Bool {
        installNow = immediateInstallHandler
        waiting = true
        return true
    }

    var supportsGentleScheduledUpdateReminders: Bool { true }

    func standardUserDriverWillHandleShowingUpdate(_ handleShowingUpdate: Bool, forUpdate update: SUAppcastItem,
                                                   state: SPUUserUpdateState) {
        if !state.userInitiated { waiting = true }
    }

    func standardUserDriverWillFinishUpdateSession() {
        waiting = installNow != nil
    }
}

@main
struct YearPassingApp: App {
    @State private var progress = calculateProgress()
    @AppStorage("selectedScope") private var selectedScopeRaw = Scope.year.rawValue
    @AppStorage("timerDurationMinutes") private var timerDurationMinutes = 5
    @AppStorage("timerStartedMinutes") private var timerStartedMinutes = 0
    @AppStorage("timerEndDate") private var timerEndDateRaw = 0.0      // 0 = no timer
    @State private var now = Date()
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    /// Why Launch at Login didn't turn on, or nil.
    @State private var loginProblem: String?
    /// Kept alive for the app's lifetime: it owns the updater and Sparkle's
    /// update windows ("Check for updates now" goes through it).
    private let updaterController: SPUStandardUpdaterController
    private var updater: SPUUpdater { updaterController.updater }
    @StateObject private var updateReminder: UpdateReminder
    private let notificationPresenter = NotificationPresenter()
    /// Sparkle keeps its own settings in UserDefaults; these mirror them so
    /// the checkbox and picker redraw when changed. Defaults live in Info.plist.
    @State private var autoUpdate: Bool
    @State private var updateCheckDays: Int
    @State private var bounceUp = false
    @State private var notificationsAllowed = true
    /// The gear flips the panel to settings and back.
    @State private var showSettings = false

    init() {
        let reminder = UpdateReminder()
        _updateReminder = StateObject(wrappedValue: reminder)
        updaterController = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: reminder, userDriverDelegate: reminder)
        UNUserNotificationCenter.current().delegate = notificationPresenter
        // The checkbox follows "checks" only: that's the setting that makes
        // network calls, so "off" really means no network.
        _autoUpdate = State(initialValue: updaterController.updater.automaticallyChecksForUpdates)
        _updateCheckDays = State(initialValue: Self.checkDays(updaterController.updater))
    }

    private static func checkDays(_ updater: SPUUpdater) -> Int {
        max(1, Int((updater.updateCheckInterval / 86_400).rounded()))
    }

    /// Sparkle's own update window and System Settings can change these behind
    /// our back, so re-read them each time settings open.
    private func syncSettings() {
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

    private func checkForUpdates() {
        // Menu bar apps aren't active by default; without this Sparkle's
        // window opens behind whatever app is in front.
        NSApp.activate(ignoringOtherApps: true)
        updaterController.checkForUpdates(nil)
    }

    private func setUpdateCheckDays(_ days: Int) {
        updater.updateCheckInterval = Double(days) * 86_400
        updateCheckDays = days
    }

    // MARK: - Panel rhythm (one scale: 4 / 8 / 12 / 16 / 20)
    private enum Pad {
        static let outer: CGFloat = 20
        static let gap: CGFloat = 16
        static let row: CGFloat = 8
        static let pill: CGFloat = 7
    }

    // MARK: - Timer state (persisted: survives quit/relaunch, wall-clock based)
    // Math lives in TimerLogic (TimeCalculations.swift); these are thin delegates.

    private var timerRunning: Bool {
        TimerLogic.isRunning(endRaw: timerEndDateRaw, now: now)
    }

    private var timerExpired: Bool {
        TimerLogic.isExpired(endRaw: timerEndDateRaw, now: now)
    }

    private var flashActive: Bool {
        TimerLogic.flashActive(endRaw: timerEndDateRaw, now: now)
    }

    private var timerRemaining: TimeInterval {
        TimerLogic.remaining(endRaw: timerEndDateRaw, now: now)
    }

    private var reduceMotion: Bool {
        NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    private var timerElapsedFraction: Double {
        TimerLogic.elapsedFraction(endRaw: timerEndDateRaw, durationMinutes: startedMinutes, now: now)
    }

    /// The duration this timer was started with, not the currently selected
    /// preset — the chips are disabled mid-timer but the plist survives a
    /// relaunch, and a changed divisor would silently move the ring or name
    /// the wrong duration in the notification.
    private var startedMinutes: Int {
        timerStartedMinutes > 0 ? timerStartedMinutes : timerDurationMinutes
    }

    /// Clears the timer. Leaves the panel on the Timer tab so the next run is
    /// one tap away — the label reports "no timer" rather than a bogus "T: 0%".
    private func resetTimer() {
        timerEndDateRaw = 0
        timerStartedMinutes = 0
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["timer-done"])
    }

    private func startTimer() {
        now = Date() // idle, it can be a minute old: 5 minutes would open at 5:55
        timerStartedMinutes = timerDurationMinutes
        timerEndDateRaw = now.addingTimeInterval(Double(timerDurationMinutes) * 60).timeIntervalSince1970
        scheduleTimerNotification()
        // Permission is asked at launch, not here: prompting over the menu bar
        // panel mid-press means a dismissal silently kills the notification.
        Task { await refreshNotificationPermission() }
    }

    /// Handed to macOS up front, so it arrives even if the app is closed or the
    /// Mac sleeps past the end. The fixed identifier replaces any earlier one.
    private func scheduleTimerNotification() {
        let remaining = TimerLogic.remaining(endRaw: timerEndDateRaw, now: Date())
        guard remaining > 0 else { return } // a zero interval crashes the trigger
        let content = UNMutableNotificationContent()
        content.title = "⏰ Time's up"
        content.body = "Your \(startedMinutes) minute timer finished."
        content.sound = .default
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: "timer-done", content: content,
                                  trigger: UNTimeIntervalNotificationTrigger(timeInterval: remaining, repeats: false))
        )
    }

    private func refreshNotificationPermission() async {
        let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        notificationsAllowed = status == .authorized || status == .provisional
    }

    private func tick() {
        now = Date()
        progress = calculateProgress(now: now)
        if flashActive && !reduceMotion { bounceUp.toggle() }
        if timerExpired && !flashActive { resetTimer() }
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

    private var selectedScope: Scope {
        Scope(rawValue: selectedScopeRaw) ?? .year
    }

    private func select(_ scope: Scope) {
        withAnimation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.8)) {
            selectedScopeRaw = scope.rawValue
        }
        if scope == .timer { Task { await refreshNotificationPermission() } }
    }

    var body: some Scene {
        MenuBarExtra {
            VStack(spacing: Pad.gap) {
                // Same swap trick as the Timer tab: both views stay alive and
                // trade opacity, so the panel height never changes and the
                // window never detaches from the menu bar.
                ZStack {
                    mainContent
                        .opacity(showSettings ? 0 : 1)
                        .allowsHitTesting(!showSettings)
                    settingsView
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        .opacity(showSettings ? 1 : 0)
                        .allowsHitTesting(showSettings)
                }
                .animation(.easeInOut(duration: 0.25), value: showSettings)
                Divider()
                // A waiting update takes the quote's line, so the panel height
                // stays the same.
                if updateReminder.waiting {
                    Button {
                        if let install = updateReminder.installNow { install() } else { checkForUpdates() }
                    } label: {
                        Label("Update ready. Click to install.", systemImage: "arrow.down.circle.fill")
                            .font(.caption2.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .contentShape(Rectangle().inset(by: -5))
                    }
                    .buttonStyle(CapsulePress())
                } else {
                    Text("“Life is too short to be unhappy.”")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }
                HStack(spacing: Pad.row + 2) {
                    Link(destination: URL(string: "https://github.com/sabuz796/time-left/issues")!) {
                        Label("Report Bug", systemImage: "exclamationmark.bubble")
                            .font(.callout)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, Pad.pill)
                            .background(Capsule().fill(Color.primary.opacity(0.07)))
                            .foregroundStyle(.secondary)
                            .contentShape(Capsule())
                    }
                    .buttonStyle(CapsulePress())

                    Button {
                        NSApplication.shared.terminate(nil)
                    } label: {
                        Text("Quit")
                    }
                    .keyboardShortcut("q")
                    .font(.callout)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Pad.pill)
                    .background(Capsule().fill(Color.primary.opacity(0.07)))
                    .foregroundStyle(.secondary)
                    .contentShape(Capsule())
                    .buttonStyle(CapsulePress())

                    Button {
                        if !showSettings { syncSettings() }
                        showSettings.toggle()
                    } label: {
                        Image(systemName: "gearshape")
                            .font(.callout)
                            .padding(.horizontal, Pad.row + 2)
                            .padding(.vertical, Pad.pill)
                            .background(Capsule().fill(Color.primary.opacity(showSettings ? 0.16 : 0.07)))
                            .foregroundStyle(showSettings ? Color.primary : Color.secondary)
                            .contentShape(Capsule())
                    }
                    .buttonStyle(CapsulePress())
                    .accessibilityLabel("Settings")
                    .help("Settings")
                }
            }
            // Reopening the panel always lands on the main view.
            .onDisappear { showSettings = false }
            .padding(.horizontal, Pad.outer)
            .padding(.vertical, Pad.gap)
            .frame(minWidth: 260, idealWidth: 280)
            // The default MenuBarExtra window material is near-transparent,
            // so text sat directly over whatever was behind the panel. A
            // solid adaptive window background keeps it legible.
            .background(Color(nsColor: .windowBackgroundColor))
        } label: {
            // The clock lives on the label, not the panel: MenuBarExtra
            // instantiates its content lazily, so a timer attached there only
            // ticks while the panel is open — freezing the menu bar countdown
            // and never asking for notification permission.
            HStack(spacing: 3) {
                // Stopwatch = timer context, hourglass = a period passing. The
                // Timer tab keeps the stopwatch even when idle, so the panel
                // and the bar agree on which scope is open.
                Image(systemName: (timerRunning || flashActive || selectedScope == .timer) ? "stopwatch" : "hourglass")
                    .accessibilityHidden(true)
                if timerRunning {
                    Text(TimerLogic.countdownText(timerRemaining))
                        .monospacedDigit()
                } else if flashActive {
                    let blink = Int(now.timeIntervalSince1970 * 2) % 2 == 0
                    Text(blink ? "Done ✅" : "Time's up")
                        .monospacedDigit()
                } else if selectedScope == .timer {
                    // No timer, Timer tab open: say so. progress.value(for:
                    // .timer) is 0 by design, so a percentage here would be
                    // a wrong number in an app showing a right one.
                    Text("timer")
                } else {
                    let pct = Int(progress.value(for: selectedScope) * 100)
                    Text("\(selectedScope.letter): \(pct)%")
                        .monospacedDigit()
                        // VoiceOver: "Year 71% passed", not "hourglass, Y: 71%".
                        .accessibilityLabel("\(selectedScope.name) \(pct)% passed")
                }
            }
            // Twice a second while a timer counts down or flashes, otherwise
            // asleep until the next minute starts. Restarts when a timer is
            // started or cleared.
            .task(id: timerEndDateRaw) {
                while !Task.isCancelled {
                    tick()
                    let wait = timerEndDateRaw > 0
                        ? 0.5
                        : 60 - Date().timeIntervalSince1970.truncatingRemainder(dividingBy: 60)
                    try? await Task.sleep(for: .seconds(wait))
                }
            }
            .task {
                // Asked once at launch, never over the panel mid-press. macOS
                // only shows the prompt the first time.
                _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
                await refreshNotificationPermission()
                // Covers a timer that was started before permission was given.
                scheduleTimerNotification()
            }
        }
        .menuBarExtraStyle(.window)
    }

    /// Scope pills, ring and the rows/timer swap: everything above the footer.
    private var mainContent: some View {
        VStack(spacing: Pad.gap) {
            scopePills
            ringHero(scope: selectedScope)
            // Small air above the swap region: the ring's stroke bleeds
            // into this seam, so it can't be zero — but it doesn't need 24pt.
            Color.clear
                .frame(height: 8)
            // Both blocks stay ALIVE and swap by opacity. If/else made the
            // panel resize on every tab switch, and the MenuBarExtra
            // window re-anchors on resize — dropping ~50px below the menu
            // bar on the Timer tab. Constant height = window never resizes
            // = never detaches.
            ZStack {
                scopeRows
                    .frame(maxWidth: .infinity)
                    .opacity(selectedScope == .timer ? 0 : 1)
                    // Hidden block must not eat clicks (its rows are buttons)
                    .allowsHitTesting(selectedScope != .timer)
                timerControls
                    // Top-align: the region is as tall as the 4 rows, so
                    // centering left a void above AND below the timer
                    // block. Top-anchored, the leftover space joins the
                    // pre-divider spacer below — same footer position on
                    // every tab, so window height stays constant.
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .opacity(selectedScope == .timer ? 1 : 0)
                    .allowsHitTesting(selectedScope == .timer)
            }
            .animation(.easeInOut(duration: 0.35), value: selectedScope)
            Spacer(minLength: 0)
        }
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

    private var settingsView: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Button {
                    showSettings = false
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
                    .font(.callout)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Pad.pill)
                    .background(Capsule().fill(Color.primary.opacity(0.07)))
                    .contentShape(Capsule())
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
    }

    private func ringHero(scope: Scope) -> some View {
        let isTimer = scope == .timer
        let pct = isTimer ? timerElapsedFraction : progress.value(for: scope)
        return ZStack {
            Circle()
                .stroke(Color.primary.opacity(0.10), lineWidth: 10)
            Circle()
                // No timer = empty track. pct is 0 when idle, so `1 - pct`
                // trimmed to 1.0 and drew a full ring around "no timer" —
                // reading as 100% complete with nothing running.
                .trim(from: 0, to: isTimer
                    ? (timerRunning || flashActive ? 1 - pct : 0)
                    : pct)
                .stroke(scope.color, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.35), value: scope)
            VStack(spacing: 2) {
                if isTimer {
                    if timerRunning {
                        Text(TimerLogic.countdownText(timerRemaining))
                            .font(.system(size: 24, weight: .bold, design: .rounded))
                            .monospacedDigit()
                        Text("left")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    } else if timerExpired {
                        Text("Done ✅")
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                            .offset(y: bounceUp ? -3 : 3)
                            .animation(.spring(response: 0.3, dampingFraction: 0.5), value: bounceUp)
                        Text("timer finished")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    } else {
                        Image(systemName: "stopwatch")
                            .font(.system(size: 30))
                            .foregroundStyle(scope.color)
                        Text("no timer")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Text("\(Int(pct * 100))%")
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                    Text(timeLeftLabel(for: scope, now: now))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .id(scope)
                        .transition(.opacity)
                }
            }
        }
        .frame(width: 120, height: 120)
        // One VoiceOver stop reading the centre text, e.g. "71%, 104 days left".
        .accessibilityElement(children: .combine)
    }

    private var timerControls: some View {
        // The swap region is as tall as the 4 scope rows, so this block
        // has spare height to absorb. Equal spacers top/middle/bottom
        // spread it — one big void anywhere reads as a layout bug.
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            HStack(spacing: Pad.row) {
                ForEach([5, 10, 15, 30, 60], id: \.self) { minutes in
                    let selected = timerDurationMinutes == minutes
                    Button {
                        timerDurationMinutes = minutes
                    } label: {
                        Text(minutes >= 60 ? "1h" : "\(minutes)m")
                            .font(.callout.weight(selected ? .semibold : .regular))
                            .monospacedDigit()
                            // Unselected uses .primary: .secondary is too
                            // faint on the amber tint.
                            // Selected is solid amber + black, matching Start.
                            .foregroundStyle(selected ? Color.black : Color.primary)
                            .padding(.horizontal, Pad.pill)
                            // Taller than design pill: absorbs the spare
                            // region height as tap target, not empty gap.
                            .padding(.vertical, 11)
                            .background(
                                Capsule().fill(selected
                                    ? Scope.timer.color
                                    : Scope.timer.color.opacity(0.15))
                            )
                            .contentShape(Capsule())
                    }
                    // Equal fifths so the presets read as one row.
                    .frame(maxWidth: .infinity)
                    .buttonStyle(CapsulePress())
                    .disabled(timerRunning)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            Spacer(minLength: Pad.row + 2)
            Button {
                timerRunning ? resetTimer() : startTimer()
            } label: {
                Label(timerRunning ? "Stop" : "Start", systemImage: timerRunning ? "stop.fill" : "play.fill")
                    // Bold, not semibold: the semibold strokes read slightly
                    // soft against the saturated fill.
                    .font(.callout.weight(.bold))
                    .frame(maxWidth: .infinity)
                    // Tall primary action absorbs spare region height.
                    .padding(.vertical, 14)
                    .background(
                        // One style for both states. The running state used a
                        // 18% amber wash with amber text — faint twice over.
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Scope.timer.color)
                    )
                    .foregroundStyle(Color.black)
            }
            .buttonStyle(CapsulePress())
            if !notificationsAllowed || timerRunning {
                // Keep both short: longer text truncates at panel width.
                Text(notificationsAllowed
                    ? "Countdown keeps running in the menu bar."
                    : "Notifications are off in System Settings.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            Spacer(minLength: Pad.gap)
        }
    }

    /// Scope selector across the top. Kept alongside the scope rows on
    /// purpose: the pills pick the scope, the rows show every scope at once.
    private var scopePills: some View {
        HStack(spacing: 4) {
            ForEach(Scope.allCases, id: \.self) { scope in
                Button {
                    select(scope)
                } label: {
                    Text(scope.name)
                        .font(.callout.weight(selectedScope == scope ? .semibold : .regular))
                        // Color.primary, not scope.color: the palette hexes
                        // are pastel and wash out on their own tinted capsule.
                        .foregroundStyle(selectedScope == scope ? Color.primary : Color.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                        .background(
                            Capsule().fill(scope.color.opacity(selectedScope == scope ? 0.25 : 0))
                        )
                        .contentShape(Capsule())
                }
                // CapsulePress, not .plain: the system styles bring a bezel
                // that double-stacks on the capsule fills.
                .buttonStyle(CapsulePress())
                .accessibilityAddTraits(selectedScope == scope ? .isSelected : [])
            }
        }
        .padding(3)
        .background(Capsule().fill(Color.primary.opacity(0.06)))
    }

    private var scopeRows: some View {
        // Compact spacing: the panel's height is set by this block (it's the
        // taller tab), and the Timer tab has to borrow that height — every
        // point shaved here is a point of slack the timer doesn't carry.
        VStack(spacing: 6) {
            // Timer is a pill, not a row — it has no percentage to report, so
            // showing it here only ever rendered an empty track and a dash.
            ForEach(Scope.allCases.filter { $0 != .timer }, id: \.self) { scope in
                scopeRow(scope)
            }
        }
    }

    /// One row per calendar scope. Never renders Timer — it has no percentage
    /// to report, so it lives in the pill row instead.
    private func scopeRow(_ scope: Scope) -> some View {
        let pct = progress.value(for: scope)
        let isActive = selectedScope == scope
        return Button {
            select(scope)
        } label: {
            HStack(spacing: Pad.row + 2) {
                Text(scope.name)
                    .font(.callout.weight(isActive ? .semibold : .regular))
                    .foregroundStyle(isActive ? Color.primary : Color.secondary)
                    .frame(width: 48, alignment: .leading)
                ProgressView(value: pct)
                    .tint(scope.color)
                Text("\(Int(pct * 100))%")
                    .font(.callout.monospacedDigit())
                    .contentTransition(.numericText())
                    .foregroundStyle(isActive ? Color.primary : Color.secondary)
                    // Wide enough for the widest value at .callout.monospacedDigit().
                    .frame(width: 56, alignment: .trailing)
            }
            .padding(.horizontal, Pad.row + 2)
            // Compact: 7→4. See scopeRows comment — this block sets the
            // panel height that the Timer tab borrows.
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.primary.opacity(isActive ? 0.08 : 0))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(CapsulePress())
        .accessibilityAddTraits(isActive ? .isSelected : [])
        // Keeps a visible focus ring for Full Keyboard Access.
        .focusable()
    }
}
