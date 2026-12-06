import AppKit
import Combine
import SwiftUI

@main
enum CaffeinateMain {
    @MainActor
    static func main() {
        let application = NSApplication.shared
        let appDelegate = AppDelegate()
        application.delegate = appDelegate
        application.setActivationPolicy(.accessory)
        withExtendedLifetime(appDelegate) {
            application.run()
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private let session = AwakeSession()
    private let popover = NSPopover()
    private var statusItem: NSStatusItem!
    private var sessionObservation: AnyCancellable?
    private var menuBarRefreshTimer: Timer?
    private var wakeObserver: NSObjectProtocol?

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.target = self
            button.action = #selector(statusItemClicked(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            button.imagePosition = .imageLeading
        }
        popover.behavior = .transient
        popover.animates = true
        popover.delegate = self

        sessionObservation = session.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.refreshStatusItem() }
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.session.resyncAfterWake() }
        }
        refreshStatusItem()
        startFromLaunchArguments()
    }

    func applicationWillTerminate(_ notification: Notification) {
        session.stop()
    }

    func popoverDidClose(_ notification: Notification) {
        popover.contentViewController = nil
    }

    private func startFromLaunchArguments() {
        let arguments = ProcessInfo.processInfo.arguments
        guard let flagIndex = arguments.firstIndex(of: "--keep-awake-seconds") else { return }
        let valueIndex = arguments.index(after: flagIndex)
        guard arguments.indices.contains(valueIndex), let seconds = Int(arguments[valueIndex]), seconds > 0 else {
            session.reportError("--keep-awake-seconds needs a positive number of seconds.")
            return
        }
        session.start(AwakeDuration.matching(seconds: seconds))
    }

    @objc private func statusItemClicked(_ sender: NSStatusBarButton) {
        if NSApp.currentEvent?.type == .rightMouseUp {
            popover.performClose(sender)
            session.toggle()
            return
        }
        if popover.isShown {
            popover.performClose(sender)
        } else {
            showPopover(from: sender)
        }
    }

    private func showPopover(from button: NSStatusBarButton) {
        let hostingController = NSHostingController(
            rootView: PopoverView(session: session, onQuit: { NSApp.terminate(nil) })
        )
        hostingController.sizingOptions = .preferredContentSize
        popover.contentViewController = hostingController
        NSApp.activate()
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
    }

    private func refreshStatusItem() {
        guard let button = statusItem.button else { return }
        menuBarRefreshTimer?.invalidate()
        menuBarRefreshTimer = nil

        let symbolName = session.isAwake ? "cup.and.heat.waves.fill" : "cup.and.saucer"
        let image = NSImage(systemSymbolName: symbolName, accessibilityDescription: session.isAwake ? "Caffeinate: awake" : "Caffeinate: off")
        image?.isTemplate = true
        button.image = image?.withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: 14, weight: .medium))

        guard session.showsTimeInMenuBar, let endDate = session.endDate else {
            button.title = ""
            button.toolTip = session.isAwake ? "Awake until you say stop" : "Caffeinate is off"
            return
        }

        let secondsLeft = max(endDate.timeIntervalSinceNow, 0)
        button.attributedTitle = NSAttributedString(
            string: " " + Self.compactRemainingText(secondsLeft: secondsLeft),
            attributes: [.font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)]
        )
        button.toolTip = "Awake until \(endDate.formatted(date: .omitted, time: .shortened))"
        guard secondsLeft > 0 else { return }

        let secondsToNextMinuteChange = secondsLeft.truncatingRemainder(dividingBy: 60) + 0.05
        let timer = Timer(timeInterval: secondsToNextMinuteChange, repeats: false) { [weak self] _ in
            Task { @MainActor in self?.refreshStatusItem() }
        }
        timer.tolerance = 0.5
        RunLoop.main.add(timer, forMode: .common)
        menuBarRefreshTimer = timer
    }

    private static func compactRemainingText(secondsLeft: TimeInterval) -> String {
        let minutesLeft = Int((secondsLeft / 60).rounded(.up))
        if minutesLeft >= 60 {
            return String(format: "%d:%02d", minutesLeft / 60, minutesLeft % 60)
        }
        return "\(minutesLeft)m"
    }
}
