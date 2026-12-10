import StoreKit
import SwiftUI
import UniformTypeIdentifiers

private enum BIOSLabLinks {
    static let privacyAndContact = URL(string: "https://www.privacypolicies.com/live/1faa799b-f470-4a43-9a6d-cbbc8d2f0925")!
}

struct CopperSettingsView: View {
    let session: CopperSession
    let coordinator: CopperCoordinator

    @Environment(\.requestReview) private var requestReview
    @State private var showReset = false
    @State private var importing = false
    @State private var exporting = false
    @State private var preparingFile = false
    @State private var exportDocument: CopperExportFile?
    @State private var pendingBackup: CopperArchive?
    @State private var confirmRestore = false
    @State private var fileMessage: String?
    @State private var sampleDataMessage: String?

    var body: some View {
        CopperScroll {
            CopperHeader(title: "Settings", subtitle: "Manage your workspace, backups and server.", accent: CopperInk.lavender) {
                EmptyView()
            }
            NavigationLink(destination: CopperBackendSettings(session: session)) {
                serverCard
            }
            .accessibilityIdentifier("settings-backend")

            CopperSectionTitle(title: "Workbench")
            settingsPanel {
                NavigationLink(destination: CopperCatalogHome(session: session)) {
                    settingsRow("My parts", detail: "Add and manage your component specifications",
                                symbol: "square.grid.3x3", trailing: "chevron.right", accent: CopperInk.mint)
                }
                .accessibilityIdentifier("settings-catalog")
                divider
                Button {
                    coordinator.phase = .introduction
                } label: {
                    settingsRow("Replay introduction", detail: "Walk through the build, BIOS and test workflow",
                                symbol: "book", trailing: "chevron.right")
                }
                .accessibilityIdentifier("settings-intro")
            }
            CopperSectionTitle(title: "Local data")
            settingsPanel {
                Button(action: exportBackup) {
                    settingsRow("Export backup", detail: "Save builds, components and test reports to Files",
                                symbol: "square.and.arrow.up", trailing: "chevron.right")
                }
                .accessibilityIdentifier("settings-export")
                .disabled(preparingFile)
                divider
                Button {
                    importing = true
                } label: {
                    settingsRow("Restore backup", detail: "Load a BIOS Lab backup from Files",
                                symbol: "square.and.arrow.down", trailing: "chevron.right")
                }
                .accessibilityIdentifier("settings-import")
                .disabled(preparingFile)
                divider
                Button {
                    showReset = true
                } label: {
                    settingsRow("Reset local data", detail: "Delete saved builds, components and test reports",
                                symbol: "arrow.counterclockwise", trailing: "chevron.right", accent: CopperInk.red)
                }
                .accessibilityIdentifier("settings-reset")
            }
            CopperSectionTitle(title: "App Store & links")
            settingsPanel {
                Button {
                    requestReview()
                } label: {
                    settingsRow("Rate App", detail: "Request the App Store rating prompt",
                                symbol: "star", trailing: "chevron.right")
                }
                .accessibilityIdentifier("settings-rate")
                divider
                Link(destination: BIOSLabLinks.privacyAndContact) {
                    settingsRow("Privacy policy", detail: "privacypolicies.com",
                                symbol: "hand.raised", trailing: "arrow.up.right")
                }
                .accessibilityIdentifier("settings-privacy-link")
                divider
                Link(destination: BIOSLabLinks.privacyAndContact) {
                    settingsRow("Contact", detail: "privacypolicies.com",
                                symbol: "envelope", trailing: "arrow.up.right")
                }
                .accessibilityIdentifier("settings-contact-link")
            }
        }
        .confirmationDialog("Reset local data?", isPresented: $showReset, titleVisibility: .visible) {
            Button("Reset local data", role: .destructive) { session.eraseBench() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This deletes your builds, component catalog and test history from this device.")
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json], onCompletion: prepareRestore)
        .fileExporter(isPresented: $exporting, document: exportDocument, contentType: .json,
                      defaultFilename: "BIOS-Lab-backup") { result in
            if case .failure(let error) = result { fileMessage = error.localizedDescription }
        }
        .alert("Replace local data?", isPresented: $confirmRestore) {
            Button("Restore backup", role: .destructive) {
                if let pendingBackup { session.restoreBackup(pendingBackup) }
                pendingBackup = nil
            }
            Button("Cancel", role: .cancel) { pendingBackup = nil }
        } message: {
            if let pendingBackup {
                Text("This backup contains \(pendingBackup.rigs.count) builds, \(pendingBackup.catalog.parts.count) components and \(pendingBackup.reports.count) reports. Restoring replaces your current data.")
            }
        }
        .alert("File operation", isPresented: Binding(get: { fileMessage != nil }, set: { if !$0 { fileMessage = nil } })) {
            Button("OK", role: .cancel) { fileMessage = nil }
        } message: {
            Text(fileMessage ?? "")
        }
        .alert("Sample data", isPresented: Binding(get: { sampleDataMessage != nil }, set: { if !$0 { sampleDataMessage = nil } })) {
            Button("OK", role: .cancel) { sampleDataMessage = nil }
        } message: {
            Text(sampleDataMessage ?? "")
        }
    }

    private func loadSampleData() {
        switch session.loadSampleData() {
        case 0:
            sampleDataMessage = "The sample builds are already in your workspace."
        case 1:
            sampleDataMessage = "Added one sample build and its components."
        case let count:
            sampleDataMessage = "Added \(count) sample builds and their components."
        }
    }

    private func exportBackup() {
        preparingFile = true
        Task {
            defer { preparingFile = false }
            do {
                exportDocument = CopperExportFile(data: try await session.backup())
                exporting = true
            } catch {
                fileMessage = error.localizedDescription
            }
        }
    }

    private func prepareRestore(_ result: Result<URL, Error>) {
        preparingFile = true
        Task {
            defer { preparingFile = false }
            do {
                let url = try result.get()
                pendingBackup = try await Task.detached(priority: .utility) {
                    try CopperSession.readBackup(CopperExportFile.readBackup(at: url))
                }.value
                confirmRestore = true
            } catch {
                fileMessage = error.localizedDescription
            }
        }
    }

    private var divider: some View {
        Rectangle().fill(CopperInk.border).frame(height: 1)
            .padding(.leading, 60)
            .padding(.trailing, 14)
            .accessibilityHidden(true)
    }

    private var serverCard: some View {
        let host = session.backendOrigin?.host()
        return HStack(spacing: 13) {
            CopperIconTile(symbol: host == nil ? "iphone" : "network", color: CopperInk.mint, size: 44)
            VStack(alignment: .leading, spacing: 5) {
                Text("Bench server")
                    .font(.headline)
                    .foregroundStyle(CopperInk.chalk)
                Text(host ?? "On-device mode")
                    .font(.system(.footnote, design: .monospaced))
                    .foregroundStyle(host == nil ? CopperInk.silver : CopperInk.mint)
            }
            Spacer(minLength: 4)
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(CopperInk.mint)
                .accessibilityHidden(true)
        }
        .padding(15)
        .modifier(CopperPanel(accent: CopperInk.mint))
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private func settingsPanel<Rows: View>(@ViewBuilder _ rows: () -> Rows) -> some View {
        VStack(spacing: 0, content: rows)
            .modifier(CopperPanel())
    }

    private func settingsRow(_ title: String, detail: String, symbol: String,
                             trailing: String, accent: Color = CopperInk.lavender) -> some View {
        HStack(spacing: 12) {
            CopperIconTile(symbol: symbol, color: accent, size: 33)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.subheadline.weight(.semibold))
                    .foregroundStyle(accent == CopperInk.red ? CopperInk.red : CopperInk.chalk)
                Text(detail).font(.footnote).foregroundStyle(CopperInk.silver)
            }
            Spacer(minLength: 6)
            Image(systemName: trailing)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(CopperInk.mist)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .frame(minHeight: 55)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

struct CopperAboutView: View {
    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }

    var body: some View {
        CopperScroll {
            HStack(spacing: 13) {
                CopperMark(size: 54)
                VStack(alignment: .leading, spacing: 4) {
                    Text("BIOS Lab").font(.title2.bold())
                    CopperCaption(title: "Version \(version)", color: CopperInk.mint)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .modifier(CopperPanel())
            info("The model", "Compatibility checks use the component specifications you enter. Enter the manufacturer's socket, memory, port and power details for the parts you intend to use.")
            info("Power and heat", "Peak draw adds the component loads and a 15 W system allowance. The PSU target adds 25% headroom. Test Lab estimates temperature, throttling and errors from load, ambient temperature and the BIOS settings. Use manufacturer specifications for real purchases.")
            info("Local storage", "Your catalog, builds, BIOS settings and latest 30 diagnostic reports stay on this device. Use Settings to export a backup or clear local data.")
            NavigationLink(destination: CopperPrivacyView()) {
                Label("Data and privacy", systemImage: "hand.raised")
            }
            .buttonStyle(CopperSecondary())
        }
        .navigationTitle("About")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
    }

    private func info(_ heading: String, _ copy: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            CopperSectionTitle(title: heading)
            Text(copy)
                .font(.subheadline)
                .foregroundStyle(CopperInk.silver)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(15)
        .modifier(CopperPanel())
    }
}

struct CopperPrivacyView: View {
    var body: some View {
        CopperScroll {
            CopperSectionTitle(title: "How BIOS Lab uses data")
            VStack(alignment: .leading, spacing: 14) {
                Text("BIOS Lab uses no accounts, analytics, ads or in-app tracking.")
                Text("The app stores your onboarding preference, component catalog, builds, BIOS settings and diagnostic reports locally. You choose where backup and CSV files are saved. Settings → Reset local data removes your saved work.")
                Text("In server mode, compatibility checks and diagnostics send selected hardware specifications, BIOS settings, workload and ambient temperature to bios.bioslabapp.com over HTTPS. Requests exclude names, IDs, your catalog, saved reports and backups.")
                Text("The server processes these specifications for each request and does not store or log request bodies. Its host may process standard connection metadata. You can select on-device mode in Settings → Bench server.")
                Text("External links open in your browser. The destination’s privacy practices apply there. App Store ratings are handled by Apple.")
            }
            .font(.body)
            .foregroundStyle(CopperInk.silver)
            .fixedSize(horizontal: false, vertical: true)
            Link(destination: BIOSLabLinks.privacyAndContact) {
                Label("Read the privacy policy", systemImage: "arrow.up.right")
            }
            .buttonStyle(CopperSecondary())
        }
        .navigationTitle("Data and privacy")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
    }
}
