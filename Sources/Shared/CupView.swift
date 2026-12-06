import SwiftUI

enum Palette {
    static let espresso = Color(red: 0.35, green: 0.22, blue: 0.15)
    static let mocha = Color(red: 0.55, green: 0.35, blue: 0.23)
    static let caramel = Color(red: 0.82, green: 0.55, blue: 0.33)
    static let latte = Color(red: 0.93, green: 0.81, blue: 0.66)
    static let cream = Color(red: 0.99, green: 0.95, blue: 0.89)
    static let blush = Color(red: 0.96, green: 0.56, blue: 0.55)
    static let sleepyCup = Color(red: 0.86, green: 0.83, blue: 0.80)
}

struct CupView: View {
    let isAwake: Bool
    var size: CGFloat = 60
    var animates = true

    var body: some View {
        ZStack {
            if !animates {
                steam
                sleepyLetters
            }
            handle
            saucer
            cupBody
            coffeeSurface
            face
        }
        .frame(width: 100, height: 100)
        .scaleEffect(size / 100)
        .frame(width: size, height: size)
        .overlay {
            if animates {
                SteamAndSnoozeLayerView(isAwake: isAwake)
            }
        }
        .animation(.spring(response: 0.45, dampingFraction: 0.7), value: isAwake)
    }

    private var cupFill: LinearGradient {
        LinearGradient(
            colors: isAwake ? [Palette.cream, Palette.latte] : [Palette.cream, Palette.sleepyCup],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    private var steam: some View {
        ZStack {
            ForEach(0..<3, id: \.self) { index in
                SteamWisp()
                    .stroke(Palette.caramel.opacity(0.85), style: StrokeStyle(lineWidth: 3.2, lineCap: .round))
                    .frame(width: 8, height: 22)
                    .position(x: 36 + CGFloat(index) * 11, y: 20 + (index == 1 ? -3 : 0))
                    .opacity(index == 1 ? 0.75 : 1)
            }
        }
        .frame(width: 100, height: 100)
        .opacity(isAwake ? 1 : 0)
        .scaleEffect(isAwake ? 1 : 0.6, anchor: .bottom)
    }

    private var sleepyLetters: some View {
        ZStack {
            Text("z")
                .font(.system(size: 15, weight: .heavy, design: .rounded))
                .position(x: 74, y: 24)
            Text("z")
                .font(.system(size: 11, weight: .heavy, design: .rounded))
                .position(x: 85, y: 12)
        }
        .foregroundStyle(Palette.mocha.opacity(0.7))
        .frame(width: 100, height: 100)
        .opacity(isAwake ? 0 : 1)
        .scaleEffect(isAwake ? 0.4 : 1, anchor: .bottomLeading)
    }

    private var handle: some View {
        Circle()
            .stroke(Palette.espresso, lineWidth: 9.5)
            .overlay(Circle().stroke(isAwake ? Palette.latte : Palette.sleepyCup, lineWidth: 5))
            .frame(width: 20, height: 20)
            .position(x: 73, y: 57)
    }

    private var saucer: some View {
        ZStack {
            Ellipse()
                .fill(isAwake ? Palette.caramel : Palette.sleepyCup.opacity(0.9))
            Ellipse()
                .stroke(Palette.espresso, lineWidth: 2.4)
        }
        .frame(width: 74, height: 15)
        .position(x: 48, y: 85)
    }

    private var cupBody: some View {
        ZStack {
            CupBodyShape().fill(cupFill)
            CupBodyShape().stroke(Palette.espresso, style: StrokeStyle(lineWidth: 2.6, lineJoin: .round))
        }
        .frame(width: 100, height: 100)
    }

    private var coffeeSurface: some View {
        ZStack {
            Ellipse().fill(Palette.mocha)
            Ellipse().stroke(Palette.espresso, lineWidth: 2.6)
            Ellipse()
                .fill(Palette.caramel.opacity(0.55))
                .frame(width: 14, height: 3)
                .offset(x: -8, y: -0.5)
        }
        .frame(width: 54, height: 11)
        .position(x: 47, y: 40)
    }

    private var face: some View {
        ZStack {
            Ellipse()
                .fill(Palette.blush.opacity(0.55))
                .frame(width: 9, height: 5)
                .position(x: 31, y: 63)
            Ellipse()
                .fill(Palette.blush.opacity(0.55))
                .frame(width: 9, height: 5)
                .position(x: 63, y: 63)
            if isAwake {
                awakeEye.position(x: 38, y: 56)
                awakeEye.position(x: 56, y: 56)
                SmileShape(depth: 4.5)
                    .stroke(Palette.espresso, style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
                    .frame(width: 9, height: 6)
                    .position(x: 47, y: 63)
            } else {
                SmileShape(depth: 3)
                    .stroke(Palette.espresso, style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
                    .frame(width: 9, height: 4)
                    .position(x: 38, y: 57)
                SmileShape(depth: 3)
                    .stroke(Palette.espresso, style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
                    .frame(width: 9, height: 4)
                    .position(x: 56, y: 57)
                Capsule()
                    .fill(Palette.espresso)
                    .frame(width: 5, height: 2.2)
                    .position(x: 47, y: 64)
            }
        }
        .frame(width: 100, height: 100)
        .transition(.opacity)
    }

    private var awakeEye: some View {
        ZStack {
            Circle().fill(Palette.espresso).frame(width: 6.5, height: 6.5)
            Circle().fill(Color.white).frame(width: 2.2, height: 2.2).offset(x: 1.2, y: -1.3)
        }
    }
}

private struct CupBodyShape: Shape {
    func path(in rect: CGRect) -> Path {
        let scaleX = rect.width / 100
        let scaleY = rect.height / 100
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * scaleX, y: rect.minY + y * scaleY)
        }
        var path = Path()
        path.move(to: point(20, 40))
        path.addLine(to: point(74, 40))
        path.addLine(to: point(71, 64))
        path.addQuadCurve(to: point(47, 83), control: point(69, 83))
        path.addQuadCurve(to: point(23, 64), control: point(25, 83))
        path.closeSubpath()
        return path
    }
}

private struct SmileShape: Shape {
    let depth: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: rect.minY),
            control: CGPoint(x: rect.midX, y: rect.minY + depth * 2)
        )
        return path
    }
}

private struct SteamWisp: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.addCurve(
            to: CGPoint(x: rect.midX, y: rect.minY),
            control1: CGPoint(x: rect.minX - rect.width * 0.4, y: rect.maxY - rect.height * 0.35),
            control2: CGPoint(x: rect.maxX + rect.width * 0.4, y: rect.minY + rect.height * 0.35)
        )
        return path
    }
}
