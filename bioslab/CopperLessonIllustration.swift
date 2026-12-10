import SwiftUI

struct CopperLessonIllustration: View {
    let lesson: CopperLesson

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 27)
        ZStack {
            LinearGradient(colors: [CopperInk.panel, CopperInk.shade], startPoint: .topLeading, endPoint: .bottomTrailing)
            RadialGradient(colors: [lesson.accent.opacity(0.16), .clear], center: .init(x: 0.63, y: 0.34),
                           startRadius: 3, endRadius: 215)
            Canvas(rendersAsynchronously: true) { context, size in
                let art = CopperLessonDrawing(context: context, size: size, signal: lesson.accent)
                art.grid()
                switch lesson {
                case .build: art.board()
                case .firmware: art.firmwareBay()
                case .lab: art.scope()
                }
            }

            if lesson == .firmware {
                firmwareInset
                    .padding(.horizontal, 28)
                    .frame(maxWidth: 365)
            }
        }
        .clipShape(shape)
        .overlay {
            shape.strokeBorder(LinearGradient(
                colors: [lesson.accent.opacity(0.48), CopperInk.border, lesson.accent.opacity(0.17)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            ))
        }
        .accessibilityHidden(true)
    }

    private var firmwareInset: some View {
        VStack(spacing: 0) {
            HStack(spacing: 7) {
                Circle().fill(CopperInk.lavender).frame(width: 6, height: 6)
                Text("FIRMWARE SETUP")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(1.5)
                    .foregroundStyle(CopperInk.lavender)
                Spacer()
                Image(systemName: "chevron.left.forwardslash.chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(CopperInk.mist)
            }
            .padding(.horizontal, 12)
            .frame(height: 29)
            .background(CopperInk.elevated)

            firmwareLine("Boot device", symbol: "internaldrive", callout: "BOOT")
            firmwareLine("Memory profile", symbol: "memorychip", callout: "RAM")
            firmwareLine("Fan curve", symbol: "fan", callout: "FAN")
        }
        .background(CopperInk.deep)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(CopperInk.lavender.opacity(0.44)) }
    }

    private func firmwareLine(_ title: String, symbol: String, callout: String) -> some View {
        HStack(spacing: 9) {
            Image(systemName: symbol)
                .foregroundStyle(CopperInk.lavender)
                .font(.system(size: 13, weight: .semibold))
                .frame(width: 17)
            Text(title)
                .foregroundStyle(CopperInk.chalk)
                .font(.system(size: 13, weight: .semibold))
            Spacer(minLength: 6)
            Text(callout)
                .foregroundStyle(CopperInk.lavender)
                .font(.system(size: 8, weight: .semibold, design: .monospaced))
                .tracking(0.6)
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(CopperInk.lavender.opacity(0.10), in: Capsule())
        }
        .padding(.horizontal, 12)
        .frame(height: 32)
        .overlay(alignment: .top) {
            Rectangle().fill(CopperInk.border.opacity(0.48)).frame(height: 1)
        }
    }
}

private struct CopperLessonDrawing {
    let context: GraphicsContext
    let size: CGSize
    let signal: Color

    private var scale: Double { min(size.width / 344, size.height / 238) }

    func grid() {
        var squares = Path()
        for x in stride(from: 16.0, to: size.width, by: 18) {
            squares.move(to: CGPoint(x: x, y: 0))
            squares.addLine(to: CGPoint(x: x, y: size.height))
        }
        for y in stride(from: 14.0, to: size.height, by: 18) {
            squares.move(to: CGPoint(x: 0, y: y))
            squares.addLine(to: CGPoint(x: size.width, y: y))
        }
        context.stroke(squares, with: .color(CopperInk.grid.opacity(0.12)), lineWidth: 0.6)
        for (x, y, dx, dy) in [(12.0, 10.0, 1.0, 1.0), (332, 10, -1, 1), (12, 228, 1, -1), (332, 228, -1, -1)] {
            trace([(x, y + 10 * dy), (x, y), (x + 10 * dx, y)], signal.opacity(0.44))
        }
    }

    func board() {
        panel(47, 31, 250, 178, radius: 13, fill: CopperInk.shade, border: CopperInk.shade)
        panel(44, 26, 250, 178, radius: 13, fill: CopperInk.deep, border: signal.opacity(0.59))
        panel(52, 33, 234, 164, radius: 8, fill: signal.opacity(0.037), border: signal.opacity(0.16))

        for (x, y) in [(55.0, 37.0), (283, 37), (55, 193), (283, 193)] {
            pad(x, y, radius: 3, color: signal.opacity(0.63))
        }
        for lane in 0..<7 {
            let shift = Double(lane) * 5.2
            trace([(63, 53 + shift), (86, 53 + shift), (105, 72 + shift), (129, 72 + shift)],
                  signal.opacity(0.37 + Double(lane % 3) * 0.10))
            trace([(199, 61 + shift), (219, 61 + shift), (236, 44 + shift), (266, 44 + shift)],
                  CopperInk.copper.opacity(0.28 + Double(lane % 3) * 0.10))
            trace([(74 + shift, 127), (74 + shift, 145), (88 + shift, 159), (88 + shift, 177)],
                  signal.opacity(0.23 + Double(lane % 3) * 0.11))
            trace([(143 + shift, 137), (143 + shift, 153), (159 + shift, 169), (159 + shift, 187)],
                  CopperInk.copper.opacity(0.35))
        }
        for pin in 0..<8 {
            let shift = Double(pin) * 7
            trace([(136 + shift, 65), (136 + shift, 71)], signal.opacity(0.64))
            trace([(136 + shift, 131), (136 + shift, 137)], signal.opacity(0.64))
        }
        panel(125, 70, 77, 62, radius: 7, fill: CopperInk.shade, border: signal.opacity(0.86))
        panel(134, 78, 59, 46, radius: 5, fill: signal.opacity(0.19), border: signal.opacity(0.46))
        label("CPU", at: (163.5, 101), color: signal, points: 15)

        for column in 0..<3 {
            let x = 229 + Double(column) * 11
            panel(x, 78, 7, 77, radius: 2, fill: CopperInk.lavender.opacity(0.20), border: CopperInk.lavender.opacity(0.70))
            for contact in 0..<7 {
                let y = 85 + Double(contact) * 9
                trace([(x + 2, y), (x + 5, y)], CopperInk.lavender.opacity(0.70), width: 0.8)
            }
        }
        label("RAM", at: (243, 166), color: CopperInk.lavender, points: 8)
        panel(67, 102, 22, 23, radius: 3, fill: CopperInk.elevated, border: signal.opacity(0.46))
        panel(65, 167, 83, 8, radius: 2, fill: signal.opacity(0.21), border: signal.opacity(0.66))
        panel(192, 177, 69, 7, radius: 2, fill: CopperInk.copper.opacity(0.15), border: CopperInk.copper.opacity(0.55))

        trace([(163, 63), (163, 52), (177, 38), (177, 18)], signal.opacity(0.83), width: 1.3)
        pad(177, 16, radius: 3.2, color: signal)
        trace([(264, 120), (283, 120), (315, 88), (329, 88)], CopperInk.lavender.opacity(0.78))
        pad(329, 88, radius: 2.8, color: CopperInk.lavender)
        trace([(74, 173), (56, 173), (36, 193), (17, 193)], signal.opacity(0.66))
        pad(17, 193, radius: 2.8, color: signal)
    }

    func firmwareBay() {
        let left = [26.0, 31, 36, 41]
        for (index, x) in left.enumerated() {
            let shift = Double(index) * 10
            trace([(10, 31 + shift), (x, 31 + shift), (x + 28, 59 + shift), (100, 59 + shift)],
                  signal.opacity(0.35 + Double(index) * 0.08))
            trace([(334, 185 - shift), (344 - x, 185 - shift), (316 - x, 157 - shift), (246, 157 - shift)],
                  signal.opacity(0.35 + Double(index) * 0.08))
        }
        panel(28, 37, 288, 164, radius: 14, fill: signal.opacity(0.045), border: signal.opacity(0.26))
        for (x, y) in [(25.0, 37.0), (320, 37), (25, 201), (320, 201)] {
            pad(x, y, radius: 3.1, color: signal.opacity(0.73))
        }
    }

    func scope() {
        panel(28, 37, 288, 158, radius: 12, fill: CopperInk.deep, border: signal.opacity(0.42))
        for x in stride(from: 43.0, through: 303.0, by: 26.0) {
            trace([(x, 49), (x, 179)], CopperInk.grid.opacity(0.23), width: 0.65)
        }
        for y in stride(from: 49.0, through: 179.0, by: 26.0) {
            trace([(43, y), (303, y)], CopperInk.grid.opacity(0.29), width: 0.65)
        }
        trace([(43, 74), (303, 74)], signal.opacity(0.64), width: 0.8, dash: [4, 4])

        let cpu: [(Double, Double)] = [
            (43, 165), (57, 159), (71, 154), (85, 145), (99, 123), (115, 117), (130, 102),
            (145, 105), (160, 88), (177, 85), (191, 66), (206, 79), (222, 69), (238, 73), (252, 58), (272, 60), (294, 52)
        ]
        let gpu: [(Double, Double)] = [
            (43, 170), (57, 166), (71, 162), (85, 157), (99, 155), (115, 148), (130, 145),
            (145, 137), (160, 139), (177, 126), (191, 121), (206, 123), (222, 114), (238, 109), (252, 114), (272, 101), (294, 98)
        ]
        var area = Path()
        area.addLines((cpu + [(294, 178), (43, 178)]).map(point))
        area.closeSubpath()
        context.fill(area, with: .linearGradient(Gradient(colors: [signal.opacity(0.28), .clear]),
                                                 startPoint: point((43, 54)), endPoint: point((43, 180))))
        trace(cpu, signal, width: 2.4)
        trace(gpu, CopperInk.lavender, width: 1.95)
        pad(294, 52, radius: 3.2, color: signal)
        pad(294, 98, radius: 2.7, color: CopperInk.lavender)
        pad(52, 212, radius: 2.4, color: signal)
        pad(111, 212, radius: 2.4, color: CopperInk.lavender)
        label("CPU", at: (71, 212), color: signal, points: 10)
        label("GPU", at: (130, 212), color: CopperInk.lavender, points: 10)
    }

    private func point(_ coordinate: (Double, Double)) -> CGPoint {
        CGPoint(x: size.width / 2 + (coordinate.0 - 172) * scale,
                y: size.height / 2 + (coordinate.1 - 119) * scale)
    }

    private func panel(_ x: Double, _ y: Double, _ width: Double, _ height: Double,
                       radius: Double, fill: Color, border: Color) {
        let rect = CGRect(origin: point((x, y)), size: CGSize(width: width * scale, height: height * scale))
        let path = Path(roundedRect: rect, cornerRadius: radius * scale)
        context.fill(path, with: .color(fill))
        context.stroke(path, with: .color(border), lineWidth: max(0.65, scale))
    }

    private func trace(_ locations: [(Double, Double)], _ color: Color, width: Double = 1, dash: [CGFloat] = []) {
        var path = Path()
        path.addLines(locations.map(point))
        context.stroke(path, with: .color(color),
                       style: StrokeStyle(lineWidth: max(0.55, width * scale), lineCap: .round, lineJoin: .round, dash: dash))
    }

    private func pad(_ x: Double, _ y: Double, radius: Double, color: Color) {
        let size = radius * 2 * scale
        let circle = Path(ellipseIn: CGRect(origin: point((x - radius, y - radius)),
                                            size: CGSize(width: size, height: size)))
        context.fill(circle, with: .color(CopperInk.deep))
        context.stroke(circle, with: .color(color), lineWidth: max(0.75, scale))
    }

    private func label(_ label: String, at coordinate: (Double, Double), color: Color, points: Double) {
        let text = Text(label)
            .font(.system(size: points * scale, weight: .bold, design: .monospaced))
            .foregroundStyle(color)
        context.draw(text, at: point(coordinate))
    }
}
