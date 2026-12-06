import Foundation
import ServiceManagement

struct AwakeDuration: Hashable, Identifiable {
    let seconds: Int?
    let shortLabel: String
    let longLabel: String

    var id: Int { seconds ?? 0 }

    static let presets: [AwakeDuration] = [
        AwakeDuration(seconds: 15 * 60, shortLabel: "15m", longLabel: "15 min"),
        AwakeDuration(seconds: 30 * 60, shortLabel: "30m", longLabel: "30 min"),
        AwakeDuration(seconds: 60 * 60, shortLabel: "1h", longLabel: "1 hour"),
        AwakeDuration(seconds: 2 * 3600, shortLabel: "2h", longLabel: "2 hours"),
        AwakeDuration(seconds: 4 * 3600, shortLabel: "4h", longLabel: "4 hours"),
        AwakeDuration(seconds: 8 * 3600, shortLabel: "8h", longLabel: "8 hours"),
        AwakeDuration(seconds: 12 * 3600, shortLabel: "12h", longLabel: "12 hours"),
        AwakeDuration(seconds: nil, shortLabel: "∞", longLabel: "forever"),
    ]

    static func matching(seconds: Int) -> AwakeDuration {
        if let preset = presets.first(where: { $0.seconds == seconds }) {
            return preset
        }
        let hours = seconds / 3600
        let minutes = (seconds % 3600) / 60
        let label = hours > 0 ? "\(hours)h \(minutes)m" : "\(minutes) min"
        return AwakeDuration(seconds: seconds, shortLabel: label, longLabel: label)
    }
}

enum SessionState: Equatable {
    case sleeping
    case awake(startDate: Date, endDate: Date?)
}

@MainActor
final class AwakeSession: ObservableObject {
    private enum DefaultsKey {
        static let keepsDisplayAwake = "keepsDisplayAwake"
        static let showsTimeInMenuBar = "showsTimeInMenuBar"
        static let selectedDurationSeconds = "selectedDurationSeconds"
    }

    @Published private(set) var state: SessionState = .sleeping
    @Published private(set) var selectedDuration: AwakeDuration
    @Published private(set) var errorMessage: String?
    @Published private(set) var opensAtLogin: Bool
    @Published var keepsDisplayAwake: Bool {
        didSet {
            UserDefaults.standard.set(keepsDisplayAwake, forKey: DefaultsKey.keepsDisplayAwake)
            relaunchWithRemainingTime()
        }
    }
    @Published var showsTimeInMenuBar: Bool {
        didSet { UserDefaults.standard.set(showsTimeInMenuBar, forKey: DefaultsKey.showsTimeInMenuBar) }
    }

    private var caffeinateProcess: Process?
    private var expiryTimer: Timer?

    init() {
        let defaults = UserDefaults.standard
        defaults.register(defaults: [
            DefaultsKey.keepsDisplayAwake: true,
            DefaultsKey.showsTimeInMenuBar: true,
            DefaultsKey.selectedDurationSeconds: 3600,
        ])
        keepsDisplayAwake = defaults.bool(forKey: DefaultsKey.keepsDisplayAwake)
        showsTimeInMenuBar = defaults.bool(forKey: DefaultsKey.showsTimeInMenuBar)
        let storedSeconds = defaults.integer(forKey: DefaultsKey.selectedDurationSeconds)
        selectedDuration = storedSeconds == 0
            ? AwakeDuration.presets.last!
            : AwakeDuration.matching(seconds: storedSeconds)
        opensAtLogin = SMAppService.mainApp.status == .enabled
    }

    var isAwake: Bool {
        if case .awake = state { return true }
        return false
    }

    var endDate: Date? {
        if case .awake(_, let endDate) = state { return endDate }
        return nil
    }

    func start(_ duration: AwakeDuration) {
        selectedDuration = duration
        if AwakeDuration.presets.contains(duration) {
            UserDefaults.standard.set(duration.seconds ?? 0, forKey: DefaultsKey.selectedDurationSeconds)
        }
        let startDate = Date()
        let endDate = duration.seconds.map { startDate.addingTimeInterval(TimeInterval($0)) }
        guard launchCaffeinate(remainingSeconds: duration.seconds) else { return }
        state = .awake(startDate: startDate, endDate: endDate)
        scheduleExpiryTimer(at: endDate)
    }

    func stop() {
        cancelExpiryTimer()
        terminateCaffeinate()
        state = .sleeping
    }

    func resyncAfterWake() {
        relaunchWithRemainingTime()
    }

    func toggle() {
        if isAwake { stop() } else { start(selectedDuration) }
    }

    func reportError(_ message: String) {
        errorMessage = message
    }

    func setOpensAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            errorMessage = nil
        } catch {
            errorMessage = "Open at login failed: \(error.localizedDescription)"
        }
        let loginStatus = SMAppService.mainApp.status
        opensAtLogin = loginStatus == .enabled
        if loginStatus == .requiresApproval {
            errorMessage = "Allow Caffeinate in System Settings › General › Login Items."
        }
    }

    private func relaunchWithRemainingTime() {
        guard case .awake(_, let endDate) = state else { return }
        var remainingSeconds: Int?
        if let endDate {
            let secondsLeft = Int(endDate.timeIntervalSinceNow.rounded(.up))
            guard secondsLeft > 0 else {
                stop()
                return
            }
            remainingSeconds = secondsLeft
        }
        if !launchCaffeinate(remainingSeconds: remainingSeconds) {
            cancelExpiryTimer()
            state = .sleeping
        }
    }

    private func scheduleExpiryTimer(at endDate: Date?) {
        cancelExpiryTimer()
        guard let endDate else { return }
        let timer = Timer(fire: endDate, interval: 0, repeats: false) { [weak self] _ in
            Task { @MainActor in self?.stop() }
        }
        timer.tolerance = 1
        RunLoop.main.add(timer, forMode: .common)
        expiryTimer = timer
    }

    private func cancelExpiryTimer() {
        expiryTimer?.invalidate()
        expiryTimer = nil
    }

    private func launchCaffeinate(remainingSeconds: Int?) -> Bool {
        terminateCaffeinate()
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/caffeinate")
        var arguments = [keepsDisplayAwake ? "-dims" : "-ims", "-w", String(ProcessInfo.processInfo.processIdentifier)]
        if let remainingSeconds {
            arguments += ["-t", String(remainingSeconds)]
        }
        process.arguments = arguments
        process.terminationHandler = { [weak self] finishedProcess in
            Task { @MainActor in self?.caffeinateDidExit(finishedProcess) }
        }
        do {
            try process.run()
        } catch {
            errorMessage = "Couldn't start caffeinate: \(error.localizedDescription)"
            return false
        }
        caffeinateProcess = process
        errorMessage = nil
        return true
    }

    private func terminateCaffeinate() {
        guard let process = caffeinateProcess else { return }
        caffeinateProcess = nil
        if process.isRunning {
            process.terminate()
        }
    }

    private func caffeinateDidExit(_ finishedProcess: Process) {
        guard finishedProcess === caffeinateProcess else { return }
        caffeinateProcess = nil
        cancelExpiryTimer()
        state = .sleeping
        if finishedProcess.terminationReason == .uncaughtSignal || finishedProcess.terminationStatus != 0 {
            errorMessage = "caffeinate stopped unexpectedly (exit \(finishedProcess.terminationStatus))."
        }
    }
}
