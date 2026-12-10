import SwiftUI

struct CopperBackendSettings: View {
    let session: CopperSession

    @State private var isCheckingConnection = false
    @State private var failure: String?
    @State private var verified = false

    var body: some View {
        CopperScroll {
            connectionSummary

            VStack(alignment: .leading, spacing: 13) {
                CopperSectionTitle(title: "Server connection")
                if isCheckingConnection {
                    ProgressView("Checking connection")
                        .foregroundStyle(CopperInk.silver)
                } else if let failure {
                    Text(failure).font(.footnote).foregroundStyle(CopperInk.red)
                        .accessibilityIdentifier("backend-failure")
                } else if verified {
                    Label("Connection verified", systemImage: "checkmark.circle")
                        .font(.footnote)
                        .foregroundStyle(CopperInk.mint)
                        .accessibilityIdentifier("backend-verified")
                }

                Button {
                    verified = false
                    failure = nil
                    isCheckingConnection = true
                } label: {
                    Label(session.backendOrigin == nil ? "Connect to server" : "Check connection", systemImage: "network")
                }
                .buttonStyle(CopperPrimary())
                .disabled(isCheckingConnection)
                .accessibilityIdentifier("backend-connect")

                if session.backendOrigin != nil {
                    Button {
                        isCheckingConnection = false
                        session.setServerEnabled(false)
                        verified = false
                        failure = nil
                    } label: {
                        Label("Use on-device mode", systemImage: "iphone")
                    }
                    .buttonStyle(CopperSecondary(color: CopperInk.copper))
                    .accessibilityIdentifier("backend-disconnect")
                }
            }
            .padding(15)
            .modifier(CopperPanel())

            Label("Your build names, saved builds and reports stay on this device.", systemImage: "lock")
                .font(.footnote)
                .foregroundStyle(CopperInk.silver)
                .fixedSize(horizontal: false, vertical: true)
        }
        .navigationTitle("Bench server")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .onDisappear { isCheckingConnection = false }
        .task(id: isCheckingConnection) {
            guard isCheckingConnection else { return }
            await verify()
        }
    }

    private var connectionSummary: some View {
        let origin = session.backendOrigin
        let accent = origin == nil ? CopperInk.lavender : CopperInk.mint
        return VStack(alignment: .leading, spacing: 11) {
            CopperIconTile(symbol: origin == nil ? "iphone" : "network", color: accent, size: 44)
            Text(origin == nil ? "On-device mode" : "Server configured")
                .font(.title2.bold())
                .foregroundStyle(CopperInk.chalk)
                .accessibilityAddTraits(.isHeader)
            Text(CopperBackend.defaultOrigin.absoluteString)
                .font(.system(.footnote, design: .monospaced))
                .foregroundStyle(accent)
                .textSelection(.enabled)
            Text("Server mode sends your selected specs to BIOS Lab for compatibility checks and diagnostics.")
                .font(.subheadline)
                .foregroundStyle(CopperInk.silver)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(15)
        .modifier(CopperPanel(accent: accent))
    }

    private func verify() async {
        do {
            try await CopperBackend().verify()
            try Task.checkCancellation()
            guard isCheckingConnection else { return }
            session.setServerEnabled(true)
            verified = true
        } catch {
            guard !Task.isCancelled, isCheckingConnection else { return }
            failure = CopperBackendError.message(for: error)
        }
        isCheckingConnection = false
    }
}
