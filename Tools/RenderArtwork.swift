import AppKit
import SwiftUI

@main
enum RenderArtwork {
    @MainActor
    static func main() throws {
        let application = NSApplication.shared
        application.setActivationPolicy(.prohibited)
        let arguments = CommandLine.arguments
        guard arguments.count == 3 else {
            throw RenderError.usage
        }
        let outputDirectory = URL(fileURLWithPath: arguments[2], isDirectory: true)
        try FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)
        switch arguments[1] {
        case "icon":
            try renderIconSet(into: outputDirectory)
        case "preview":
            try renderPreviews(into: outputDirectory)
        default:
            throw RenderError.usage
        }
    }

    @MainActor
    private static func renderIconSet(into directory: URL) throws {
        let iconSizes: [(points: Int, scale: Int)] = [
            (16, 1), (16, 2), (32, 1), (32, 2), (128, 1), (128, 2), (256, 1), (256, 2), (512, 1), (512, 2),
        ]
        for iconSize in iconSizes {
            let pixels = CGFloat(iconSize.points * iconSize.scale)
            let renderer = ImageRenderer(content: AppIconView().frame(width: 1024, height: 1024))
            renderer.scale = pixels / 1024
            guard let cgImage = renderer.cgImage else { throw RenderError.renderFailed("icon \(pixels)") }
            let suffix = iconSize.scale == 2 ? "@2x" : ""
            let fileURL = directory.appendingPathComponent("icon_\(iconSize.points)x\(iconSize.points)\(suffix).png")
            try writePNG(NSBitmapImageRep(cgImage: cgImage), to: fileURL)
        }
    }

    @MainActor
    private static func renderPreviews(into directory: URL) throws {
        let sleepingSession = AwakeSession()
        let awakeSession = AwakeSession()
        awakeSession.start(AwakeDuration.presets[5])
        let variants: [(name: String, session: AwakeSession, appearance: NSAppearance.Name)] = [
            ("1-sleeping-light", sleepingSession, .aqua),
            ("2-awake-light", awakeSession, .aqua),
            ("3-sleeping-dark", sleepingSession, .darkAqua),
            ("4-awake-dark", awakeSession, .darkAqua),
        ]
        for variant in variants {
            let content = PopoverView(session: variant.session, animates: false, onQuit: {})
                .background(Color(nsColor: .windowBackgroundColor))
            let hostingView = NSHostingView(rootView: content)
            hostingView.appearance = NSAppearance(named: variant.appearance)
            let window = NSWindow(
                contentRect: NSRect(x: -4000, y: -4000, width: 292, height: 400),
                styleMask: .borderless,
                backing: .buffered,
                defer: false
            )
            window.appearance = NSAppearance(named: variant.appearance)
            window.contentView = hostingView
            hostingView.layoutSubtreeIfNeeded()
            window.setContentSize(hostingView.fittingSize)
            window.orderFrontRegardless()
            RunLoop.main.run(until: Date().addingTimeInterval(0.6))
            hostingView.layoutSubtreeIfNeeded()
            guard let bitmap = hostingView.bitmapImageRepForCachingDisplay(in: hostingView.bounds) else {
                throw RenderError.renderFailed(variant.name)
            }
            hostingView.cacheDisplay(in: hostingView.bounds, to: bitmap)
            try writePNG(bitmap, to: directory.appendingPathComponent("\(variant.name).png"))
            window.orderOut(nil)
        }
        awakeSession.stop()
    }

    private static func writePNG(_ bitmap: NSBitmapImageRep, to fileURL: URL) throws {
        guard let data = bitmap.representation(using: .png, properties: [:]) else {
            throw RenderError.renderFailed(fileURL.lastPathComponent)
        }
        try data.write(to: fileURL)
    }
}

enum RenderError: Error {
    case usage
    case renderFailed(String)
}

struct AppIconView: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 185, style: .continuous)
                .fill(LinearGradient(
                    colors: [Color(red: 1.0, green: 0.93, blue: 0.82), Color(red: 0.96, green: 0.76, blue: 0.56)],
                    startPoint: .top,
                    endPoint: .bottom
                ))
                .frame(width: 824, height: 824)
                .shadow(color: .black.opacity(0.25), radius: 20, y: 12)
            CupView(isAwake: true, size: 700, animates: false)
                .offset(y: 10)
        }
        .frame(width: 1024, height: 1024)
    }
}
