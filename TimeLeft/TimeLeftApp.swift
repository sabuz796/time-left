import SwiftUI
import Sparkle
import UserNotifications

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
struct TimeLeftApp: App {
    @AppStorage("selectedScope") private var selectedScope = Scope.year
    @AppStorage("timerDurationMinutes") private var timerDurationMinutes = 5
    @AppStorage("timerStartedMinutes") private var timerStartedMinutes = 0
    @AppStorage("timerEndDate") private var timerEndDateRaw = 0.0      // 0 = no timer
    @State private var now = Date()
    /// Kept alive for the app's lifetime: it owns the updater and Sparkle's
    /// update windows ("Check for updates now" goes through it).
    private let updaterController: SPUStandardUpdaterController
    @StateObject private var updateReminder: UpdateReminder
    private let notificationPresenter = NotificationPresenter()
    @State private var bounceUp = false
    @State private var notificationsAllowed = true
    /// The gear flips the panel to settings and back.
    @State private var showSettings = false

    init() {
        let reminder = UpdateReminder()
        _updateReminder = StateObject(wrappedValue: reminder)
        updaterController = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: reminder, userDriverDelegate: reminder)
        UNUserNotificationCenter.current().delegate = notificationPresenter
    }

    private func checkForUpdates() {
        // Menu bar apps aren't active by default; without this Sparkle's
        // window opens behind whatever app is in front.
        NSApp.activate(ignoringOtherApps: true)
        updaterController.checkForUpdates(nil)
    }

    private var countdown: Countdown {
        Countdown(end: timerEndDateRaw, minutes: startedMinutes, now: now)
    }

    /// The length the timer started with, not the selected preset: the wrong one
    /// would move the ring and be named in the notification.
    private var startedMinutes: Int {
        timerStartedMinutes > 0 ? timerStartedMinutes : timerDurationMinutes
    }

    private var reduceMotion: Bool {
        NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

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
        let remaining = timerEndDateRaw - Date().timeIntervalSince1970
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
        if countdown.isFlashing && !reduceMotion { bounceUp.toggle() }
        if countdown.isExpired && !countdown.isFlashing { resetTimer() }
        if countdown.isImpossible { // start it over, better than showing 24:04:59
            timerEndDateRaw = now.addingTimeInterval(Double(min(startedMinutes, 60)) * 60).timeIntervalSince1970
            scheduleTimerNotification()
        }
    }

    private func select(_ scope: Scope) {
        withAnimation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.8)) {
            selectedScope = scope
        }
        if scope == .timer { Task { await refreshNotificationPermission() } }
    }

    var body: some Scene {
        MenuBarExtra {
            VStack(spacing: Pad.gap) {
                // Swapped by opacity to keep the height: see mainContent.
                ZStack {
                    mainContent
                        .opacity(showSettings ? 0 : 1)
                        .allowsHitTesting(!showSettings)
                    SettingsView(isOpen: $showSettings, now: now, updater: updaterController.updater,
                                 checkForUpdates: checkForUpdates)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        .opacity(showSettings ? 1 : 0)
                        .allowsHitTesting(showSettings)
                }
                .animation(.easeInOut(duration: 0.25), value: showSettings)
                Divider()
                // One line either way, so the panel height stays the same.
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
                        .foregroundStyle(.quiet)
                        .frame(maxWidth: .infinity)
                }
                HStack(spacing: Pad.row + 2) {
                    Link(destination: URL(string: "https://github.com/sabuz796/time-left/issues")!) {
                        Text("Report Bug")
                            .frame(maxWidth: .infinity)
                            .greyCapsule()
                            .foregroundStyle(.quiet)
                    }

                    Button {
                        NSApplication.shared.terminate(nil)
                    } label: {
                        Text("Quit")
                            .frame(maxWidth: .infinity)
                            .greyCapsule()
                            .foregroundStyle(.quiet)
                    }
                    .keyboardShortcut("q")

                    Button {
                        showSettings.toggle()
                    } label: {
                        Image(systemName: "gearshape")
                            .padding(.horizontal, Pad.row + 2)
                            .greyCapsule(showSettings ? 0.16 : 0.07)
                            .foregroundStyle(showSettings ? Color.primary : Color.quiet)
                    }
                    .accessibilityLabel("Settings")
                    .help("Settings")
                }
                .buttonStyle(CapsulePress())
            }
            // It may have changed in System Settings since last time.
            .onAppear { Task { await refreshNotificationPermission() } }
            // Reopening the panel always lands on the main view.
            .onDisappear { showSettings = false }
            .padding(.horizontal, Pad.outer)
            .padding(.vertical, Pad.gap)
            .frame(minWidth: 260, idealWidth: 280)
            // The default panel is almost see-through, which hurts legibility.
            .background(Color(nsColor: .windowBackgroundColor))
        } label: {
            // The clock lives here, not on the panel, which only exists while
            // it's open.
            HStack(spacing: 3) {
                Image(systemName: (countdown.isRunning || countdown.isFlashing || selectedScope == .timer) ? "stopwatch" : "hourglass")
                    .accessibilityHidden(true)
                if countdown.isRunning {
                    Text(countdown.text)
                        .monospacedDigit()
                        .accessibilityLabel("Timer, \(countdown.text) left")
                } else if countdown.isFlashing {
                    Text("Time's up")
                } else if selectedScope == .timer {
                    Text("timer")
                } else {
                    let pct = Int(progress(of: selectedScope, now: now) * 100)
                    Text("\(selectedScope.name.prefix(1)): \(pct)%")
                        .monospacedDigit()
                        // VoiceOver: "Year 71% passed", not "hourglass, Y: 71%".
                        .accessibilityLabel("\(selectedScope.name) \(pct)% passed")
                }
            }
            // Twice a second while a timer counts down or has just ended, otherwise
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
                if !Countdown.lengths.contains(timerDurationMinutes) { timerDurationMinutes = 5 }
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
            Color.clear
                .frame(height: 8)
            // Swapped by opacity, not if/else: if the panel changes height,
            // macOS moves it away from the menu bar.
            ZStack {
                scopeRows
                    .opacity(selectedScope == .timer ? 0 : 1)
                    // Hidden block must not eat clicks (its rows are buttons)
                    .allowsHitTesting(selectedScope != .timer)
                timerControls
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .opacity(selectedScope == .timer ? 1 : 0)
                    .allowsHitTesting(selectedScope == .timer)
            }
            .animation(.easeInOut(duration: 0.35), value: selectedScope)
            Spacer(minLength: 0)
        }
        .buttonStyle(CapsulePress())
    }

    private func ringHero(scope: Scope) -> some View {
        let isTimer = scope == .timer
        let pct = isTimer ? countdown.elapsedFraction : progress(of: scope, now: now)
        return ZStack {
            Circle()
                .stroke(Color.primary.opacity(0.10), lineWidth: 10)
            Circle()
                // No timer = empty track; `1 - pct` alone would draw it full.
                .trim(from: 0, to: isTimer
                    ? (countdown.isRunning || countdown.isFlashing ? 1 - pct : 0)
                    : pct)
                .stroke(scope.color, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.35), value: scope)
            VStack(spacing: 2) {
                if isTimer {
                    if countdown.isRunning {
                        Text(countdown.text)
                            .font(.system(size: 24, weight: .bold, design: .rounded))
                            .monospacedDigit()
                        Text("left")
                            .font(.caption2)
                            .foregroundStyle(.quiet)
                    } else if countdown.isExpired {
                        Text("Done ✅")
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                            .offset(y: bounceUp ? -3 : 3)
                            .animation(.spring(response: 0.3, dampingFraction: 0.5), value: bounceUp)
                        Text("timer finished")
                            .font(.caption2)
                            .foregroundStyle(.quiet)
                    } else {
                        Image(systemName: "stopwatch")
                            .font(.system(size: 30))
                            .foregroundStyle(scope.color)
                        Text("no timer")
                            .font(.caption2)
                            .foregroundStyle(.quiet)
                    }
                } else {
                    Text("\(Int(pct * 100))%")
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                    Text(timeLeftLabel(for: scope, now: now))
                        .font(.caption2)
                        .foregroundStyle(.quiet)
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
        // As tall as the scope rows, so the spacers spread the spare height.
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            HStack(spacing: Pad.row) {
                ForEach(Countdown.lengths, id: \.self) { minutes in
                    let selected = timerDurationMinutes == minutes
                    Button {
                        timerDurationMinutes = minutes
                    } label: {
                        Text(minutes >= 60 ? "1h" : "\(minutes)m")
                            .font(.callout.weight(selected ? .semibold : .regular))
                            .monospacedDigit()
                            // .secondary is too faint on the amber tint.
                            .foregroundStyle(selected ? Color.black : Color.primary)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 11)
                            .background(
                                Capsule().fill(selected
                                    ? Scope.timer.color
                                    : Scope.timer.color.opacity(0.15))
                            )
                            .contentShape(Capsule())
                    }
                    .frame(maxWidth: .infinity)
                    .disabled(countdown.isRunning)
                    .accessibilityLabel(minutes >= 60 ? "1 hour" : "\(minutes) minutes") // not "5 metres"
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            Spacer(minLength: Pad.row + 2)
            Button {
                countdown.isRunning ? resetTimer() : startTimer()
            } label: {
                Label(countdown.isRunning ? "Stop" : "Start", systemImage: countdown.isRunning ? "stop.fill" : "play.fill")
                    .font(.callout.weight(.bold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Scope.timer.color)
                    )
                    .foregroundStyle(Color.black)
            }
            if !notificationsAllowed || countdown.isRunning {
                // Keep both short: longer text truncates at panel width.
                Text(notificationsAllowed
                    ? "Countdown keeps running in the menu bar."
                    : "Notifications are off in System Settings.")
                    .font(.caption2)
                    .foregroundStyle(.quiet)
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
                        // scope.color would wash out on its own tint.
                        .foregroundStyle(selectedScope == scope ? Color.primary : Color.quiet)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                        .background(
                            Capsule().fill(scope.color.opacity(selectedScope == scope ? 0.25 : 0))
                        )
                        .contentShape(Capsule())
                }
                .accessibilityAddTraits(selectedScope == scope ? .isSelected : [])
            }
        }
        .padding(3)
        .background(Capsule().fill(Color.primary.opacity(0.06)))
    }

    private var scopeRows: some View {
        // Compact: this block sets the panel height for the Timer tab too.
        VStack(spacing: 6) {
            // Timer has no percentage to report, so it gets no row.
            ForEach(Scope.allCases.filter { $0 != .timer }, id: \.self) { scope in
                let pct = progress(of: scope, now: now)
                let isActive = selectedScope == scope
                Button {
                    select(scope)
                } label: {
                    HStack(spacing: Pad.row + 2) {
                        Text(scope.name)
                            .font(.callout.weight(isActive ? .semibold : .regular))
                            .foregroundStyle(isActive ? Color.primary : Color.quiet)
                            .frame(width: 48, alignment: .leading)
                        ProgressView(value: pct)
                            .tint(scope.color)
                            .allowsHitTesting(false) // or it swallows clicks meant for the row
                            .accessibilityHidden(true) // or VoiceOver calls the row a progress bar
                        Text("\(Int(pct * 100))%")
                            .font(.callout.monospacedDigit())
                            .foregroundStyle(isActive ? Color.primary : Color.quiet)
                            .frame(width: 56, alignment: .trailing)
                    }
                    .padding(.horizontal, Pad.row + 2)
                    .padding(.vertical, 4)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Color.primary.opacity(isActive ? 0.08 : 0))
                    )
                    .contentShape(Rectangle())
                }
                .accessibilityAddTraits(isActive ? .isSelected : [])
            }
        }
    }
}
