import SwiftUI

struct PopoverView: View {
    @ObservedObject var session: AwakeSession
    var animates = true
    let onQuit: () -> Void

    @Environment(\.colorScheme) private var colorScheme

    private let stateAnimation = Animation.spring(response: 0.4, dampingFraction: 0.82)

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            if case .awake(let startDate, let endDate?) = session.state {
                CountdownBarLayerView(startDate: startDate, endDate: endDate)
                    .frame(height: 6)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
            durationPicker
            primaryButton
            Divider().opacity(0.6)
            settings
            if let errorMessage = session.errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
                    .transition(.opacity)
            }
            footer
        }
        .padding(16)
        .frame(width: 292)
        .background(
            LinearGradient(
                colors: [Palette.caramel.opacity(session.isAwake ? 0.16 : 0.07), .clear],
                startPoint: .top,
                endPoint: .center
            )
        )
        .animation(stateAnimation, value: session.state)
        .animation(stateAnimation, value: session.errorMessage)
    }

    private var header: some View {
        HStack(spacing: 12) {
            CupView(isAwake: session.isAwake, size: 62, animates: animates)
            VStack(alignment: .leading, spacing: 2) {
                Text(session.isAwake ? "Wide awake" : "Sleepy")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(session.isAwake ? (colorScheme == .dark ? Palette.caramel : Palette.mocha) : .primary)
                    .contentTransition(.opacity)
                subtitle
            }
            Spacer(minLength: 0)
        }
    }

    @ViewBuilder
    private var subtitle: some View {
        switch session.state {
        case .sleeping:
            Text("Your Mac naps as usual")
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundStyle(.secondary)
        case .awake(let startDate, let endDate?):
            Text(timerInterval: startDate...endDate, countsDown: true)
                .font(.system(size: 15, weight: .semibold, design: .rounded).monospacedDigit())
                .foregroundStyle(.primary)
            Text("until \(endDate.formatted(date: .omitted, time: .shortened))")
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(.secondary)
        case .awake(_, nil):
            Text("Until you say stop")
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundStyle(.secondary)
        }
    }

    private var durationPicker: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("KEEP AWAKE FOR")
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .tracking(0.6)
                .foregroundStyle(.secondary)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 4), spacing: 6) {
                ForEach(AwakeDuration.presets) { duration in
                    DurationChip(
                        label: duration.shortLabel,
                        isSelected: session.selectedDuration == duration,
                        isRunning: session.isAwake
                    ) {
                        session.start(duration)
                    }
                }
            }
        }
    }

    private var primaryButton: some View {
        Button {
            session.toggle()
        } label: {
            HStack(spacing: 7) {
                Image(systemName: session.isAwake ? "moon.zzz.fill" : "sun.max.fill")
                Text(session.isAwake ? "Let it sleep" : "Stay awake · \(session.selectedDuration.longLabel)")
            }
            .font(.system(size: 13, weight: .semibold, design: .rounded))
            .frame(maxWidth: .infinity)
            .frame(height: 34)
            .foregroundStyle(session.isAwake ? AnyShapeStyle(.primary) : AnyShapeStyle(Color.white))
            .background(
                Capsule().fill(
                    session.isAwake
                        ? AnyShapeStyle(Color.primary.opacity(0.08))
                        : AnyShapeStyle(LinearGradient(
                            colors: [Palette.caramel, Palette.mocha],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ))
                )
            )
            .contentShape(Capsule())
        }
        .buttonStyle(SquishButtonStyle())
        .keyboardShortcut(.defaultAction)
    }

    private var settings: some View {
        VStack(spacing: 9) {
            SettingRow(symbolName: "display", title: "Keep screen on", isOn: $session.keepsDisplayAwake)
            SettingRow(symbolName: "menubar.rectangle", title: "Show time in menu bar", isOn: $session.showsTimeInMenuBar)
            SettingRow(
                symbolName: "power",
                title: "Open at login",
                isOn: Binding(get: { session.opensAtLogin }, set: { session.setOpensAtLogin($0) })
            )
        }
    }

    private var footer: some View {
        HStack {
            Text("Caffeinate")
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(.tertiary)
            Spacer()
            QuitButton(action: onQuit)
        }
    }
}

private struct DurationChip: View {
    let label: String
    let isSelected: Bool
    let isRunning: Bool
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .frame(maxWidth: .infinity)
                .frame(height: 28)
                .foregroundStyle(isSelected && isRunning ? Color.white : Color.primary)
                .background(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(backgroundStyle)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(isSelected && !isRunning ? Palette.caramel : .clear, lineWidth: 1.5)
                )
                .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        }
        .buttonStyle(SquishButtonStyle())
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.15)) { isHovered = hovering }
        }
    }

    private var backgroundStyle: AnyShapeStyle {
        if isSelected && isRunning {
            return AnyShapeStyle(LinearGradient(colors: [Palette.caramel, Palette.mocha], startPoint: .top, endPoint: .bottom))
        }
        return AnyShapeStyle(Color.primary.opacity(isHovered ? 0.12 : 0.06))
    }
}

private struct SettingRow: View {
    let symbolName: String
    let title: String
    @Binding var isOn: Bool

    var body: some View {
        HStack(spacing: 9) {
            Image(systemName: symbolName)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Palette.caramel)
                .frame(width: 18)
            Text(title)
                .font(.system(size: 13, weight: .medium, design: .rounded))
            Spacer()
            Toggle(title, isOn: $isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.mini)
                .tint(Palette.caramel)
        }
    }
}

private struct QuitButton: View {
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Text("Quit")
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundStyle(isHovered ? .primary : .secondary)
                .padding(.horizontal, 9)
                .padding(.vertical, 3)
                .background(Capsule().fill(Color.primary.opacity(isHovered ? 0.08 : 0)))
        }
        .buttonStyle(.plain)
        .keyboardShortcut("q")
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.15)) { isHovered = hovering }
        }
    }
}

struct SquishButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: configuration.isPressed)
    }
}
