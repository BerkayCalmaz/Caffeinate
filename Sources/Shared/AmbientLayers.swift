import AppKit
import SwiftUI

struct SteamAndSnoozeLayerView: NSViewRepresentable {
    let isAwake: Bool

    func makeNSView(context: Context) -> SteamAndSnoozeNSView {
        SteamAndSnoozeNSView()
    }

    func updateNSView(_ view: SteamAndSnoozeNSView, context: Context) {
        view.setAwake(isAwake)
    }
}

final class SteamAndSnoozeNSView: NSView {
    private let designLayer = CALayer()
    private let steamGroup = CALayer()
    private let snoozeGroup = CALayer()
    private var isAwake: Bool?

    init() {
        super.init(frame: .zero)
        wantsLayer = true
        layer?.masksToBounds = false
        designLayer.bounds = CGRect(x: 0, y: 0, width: 100, height: 100)
        for group in [steamGroup, snoozeGroup] {
            group.frame = designLayer.bounds
            designLayer.addSublayer(group)
        }
        layer?.addSublayer(designLayer)
        buildSteam()
        buildSnooze()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        designLayer.position = CGPoint(x: bounds.midX, y: bounds.midY)
        designLayer.setAffineTransform(CGAffineTransform(scaleX: bounds.width / 100, y: bounds.height / 100))
        CATransaction.commit()
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        designLayer.contentsScale = window?.backingScaleFactor ?? 2
    }

    func setAwake(_ awake: Bool) {
        let isFirstUpdate = isAwake == nil
        guard awake != isAwake else { return }
        isAwake = awake
        CATransaction.begin()
        CATransaction.setAnimationDuration(isFirstUpdate ? 0 : 0.35)
        CATransaction.setDisableActions(isFirstUpdate)
        steamGroup.opacity = awake ? 1 : 0
        snoozeGroup.opacity = awake ? 0 : 1
        CATransaction.commit()
    }

    private func designPoint(_ x: CGFloat, _ yFromTop: CGFloat) -> CGPoint {
        CGPoint(x: x, y: 100 - yFromTop)
    }

    private func buildSteam() {
        let steamColor = NSColor(Palette.caramel).withAlphaComponent(0.85).cgColor
        for index in 0..<3 {
            let centerX = 36 + CGFloat(index) * 11
            let bottomY: CGFloat = index == 1 ? 28 : 31
            let topY = bottomY - 22
            let path = CGMutablePath()
            path.move(to: designPoint(centerX, bottomY))
            path.addCurve(
                to: designPoint(centerX, topY),
                control1: designPoint(centerX - 7.2, bottomY - 7.7),
                control2: designPoint(centerX + 7.2, topY + 7.7)
            )
            let wisp = CAShapeLayer()
            wisp.frame = designLayer.bounds
            wisp.path = path
            wisp.fillColor = nil
            wisp.strokeColor = steamColor
            wisp.lineWidth = 3.2
            wisp.lineCap = .round
            steamGroup.addSublayer(wisp)

            let rise = 4 + CGFloat(index % 2) * 2
            addFloat(to: wisp, from: -2, to: rise, phaseOffset: Double(index) * 0.35)
            addPulse(to: wisp, from: index == 1 ? 0.6 : 1, to: index == 1 ? 1 : 0.5, phaseOffset: Double(index) * 0.35)
        }
    }

    private func buildSnooze() {
        let letterColor = NSColor(Palette.mocha).withAlphaComponent(0.7).cgColor
        let letters: [(centerX: CGFloat, centerY: CGFloat, height: CGFloat, phaseOffset: Double)] = [
            (74, 24, 9, 0),
            (85, 12, 6.5, 0.8),
        ]
        for letter in letters {
            let halfHeight = letter.height / 2
            let halfWidth = letter.height * 0.42
            let path = CGMutablePath()
            path.move(to: designPoint(letter.centerX - halfWidth, letter.centerY - halfHeight))
            path.addLine(to: designPoint(letter.centerX + halfWidth, letter.centerY - halfHeight))
            path.addLine(to: designPoint(letter.centerX - halfWidth, letter.centerY + halfHeight))
            path.addLine(to: designPoint(letter.centerX + halfWidth, letter.centerY + halfHeight))
            let shape = CAShapeLayer()
            shape.frame = designLayer.bounds
            shape.path = path
            shape.fillColor = nil
            shape.strokeColor = letterColor
            shape.lineWidth = letter.height * 0.3
            shape.lineCap = .round
            shape.lineJoin = .round
            snoozeGroup.addSublayer(shape)
            addFloat(to: shape, from: -1, to: 2.5, phaseOffset: letter.phaseOffset)
        }
    }

    private func addFloat(to layer: CALayer, from start: CGFloat, to end: CGFloat, phaseOffset: Double) {
        let animation = CABasicAnimation(keyPath: "transform.translation.y")
        animation.fromValue = start
        animation.toValue = end
        configureLoop(animation, phaseOffset: phaseOffset)
        layer.add(animation, forKey: "float")
    }

    private func addPulse(to layer: CALayer, from start: Float, to end: Float, phaseOffset: Double) {
        let animation = CABasicAnimation(keyPath: "opacity")
        animation.fromValue = start
        animation.toValue = end
        configureLoop(animation, phaseOffset: phaseOffset)
        layer.add(animation, forKey: "pulse")
    }

    private func configureLoop(_ animation: CABasicAnimation, phaseOffset: Double) {
        animation.duration = 1.6
        animation.autoreverses = true
        animation.repeatCount = .infinity
        animation.timeOffset = phaseOffset
        animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        animation.preferredFrameRateRange = CAFrameRateRange(minimum: 20, maximum: 30, preferred: 30)
        animation.isRemovedOnCompletion = false
    }
}

struct CountdownBarLayerView: NSViewRepresentable {
    let startDate: Date
    let endDate: Date

    func makeNSView(context: Context) -> CountdownBarNSView {
        CountdownBarNSView()
    }

    func updateNSView(_ view: CountdownBarNSView, context: Context) {
        view.setInterval(startDate: startDate, endDate: endDate)
    }
}

final class CountdownBarNSView: NSView {
    private let trackLayer = CALayer()
    private let fillLayer = CAGradientLayer()
    private var startDate = Date()
    private var endDate = Date()

    init() {
        super.init(frame: .zero)
        wantsLayer = true
        fillLayer.startPoint = CGPoint(x: 0, y: 0.5)
        fillLayer.endPoint = CGPoint(x: 1, y: 0.5)
        fillLayer.anchorPoint = CGPoint(x: 0, y: 0.5)
        layer?.addSublayer(trackLayer)
        layer?.addSublayer(fillLayer)
        applyColors()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    func setInterval(startDate: Date, endDate: Date) {
        guard startDate != self.startDate || endDate != self.endDate else { return }
        self.startDate = startDate
        self.endDate = endDate
        restartDrain()
    }

    override func layout() {
        super.layout()
        restartDrain()
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        applyColors()
    }

    private func applyColors() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            trackLayer.backgroundColor = NSColor.labelColor.withAlphaComponent(0.08).cgColor
        }
        fillLayer.colors = [NSColor(Palette.caramel).cgColor, NSColor(Palette.mocha).cgColor]
    }

    private func restartDrain() {
        let barHeight = bounds.height
        guard barHeight > 0 else { return }
        let totalSeconds = max(endDate.timeIntervalSince(startDate), 1)
        let remainingSeconds = max(endDate.timeIntervalSinceNow, 0)
        let currentWidth = max(bounds.width * remainingSeconds / totalSeconds, barHeight)

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        trackLayer.frame = bounds
        trackLayer.cornerRadius = barHeight / 2
        fillLayer.cornerRadius = barHeight / 2
        fillLayer.removeAnimation(forKey: "drain")
        fillLayer.bounds = CGRect(x: 0, y: 0, width: barHeight, height: barHeight)
        fillLayer.position = CGPoint(x: 0, y: bounds.midY)
        CATransaction.commit()

        guard remainingSeconds > 0 else { return }
        let drain = CABasicAnimation(keyPath: "bounds.size.width")
        drain.fromValue = currentWidth
        drain.toValue = barHeight
        drain.duration = remainingSeconds
        drain.preferredFrameRateRange = CAFrameRateRange(minimum: 1, maximum: 2, preferred: 2)
        fillLayer.add(drain, forKey: "drain")
    }
}
