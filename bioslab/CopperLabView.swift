import Charts
import SwiftUI

struct CopperLabView: View {
    let session: CopperSession
    let coordinator: CopperCoordinator
    @State private var showHistory = false

    var body: some View {
        CopperScroll(accent: CopperInk.copper) {
            CopperHeader(title: "Test lab", subtitle: "See how this build behaves under load.", accent: CopperInk.copper) {
                Button {
                    showHistory = true
                } label: {
                    Label("History", systemImage: "clock.arrow.circlepath")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(CopperInk.copper)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 44)
                        .background(CopperInk.copper.opacity(0.09), in: Capsule())
                        .overlay {
                            Capsule().strokeBorder(CopperInk.copper.opacity(0.23))
                        }
                }
                .accessibilityIdentifier("open-history")
            }
            if let rig = session.rig {
                CopperLabMonitor(session: session, buildName: rig.name)
                testControls(rig)
            } else {
                CopperEmptyState(title: "Add a build to run a test",
                                 detail: "Enter component specifications and check compatibility before running diagnostics.",
                                 symbol: "waveform.path", accent: CopperInk.copper)
                Button {
                    coordinator.open(.build)
                } label: {
                    Label("Open Build", systemImage: "arrow.right")
                }
                .buttonStyle(CopperPrimary(fill: CopperInk.copper))
            }
        }
        .sheet(isPresented: $showHistory) {
            CopperHistoryView(session: session)
        }
    }

    private func testControls(_ rig: CopperRig) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Button {
                if session.runState == .running {
                    session.stopBench()
                } else {
                    session.runBench()
                }
            } label: {
                Label(session.runState == .running ? "Stop diagnostic run" : "Run diagnostic",
                      systemImage: session.runState == .running ? "stop.fill" : "play.fill")
            }
            .buttonStyle(CopperPrimary(fill: session.runState == .running ? CopperInk.red : CopperInk.copper))
            .accessibilityIdentifier("run-diagnostic")

            VStack(alignment: .leading, spacing: 13) {
                CopperChoiceStrip(title: "Workload", choices: BenchLoad.allCases,
                                  selection: rig.load, accent: CopperInk.copper) {
                    session.setLoad($0)
                }
                HStack {
                    Text("Ambient temperature")
                        .font(.subheadline.weight(.semibold))
                    Spacer(minLength: 6)
                    Text("\(rig.ambient) °C")
                        .font(.system(.footnote, design: .monospaced, weight: .semibold))
                        .foregroundStyle(CopperInk.copper)
                }
                Slider(value: Binding(get: { Double(session.rig?.ambient ?? rig.ambient) },
                                      set: { session.setAmbient(Int($0)) }), in: 16...42, step: 1)
                    .tint(CopperInk.copper)
                    .accessibilityLabel("Ambient temperature")
                    .accessibilityValue("\(rig.ambient) degrees Celsius")
            }
            .padding(14)
            .modifier(CopperPanel(accent: CopperInk.copper))
        }
    }

}

private struct CopperLabMonitor: View {
    let session: CopperSession
    let buildName: String

    private var latest: BenchSample? { session.samples.last }

    private var peakCPU: Int? { session.samples.lazy.map(\.cpu).max().map { Int($0.rounded()) } }

    private var testResult: (title: String, detail: String, color: Color) {
        let elapsed = latest.map { $0.second.formatted(.number.precision(.fractionLength(0...1))) } ?? "0"
        let errors = latest?.memoryErrors ?? 0
        let throttled = session.samples.contains(where: \.throttle)
        switch session.runState {
        case .idle:
            return ("Ready to run", "Run a 60-second modeled load to probe cooling, power and memory stability.", CopperInk.silver)
        case .running:
            if session.runSource == nil && session.backendOrigin != nil {
                return ("Contacting server", "Preparing the diagnostic on your bench server.", CopperInk.mint)
            }
            return ("Sampling", "Collecting temperature, system draw and memory errors.", CopperInk.mint)
        case .stopped:
            return ("Stopped at \(elapsed)s", "The samples collected before stopping are shown above.", CopperInk.silver)
        case .halted(let reason):
            return (latest == nil ? "Startup blocked" : "Stopped at \(elapsed)s", reason, CopperInk.red)
        case .serverFailed(let reason):
            return ("Server diagnostic unavailable", reason, CopperInk.red)
        case .completed:
            if errors > 0 || throttled {
                let issues = [throttled ? "CPU throttling" : nil, errors > 0 ? "\(errors) memory errors" : nil]
                    .compactMap { $0 }.joined(separator: " and ")
                return ("Instability detected", "\(issues) during the 60-second run.", CopperInk.copper)
            }
            return ("Stable under this load", "Completed 60 simulated seconds without a cutoff, throttling or memory errors.", CopperInk.mint)
        }
    }

    var body: some View {
        let result = testResult
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 9) {
                CopperIconTile(symbol: "waveform.path", color: CopperInk.copper, size: 36)
                VStack(alignment: .leading, spacing: 5) {
                    CopperCaption(title: "Thermal trace", color: CopperInk.copper)
                    Text(buildName)
                        .font(.headline)
                        .foregroundStyle(CopperInk.chalk)
                }
                Spacer(minLength: 5)
                Text("\((latest?.second ?? 0).formatted(.number.precision(.fractionLength(0...1)))) / 60 s")
                    .font(.system(.footnote, design: .monospaced, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(CopperInk.silver)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 7)
                    .background(CopperInk.shade.opacity(0.55), in: Capsule())
                    .accessibilityLabel("\(latest?.second ?? 0) of 60 simulated seconds")
            }
            VStack(alignment: .leading, spacing: 9) {
                CopperThermalChart(samples: session.samples).equatable()
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 12) { legend }
                    VStack(alignment: .leading, spacing: 7) { legend }
                }
            }
            .padding(9)
            .background(CopperInk.shade.opacity(0.56), in: RoundedRectangle(cornerRadius: 13))
            .overlay {
                RoundedRectangle(cornerRadius: 13)
                    .strokeBorder(CopperInk.border.opacity(0.7))
                    .allowsHitTesting(false)
            }
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 6) { readings }
                VStack(alignment: .leading, spacing: 10) { readings }
            }
            HStack(alignment: .top, spacing: 9) {
                Image(systemName: resultSymbol)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(result.color)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 5) {
                    Text(result.title)
                        .font(.subheadline.bold())
                        .foregroundStyle(result.color)
                        .accessibilityIdentifier("run-status")
                    Text(result.detail)
                        .font(.footnote)
                        .foregroundStyle(CopperInk.silver)
                        .fixedSize(horizontal: false, vertical: true)
                    if let source = session.runSource {
                        Text(source.title)
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(CopperInk.silver)
                            .accessibilityIdentifier("diagnostic-source")
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(11)
            .background(result.color.opacity(0.08), in: RoundedRectangle(cornerRadius: 11))
            .overlay {
                RoundedRectangle(cornerRadius: 11)
                    .strokeBorder(result.color.opacity(0.17))
                    .allowsHitTesting(false)
            }
        }
        .padding(15)
        .modifier(CopperPanel(accent: CopperInk.copper))
    }

    private var resultSymbol: String {
        switch session.runState {
        case .idle: "circle.dotted"
        case .running: "waveform"
        case .stopped: "stop.circle"
        case .halted, .serverFailed: "exclamationmark.octagon"
        case .completed:
            (latest?.memoryErrors ?? 0) > 0 || session.samples.contains(where: \.throttle)
                ? "exclamationmark.triangle" : "checkmark.circle"
        }
    }

    @ViewBuilder private var legend: some View {
        legendItem("CPU", symbol: "circle.fill", color: CopperInk.mint)
        if session.part(.graphics) != nil {
            legendItem("GPU", symbol: "circle.fill", color: CopperInk.lavender)
        }
        legendItem("Throttle at 90 °C", symbol: "line.horizontal.ellipsis", color: CopperInk.copper)
    }

    @ViewBuilder private var readings: some View {
        reading("Peak CPU", value: peakCPU.map { "\($0) °C" }, color: CopperInk.mint)
        reading("Peak draw", value: session.samples.lazy.map(\.watts).max().map { "\($0) W" })
        reading("RAM errors", value: latest.map { "\($0.memoryErrors)" })
    }

    private func legendItem(_ title: String, symbol: String, color: Color) -> some View {
        Label(title, systemImage: symbol)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(color)
            .fixedSize(horizontal: true, vertical: false)
            .accessibilityHidden(true)
    }

    private func reading(_ title: String, value: String?, color: Color = CopperInk.chalk) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(value ?? "—")
                .font(.system(.headline, design: .monospaced, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(color)
            Text(title)
                .font(.caption2)
                .foregroundStyle(CopperInk.silver)
        }
        .fixedSize(horizontal: true, vertical: false)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8)
        .padding(.vertical, 7)
        .background(CopperInk.shade.opacity(0.36), in: RoundedRectangle(cornerRadius: 9))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(value ?? "No samples")
    }
}

struct CopperThermalChart: View, Equatable {
    let samples: [BenchSample]

    private var temperatureReadings: [TemperatureReading] {
        let cpu = samples.map { TemperatureReading(component: "CPU", second: $0.second, temperature: $0.cpu) }
        let gpu = samples.compactMap { sample in
            sample.gpu.map { TemperatureReading(component: "GPU", second: sample.second, temperature: $0) }
        }
        return cpu + gpu
    }

    private struct TemperatureReading {
        let component: String
        let second: Double
        let temperature: Double
    }

    private var upperTemperature: Double {
        let peak = samples.lazy.map { max($0.cpu, $0.gpu ?? $0.cpu) }.max() ?? 0
        return max(115, (peak / 10).rounded(.up) * 10)
    }

    var body: some View {
        Chart {
            RuleMark(y: .value("CPU throttling threshold", CopperPhysics.thermalLimit))
                .foregroundStyle(CopperInk.copper.opacity(0.70))
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
            if #available(iOS 18, *) {
                LinePlot(temperatureReadings, x: .value("Elapsed", \.second),
                         y: .value("Temperature", \.temperature),
                         series: .value("Component", \.component))
                    .foregroundStyle(by: .value("Component", \.component))
                    .lineStyle(by: .value("Component", \.component))
            } else {
                ForEach(samples) { sample in
                    LineMark(x: .value("Elapsed", sample.second), y: .value("CPU temperature", sample.cpu),
                             series: .value("Component", "CPU"))
                        .foregroundStyle(CopperInk.mint)
                        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    if let gpu = sample.gpu {
                        LineMark(x: .value("Elapsed", sample.second), y: .value("GPU temperature", gpu),
                                 series: .value("Component", "GPU"))
                            .foregroundStyle(CopperInk.lavender)
                            .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round))
                    }
                }
            }
        }
        .chartXScale(domain: 0.0...60.0)
        .chartYScale(domain: 15...upperTemperature)
        .chartForegroundStyleScale(["CPU": CopperInk.mint, "GPU": CopperInk.lavender])
        .chartLineStyleScale(["CPU": StrokeStyle(lineWidth: 2.5, lineCap: .round),
                              "GPU": StrokeStyle(lineWidth: 2, lineCap: .round)])
        .chartXAxis {
            AxisMarks(values: [0.0, 15.0, 30.0, 45.0, 60.0]) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.8, dash: [2, 4]))
                    .foregroundStyle(CopperInk.border)
                AxisValueLabel {
                    if let second = value.as(Double.self) {
                        Text("\(Int(second))s").foregroundStyle(CopperInk.silver)
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: [20.0, 40.0, 60.0, 90.0, 110.0]) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.8, dash: [2, 4]))
                    .foregroundStyle(CopperInk.border)
                AxisValueLabel {
                    if let degrees = value.as(Double.self) {
                        Text("\(Int(degrees))°").foregroundStyle(CopperInk.silver)
                    }
                }
            }
        }
        .chartLegend(.hidden)
        .frame(height: 165)
        .accessibilityChartDescriptor(CopperChartSpeech(samples: samples, upperTemperature: upperTemperature))
    }

}

private struct CopperChartSpeech: AXChartDescriptorRepresentable {
    let samples: [BenchSample]
    let upperTemperature: Double

    func makeChartDescriptor() -> AXChartDescriptor {
        let elapsed = AXNumericDataAxisDescriptor(title: "Elapsed time", range: 0...60, gridlinePositions: [15, 30, 45]) {
            "\(Int($0)) seconds"
        }
        let temperature = AXNumericDataAxisDescriptor(title: "Temperature", range: 15...upperTemperature, gridlinePositions: [20, 40, 60, 90, 110]) {
            "\(Int($0)) degrees Celsius"
        }
        let cpu = AXDataSeriesDescriptor(name: "CPU", isContinuous: true, dataPoints: samples.map {
            AXDataPoint(x: $0.second, y: $0.cpu)
        })
        let gpu = AXDataSeriesDescriptor(name: "GPU", isContinuous: true, dataPoints: samples.compactMap { sample in
            sample.gpu.map { AXDataPoint(x: sample.second, y: $0) }
        })
        return AXChartDescriptor(title: "Simulated temperature",
                                 summary: samples.isEmpty ? "Run a diagnostic to collect samples." : "CPU throttling starts at 90 degrees Celsius.",
                                 xAxis: elapsed, yAxis: temperature, additionalAxes: [],
                                 series: gpu.dataPoints.isEmpty ? [cpu] : [cpu, gpu])
    }

    func updateChartDescriptor(_ descriptor: AXChartDescriptor) {
        let updated = makeChartDescriptor()
        descriptor.summary = updated.summary
        descriptor.yAxis = updated.yAxis
        descriptor.series = updated.series
    }
}
