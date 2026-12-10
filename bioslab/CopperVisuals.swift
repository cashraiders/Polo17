import SwiftUI

enum CopperInk {
    static let midnight = Color(red: 9 / 255, green: 16 / 255, blue: 24 / 255)
    static let deep = Color(red: 12 / 255, green: 21 / 255, blue: 31 / 255)
    static let panel = Color(red: 18 / 255, green: 30 / 255, blue: 42 / 255)
    static let elevated = Color(red: 25 / 255, green: 41 / 255, blue: 55 / 255)
    static let border = Color(red: 46 / 255, green: 66 / 255, blue: 81 / 255)
    static let grid = Color(red: 103 / 255, green: 151 / 255, blue: 172 / 255)
    static let chalk = Color(red: 245 / 255, green: 249 / 255, blue: 252 / 255)
    static let silver = Color(red: 178 / 255, green: 196 / 255, blue: 210 / 255)
    static let mist = Color(red: 139 / 255, green: 163 / 255, blue: 183 / 255)
    static let mint = Color(red: 119 / 255, green: 245 / 255, blue: 202 / 255)
    static let turquoise = Color(red: 41 / 255, green: 135 / 255, blue: 136 / 255)
    static let lavender = Color(red: 181 / 255, green: 175 / 255, blue: 255 / 255)
    static let copper = Color(red: 255 / 255, green: 181 / 255, blue: 131 / 255)
    static let red = Color(red: 255 / 255, green: 144 / 255, blue: 149 / 255)
    static let shade = Color(red: 2 / 255, green: 8 / 255, blue: 15 / 255)

    static func signal(_ severity: BenchSeverity) -> Color {
        switch severity {
        case .pass: mint
        case .warning: copper
        case .blocker: red
        }
    }
}

enum CopperMeasure {
    static let gutter: CGFloat = 22
    static let panelRadius: CGFloat = 22
    static let controlRadius: CGFloat = 14
}

struct CopperBackdrop: View {
    var accent: Color = CopperInk.turquoise

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                CopperInk.midnight
                RadialGradient(colors: [accent.opacity(0.19), CopperInk.deep.opacity(0.62), .clear],
                               center: .topTrailing, startRadius: 5, endRadius: max(440, proxy.size.width))
                LinearGradient(colors: [.clear, CopperInk.shade.opacity(0.34)],
                               startPoint: .center, endPoint: .bottom)
                Canvas(rendersAsynchronously: true) { context, size in
                    var dots = Path()
                    for x in stride(from: 12.0, to: size.width, by: 18) {
                        for y in stride(from: 11.0, to: size.height, by: 18) {
                            dots.addEllipse(in: CGRect(x: x, y: y, width: 1.5, height: 1.5))
                        }
                    }
                    context.fill(dots, with: .color(CopperInk.grid.opacity(0.13)))
                    let x = size.width
                    let y = size.height
                    var traces = Path()
                    for lane in 0..<5 {
                        let offset = Double(lane) * 14
                        traces.move(to: CGPoint(x: x + 6, y: 108 + offset))
                        traces.addLine(to: CGPoint(x: x - 45, y: 108 + offset))
                        traces.addLine(to: CGPoint(x: x - 86 - offset, y: 149 + offset * 2))
                        traces.addLine(to: CGPoint(x: x - 86 - offset, y: 192 + offset * 2))
                        traces.move(to: CGPoint(x: -10, y: y - 84 - offset))
                        traces.addLine(to: CGPoint(x: 39, y: y - 84 - offset))
                        traces.addLine(to: CGPoint(x: 81 + offset, y: y - 126 - 2 * offset))
                    }
                    context.stroke(traces, with: .color(accent.opacity(0.24)), lineWidth: 1)
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

struct CopperMark: View {
    var size: CGFloat = 36

    var body: some View {
        Canvas { context, size in
            let side = size.width
            let tile = RoundedRectangle(cornerRadius: side * 0.27)
                .path(in: CGRect(origin: .zero, size: size))
            context.fill(tile, with: .color(CopperInk.mint))
            var trace = Path()
            trace.move(to: CGPoint(x: side * 0.23, y: side * 0.69))
            trace.addLine(to: CGPoint(x: side * 0.40, y: side * 0.69))
            trace.addLine(to: CGPoint(x: side * 0.59, y: side * 0.31))
            trace.addLine(to: CGPoint(x: side * 0.76, y: side * 0.31))
            trace.move(to: CGPoint(x: side * 0.44, y: side * 0.69))
            trace.addLine(to: CGPoint(x: side * 0.62, y: side * 0.69))
            trace.addLine(to: CGPoint(x: side * 0.76, y: side * 0.46))
            context.stroke(trace, with: .color(CopperInk.deep),
                           style: StrokeStyle(lineWidth: side * 0.065, lineCap: .round, lineJoin: .round))
            for (x, y) in [(0.23, 0.69), (0.76, 0.31)] {
                let radius = side * 0.045
                let point = CGRect(x: side * x - radius, y: side * y - radius,
                                   width: radius * 2, height: radius * 2)
                context.fill(Path(ellipseIn: point), with: .color(CopperInk.deep))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

struct CircuitEtching: View {
    var signal: Color = CopperInk.mint
    var scan: Double? = nil
    var installed: Int = 7

    var body: some View {
        Canvas { context, size in
            let unit = min(size.width, size.height) / 168
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            func point(_ x: Double, _ y: Double) -> CGPoint {
                CGPoint(x: center.x + x * unit, y: center.y + y * unit)
            }
            func rect(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> CGRect {
                CGRect(origin: point(x, y), size: CGSize(width: w * unit, height: h * unit))
            }
            func line(_ locations: [(Double, Double)], color: Color, width: Double = 1) {
                var path = Path()
                path.addLines(locations.map { point($0.0, $0.1) })
                context.stroke(path, with: .color(color),
                               style: StrokeStyle(lineWidth: max(0.65, width * unit), lineCap: .round, lineJoin: .round))
            }
            let plate = RoundedRectangle(cornerRadius: 13 * unit).path(in: rect(-70, -75, 140, 150))
            context.fill(plate, with: .linearGradient(
                Gradient(colors: [CopperInk.elevated, CopperInk.shade]),
                startPoint: point(-70, -75), endPoint: point(70, 75)))
            context.stroke(plate, with: .color(signal.opacity(0.58)), lineWidth: max(1, unit))
            let inner = RoundedRectangle(cornerRadius: 10 * unit).path(in: rect(-64, -69, 128, 138))
            context.stroke(inner, with: .color(signal.opacity(0.18)), lineWidth: max(0.65, unit))

            for n in 0..<6 {
                let offset = Double(n) * 5
                let opacity = n < installed ? 0.52 : 0.16
                line([(-59, -53 + offset), (-44, -53 + offset), (-30, -39 + offset), (-23, -39 + offset)],
                     color: signal.opacity(opacity))
                line([(61, 11 + offset), (45, 11 + offset), (29, -5 + offset), (21, -5 + offset)],
                     color: CopperInk.copper.opacity(opacity))
                line([(-42 + offset, 35), (-42 + offset, 43), (-27 + offset, 58), (-27 + offset, 65)],
                     color: signal.opacity(opacity * 0.85))
                line([(5 + offset, -65), (5 + offset, -56), (22 + offset, -39), (22 + offset, -30)],
                     color: signal.opacity(opacity * 0.75))
            }

            let package = RoundedRectangle(cornerRadius: 6 * unit).path(in: rect(-28, -39, 57, 56))
            context.fill(package, with: .color(CopperInk.midnight))
            context.stroke(package, with: .color(signal.opacity(0.84)), lineWidth: max(1, unit))
            let die = RoundedRectangle(cornerRadius: 4 * unit).path(in: rect(-20, -31, 41, 40))
            context.fill(die, with: .linearGradient(Gradient(colors: [signal.opacity(0.25), CopperInk.elevated]),
                                                   startPoint: point(-20, -31), endPoint: point(22, 9)))
            line([(-11, -3), (-4, -3), (5, -20), (13, -20)], color: signal, width: 1.8)
            line([(1, -3), (7, -3), (13, -13)], color: signal, width: 1.4)

            for n in 0..<5 {
                let offset = Double(n) * 8
                line([(-16 + offset, -39), (-16 + offset, -43)], color: signal.opacity(0.65))
                line([(-16 + offset, 17), (-16 + offset, 21)], color: signal.opacity(0.65))
                line([(-28, -27 + offset), (-33, -27 + offset)], color: signal.opacity(0.65))
                line([(29, -27 + offset), (34, -27 + offset)], color: signal.opacity(0.65))
            }

            for n in 0..<3 {
                let offset = Double(n) * 7
                let bank = RoundedRectangle(cornerRadius: 2 * unit).path(in: rect(43 + offset, -46, 3, 42))
                context.fill(bank, with: .color(CopperInk.lavender.opacity(n < max(0, installed - 3) ? 0.75 : 0.24)))
                line([(-53, 26 + offset), (-23, 26 + offset)], color: signal.opacity(0.5), width: 1.65)
                line([(13, 37 + offset), (55, 37 + offset)], color: CopperInk.copper.opacity(0.6), width: 1.65)
            }

            for x in [-57.0, 57.0] {
                for y in [-61.0, 61.0] {
                    let contact = Path(ellipseIn: rect(x - 2.5, y - 2.5, 5, 5))
                    context.stroke(contact, with: .color(signal.opacity(0.63)), lineWidth: max(1, unit))
                }
            }

            if let scan {
                let y = -66 + scan * 132
                let band = Path(rect(-61, y - 14, 122, 14))
                context.fill(band, with: .linearGradient(Gradient(colors: [.clear, signal.opacity(0.30)]),
                                                         startPoint: point(0, y - 14), endPoint: point(0, y)))
                line([(-62, y), (62, y)], color: signal, width: 1.3)
            }
        }
        .accessibilityHidden(true)
    }
}

struct CopperPanel: ViewModifier {
    var fill: Color = CopperInk.panel
    var accent: Color? = nil

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: CopperMeasure.panelRadius)
        content
            .background {
                shape.fill(fill)
                shape.fill(LinearGradient(
                    colors: [(accent ?? CopperInk.chalk).opacity(accent == nil ? 0.036 : 0.10), .clear],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                ))
            }
            .overlay {
                shape.strokeBorder(LinearGradient(
                    colors: [accent?.opacity(0.44) ?? CopperInk.border, CopperInk.border.opacity(0.62)],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                ))
                    .allowsHitTesting(false)
            }
    }
}

struct CopperPrimary: ButtonStyle {
    var fill: Color = CopperInk.mint
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: CopperMeasure.controlRadius)
        configuration.label
            .font(.system(.subheadline, design: .default, weight: .bold))
            .foregroundStyle(isEnabled ? CopperInk.shade : CopperInk.mist)
            .frame(maxWidth: .infinity, minHeight: 50)
            .padding(.horizontal, 12)
            .background {
                shape.fill(isEnabled ? fill : CopperInk.elevated)
                shape.fill(LinearGradient(
                    colors: [CopperInk.chalk.opacity(isEnabled && !configuration.isPressed ? 0.20 : 0),
                             CopperInk.shade.opacity(configuration.isPressed ? 0.22 : 0.09)],
                    startPoint: .top, endPoint: .bottom
                ))
            }
            .overlay {
                shape.strokeBorder(isEnabled ? fill.opacity(0.72) : CopperInk.border)
                    .allowsHitTesting(false)
            }
    }
}

struct CopperSecondary: ButtonStyle {
    var color: Color = CopperInk.mint

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.subheadline, design: .default, weight: .semibold))
            .foregroundStyle(color)
            .frame(maxWidth: .infinity, minHeight: 44)
            .padding(.horizontal, 12)
            .background(CopperInk.elevated.opacity(configuration.isPressed ? 0.52 : 1),
                        in: RoundedRectangle(cornerRadius: CopperMeasure.controlRadius))
            .overlay {
                RoundedRectangle(cornerRadius: CopperMeasure.controlRadius)
                    .strokeBorder(CopperInk.border, lineWidth: 1)
                    .allowsHitTesting(false)
            }
    }
}

struct CopperCaption: View {
    let title: String
    var color = CopperInk.mist

    var body: some View {
        Text(title.uppercased())
            .font(.system(.caption2, design: .monospaced, weight: .semibold))
            .tracking(1.3)
            .foregroundStyle(color)
    }
}

struct CopperStatus: View {
    let title: String
    let color: Color
    var symbol = "circle.fill"

    var body: some View {
        Label(title, systemImage: symbol)
            .font(.system(.caption, design: .monospaced, weight: .semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(color.opacity(0.12), in: Capsule())
            .overlay {
                Capsule().strokeBorder(color.opacity(0.22)).allowsHitTesting(false)
            }
    }
}

struct CopperIconTile: View {
    let symbol: String
    var color: Color = CopperInk.mint
    var size: CGFloat = 36

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.28)
        Image(systemName: symbol)
            .font(.system(size: size * 0.42, weight: .semibold))
            .foregroundStyle(color)
            .frame(width: size, height: size)
            .background {
                shape.fill(LinearGradient(colors: [color.opacity(0.19), color.opacity(0.045)],
                                          startPoint: .topLeading, endPoint: .bottomTrailing))
                shape.strokeBorder(color.opacity(0.24))
            }
            .accessibilityHidden(true)
    }
}

struct CopperWordmark: View {
    var body: some View {
        HStack(spacing: 9) {
            CopperMark(size: 30)
            Text("BIOS LAB")
                .font(.system(.caption, design: .monospaced, weight: .bold))
                .tracking(2.2)
                .foregroundStyle(CopperInk.chalk)
        }
        .accessibilityLabel("BIOS Lab")
    }
}

struct CopperHeader<Accessory: View>: View {
    let title: String
    let subtitle: String
    var accent: Color = CopperInk.mint
    @ViewBuilder var accessory: Accessory
    @ScaledMetric(relativeTo: .largeTitle) private var titleSize = 39.0

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ViewThatFits(in: .horizontal) {
                HStack {
                    CopperWordmark().fixedSize(horizontal: true, vertical: false)
                    Spacer(minLength: 8)
                    accessory.fixedSize(horizontal: true, vertical: false)
                }
                VStack(alignment: .leading, spacing: 6) {
                    CopperWordmark()
                    accessory
                }
            }
            .frame(minHeight: 42)
            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(.system(size: titleSize, weight: .heavy))
                    .tracking(-1.8)
                    .foregroundStyle(CopperInk.chalk)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(CopperInk.silver)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Rectangle().fill(CopperInk.border.opacity(0.72)).frame(height: 1)
                .overlay(alignment: .leading) {
                    Capsule().fill(accent.opacity(0.85)).frame(width: 38, height: 2)
                }
                .accessibilityHidden(true)
        }
    }
}

struct CopperScroll<Body: View>: View {
    var spacing: CGFloat = 19
    var accent: Color = CopperInk.turquoise
    @ViewBuilder let content: Body

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: spacing) {
                content
            }
            .frame(maxWidth: 630)
            .padding(.horizontal, CopperMeasure.gutter)
            .padding(.top, 12)
            .padding(.bottom, 24)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
        .background(CopperBackdrop(accent: accent))
    }
}

struct CopperSectionTitle: View {
    let title: String
    var detail: String? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.system(.title3, weight: .bold))
                .foregroundStyle(CopperInk.chalk)
                .accessibilityAddTraits(.isHeader)
            if let detail {
                Spacer(minLength: 6)
                CopperCaption(title: detail)
            }
        }
    }
}

struct CopperEmptyState: View {
    let title: String
    let detail: String
    let symbol: String
    var accent: Color = CopperInk.mint

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            CopperIconTile(symbol: symbol, color: accent, size: 46)
            Text(title)
                .font(.title3.bold())
                .foregroundStyle(CopperInk.chalk)
                .accessibilityAddTraits(.isHeader)
            Text(detail)
                .font(.subheadline)
                .foregroundStyle(CopperInk.silver)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(19)
        .modifier(CopperPanel(accent: accent))
    }
}
