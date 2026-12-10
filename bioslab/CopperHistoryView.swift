import SwiftUI
import UniformTypeIdentifiers

struct CopperHistoryView: View {
    let session: CopperSession
    @State private var selected: CopperTestReport?
    @State private var deletion: CopperTestReport?
    @State private var confirmDeletion = false

    var body: some View {
        CopperSheetFrame(title: "Test history", spacing: 13) {
            if session.reports.isEmpty {
                CopperEmptyState(title: "No reports yet",
                                 detail: "A diagnostic run appears here after it collects readings and stops or finishes.",
                                 symbol: "clock.arrow.circlepath")
            } else {
                CopperSectionTitle(title: "Diagnostic runs", detail: "\(session.reports.count) of \(CopperArchive.reportLimit)")
                ForEach(session.reports) { report in
                    reportRow(report)
                }
            }
        }
        .sheet(item: $selected) { report in
            CopperReportView(report: report)
        }
        .confirmationDialog("Delete this report?", isPresented: $confirmDeletion, titleVisibility: .visible) {
            Button("Delete report", role: .destructive) {
                if let deletion { session.removeReport(deletion.id) }
                deletion = nil
            }
            Button("Cancel", role: .cancel) { deletion = nil }
        }
    }

    private func reportRow(_ report: CopperTestReport) -> some View {
        let appearance = report.outcomeAppearance
        return HStack(spacing: 8) {
            Button {
                selected = report
            } label: {
                HStack(alignment: .top, spacing: 11) {
                    CopperIconTile(symbol: appearance.symbol, color: appearance.color, size: 37)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(report.buildName).font(.headline).foregroundStyle(CopperInk.chalk)
                        Text(report.outcome).font(.subheadline).foregroundStyle(appearance.color)
                        Text(report.timestamp.formatted(date: .abbreviated, time: .shortened))
                            .font(.footnote)
                            .foregroundStyle(CopperInk.silver)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
                .accessibilityElement(children: .combine)
            }
            .accessibilityIdentifier("open-report")
            Menu {
                Button("Delete", systemImage: "trash", role: .destructive) {
                    deletion = report
                    confirmDeletion = true
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(CopperInk.silver)
                    .frame(width: 44, height: 44)
                    .background(CopperInk.elevated, in: Circle().inset(by: 6))
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Report actions")
        }
        .padding(12)
        .modifier(CopperPanel())
    }
}

struct CopperReportView: View {
    let report: CopperTestReport
    @State private var exporting = false
    @State private var preparingExport = false
    @State private var exportDocument: CopperExportFile?
    @State private var fileError: String?

    var body: some View {
        let appearance = report.outcomeAppearance
        CopperSheetFrame(title: "Diagnostic report") {
            HStack(alignment: .top, spacing: 13) {
                CopperIconTile(symbol: appearance.symbol, color: appearance.color, size: 44)
                VStack(alignment: .leading, spacing: 6) {
                    Text(report.buildName)
                        .font(.title2.bold())
                        .foregroundStyle(CopperInk.chalk)
                        .accessibilityAddTraits(.isHeader)
                    Text(report.outcome)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(appearance.color)
                    Text("\(report.workload.rawValue) load · \(report.ambient) °C ambient")
                        .foregroundStyle(CopperInk.silver)
                    Text(report.timestamp.formatted(date: .abbreviated, time: .shortened))
                        .foregroundStyle(CopperInk.silver)
                }
            }
            .font(.footnote)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(15)
            .modifier(CopperPanel(accent: appearance.color))

            VStack(alignment: .leading, spacing: 12) {
                CopperSectionTitle(title: "Thermal trace")
                CopperThermalChart(samples: report.samples).equatable()
                HStack(spacing: 12) {
                    traceKey("CPU", color: CopperInk.mint)
                    if report.samples.contains(where: { $0.gpu != nil }) {
                        traceKey("GPU", color: CopperInk.lavender)
                    }
                }
                .accessibilityHidden(true)
                if let peakCPU = report.peakCPU, let peakWatts = report.peakWatts {
                    Rectangle().fill(CopperInk.border).frame(height: 1)
                        .accessibilityHidden(true)
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .top, spacing: 12) {
                            readings(peakCPU: peakCPU, peakWatts: peakWatts)
                        }
                        VStack(alignment: .leading, spacing: 10) {
                            readings(peakCPU: peakCPU, peakWatts: peakWatts)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(15)
            .modifier(CopperPanel())

            Button(action: exportReadings) {
                if preparingExport {
                    ProgressView("Preparing CSV")
                        .tint(CopperInk.deep)
                } else {
                    Label("Export readings as CSV", systemImage: "square.and.arrow.up")
                }
            }
            .buttonStyle(CopperPrimary())
            .disabled(preparingExport)
            .accessibilityIdentifier("report-export")
            Text("The file includes temperatures, CPU and GPU draw, total draw, memory errors and throttling every half second.")
                .font(.footnote)
                .foregroundStyle(CopperInk.silver)
        }
        .fileExporter(isPresented: $exporting, document: exportDocument,
                      contentType: .commaSeparatedText, defaultFilename: "BIOS-Lab-\(report.id.uuidString.prefix(8))") { result in
            if case .failure(let error) = result { fileError = error.localizedDescription }
        }
        .alert("Export failed", isPresented: Binding(get: { fileError != nil }, set: { if !$0 { fileError = nil } })) {
            Button("OK", role: .cancel) { fileError = nil }
        } message: {
            Text(fileError ?? "")
        }
    }

    private func traceKey(_ name: String, color: Color) -> some View {
        HStack(spacing: 5) {
            Capsule().fill(color).frame(width: 13, height: 2)
            Text(name).font(.system(.caption, design: .monospaced, weight: .semibold))
        }
        .foregroundStyle(color)
    }

    @ViewBuilder private func readings(peakCPU: Double, peakWatts: Int) -> some View {
        reading("Peak CPU", value: "\(Int(peakCPU.rounded())) °C", color: CopperInk.mint)
        reading("Peak draw", value: "\(peakWatts) W", color: CopperInk.copper)
        reading("RAM errors", value: "\(report.memoryErrors)", color: CopperInk.lavender)
    }

    private func reading(_ title: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(value).font(.system(.subheadline, design: .monospaced, weight: .bold)).foregroundStyle(color)
            Text(title).font(.caption).foregroundStyle(CopperInk.silver)
        }
        .fixedSize(horizontal: true, vertical: false)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func exportReadings() {
        preparingExport = true
        Task {
            let data = await Task.detached(priority: .utility) { [report] in
                Data(report.csv.utf8)
            }.value
            exportDocument = CopperExportFile(data: data)
            preparingExport = false
            exporting = true
        }
    }
}

private extension CopperTestReport {
    var outcomeAppearance: (symbol: String, color: Color) {
        switch outcome {
        case "Stable under this load":
            ("checkmark", CopperInk.mint)
        case "Stopped by user", "Interrupted by a workspace change":
            ("pause", CopperInk.silver)
        default:
            ("waveform.path", CopperInk.copper)
        }
    }
}
