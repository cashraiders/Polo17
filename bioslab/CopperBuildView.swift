import SwiftUI

struct CopperBuildView: View {
    let session: CopperSession
    let coordinator: CopperCoordinator

    var body: some View {
        CopperScroll {
            CopperHeader(title: "Build bench", subtitle: "Assemble a PC and check how its parts fit.") {
                Button {
                    coordinator.sheet = .library
                } label: {
                    Label("Builds", systemImage: "square.stack")
                        .font(.system(.footnote, weight: .semibold))
                        .padding(.horizontal, 12)
                        .frame(minHeight: 44)
                        .background(CopperInk.mint.opacity(0.09), in: Capsule())
                        .overlay {
                            Capsule().strokeBorder(CopperInk.mint.opacity(0.23))
                        }
                }
                .foregroundStyle(CopperInk.mint)
                .accessibilityIdentifier("open-builds")
            }
            if session.hasMigrationNotice {
                VStack(alignment: .leading, spacing: 9) {
                    Text("Add your components")
                        .font(.headline)
                    Text("Your saved build names and settings were carried over. Refill the component slots from your own catalog.")
                        .font(.footnote)
                        .foregroundStyle(CopperInk.silver)
                    Button("Got it") { session.dismissMigrationNotice() }
                        .font(.subheadline.weight(.semibold))
                        .frame(minHeight: 44)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(15)
                .modifier(CopperPanel())
            }

            if let assembly = session.assembly {
                benchOverview(assembly)
                VStack(alignment: .leading, spacing: 11) {
                    CopperSectionTitle(title: "Components")
                    VStack(spacing: 0) {
                        ForEach(BenchSlot.allCases) { slot in
                            Button {
                                coordinator.sheet = .rack(slot)
                            } label: {
                                slotRow(slot)
                            }
                            .accessibilityIdentifier("slot-\(slot.rawValue)")
                            if slot != BenchSlot.allCases.last {
                                Rectangle()
                                    .fill(CopperInk.border)
                                    .frame(height: 1)
                                    .padding(.leading, 66)
                                    .padding(.trailing, 15)
                                    .accessibilityHidden(true)
                            }
                        }
                    }
                    .modifier(CopperPanel())
                }
            } else {
                emptyWorkbench
            }
        }
    }

    private var emptyWorkbench: some View {
        VStack(alignment: .leading, spacing: 16) {
            CircuitEtching(signal: CopperInk.mint, installed: 0)
                .frame(height: 154)
                .frame(maxWidth: .infinity)
                .background {
                    RadialGradient(colors: [CopperInk.mint.opacity(0.12), .clear],
                                   center: .center, startRadius: 16, endRadius: 124)
                }
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                Text("Start your first build")
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                Text("Name a build, then add your own processor, memory, storage and other parts.")
                    .font(.subheadline)
                    .foregroundStyle(CopperInk.silver)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button {
                coordinator.sheet = .library
            } label: {
                Label("Create a build", systemImage: "plus")
            }
            .buttonStyle(CopperPrimary())
            .accessibilityIdentifier("empty-create-build")
        }
        .padding(16)
        .modifier(CopperPanel(accent: CopperInk.mint))
    }

    private func benchOverview(_ assembly: CopperAssembly) -> some View {
        let installed = BenchSlot.allCases.filter { assembly.part($0) != nil }.count
        let peak = CopperHardware(assembly).peakWatts
        let target = BenchInspection.recommendedWatts(for: peak)
        let useServer = session.backendOrigin != nil
        return VStack(alignment: .leading, spacing: 14) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    benchIdentity(name: assembly.build.name, useServer: useServer)
                        .frame(minWidth: 130, alignment: .leading)
                    Spacer(minLength: 0)
                    CircuitEtching(signal: CopperInk.mint, installed: installed)
                        .frame(width: 124, height: 124)
                }
                VStack(alignment: .leading, spacing: 6) {
                    benchIdentity(name: assembly.build.name, useServer: useServer)
                    CircuitEtching(signal: CopperInk.mint, installed: installed)
                        .frame(height: 125)
                }
            }
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 6) {
                    buildMetric("Peak estimate", "\(peak) W", icon: "bolt", color: CopperInk.mint)
                    buildMetric("PSU target", "\(target) W", icon: "powerplug")
                    buildMetric("Installed", "\(installed)/\(BenchSlot.allCases.count)", icon: "square.grid.2x2")
                }
                VStack(alignment: .leading, spacing: 10) {
                    buildMetric("Peak estimate", "\(peak) W", icon: "bolt", color: CopperInk.mint)
                    buildMetric("PSU target", "\(target) W", icon: "powerplug")
                    buildMetric("Installed", "\(installed)/\(BenchSlot.allCases.count)", icon: "square.grid.2x2")
                }
            }
            Button {
                coordinator.sheet = .findings
            } label: {
                Label("Run compatibility check", systemImage: "checkmark.shield")
            }
            .buttonStyle(CopperPrimary())
            .accessibilityIdentifier("check-build")
        }
        .padding(16)
        .background {
            LinearGradient(colors: [CopperInk.elevated, CopperInk.deep],
                           startPoint: .topTrailing, endPoint: .bottomLeading)
            .clipShape(RoundedRectangle(cornerRadius: CopperMeasure.panelRadius))
        }
        .overlay {
            RoundedRectangle(cornerRadius: CopperMeasure.panelRadius)
                .strokeBorder(CopperInk.mint.opacity(0.24))
                .allowsHitTesting(false)
        }
    }

    private func benchIdentity(name: String, useServer: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            CopperCaption(title: "Active build", color: CopperInk.silver)
            Text(name)
                .font(.system(.title2, weight: .bold))
                .tracking(-0.4)
                .foregroundStyle(CopperInk.chalk)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            CopperStatus(title: useServer ? "Server check" : "On-device check",
                         color: useServer ? CopperInk.mint : CopperInk.lavender,
                         symbol: useServer ? "network" : "iphone")
        }
    }

    private func buildMetric(_ title: String, _ value: String, icon: String, color: Color = CopperInk.chalk) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Label(title, systemImage: icon)
                .font(.caption2.weight(.medium))
                .foregroundStyle(CopperInk.silver)
            Text(value)
                .font(.system(.subheadline, design: .monospaced, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(color)
        }
        .fixedSize(horizontal: true, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 9)
        .padding(.vertical, 8)
        .background(CopperInk.shade.opacity(0.44), in: RoundedRectangle(cornerRadius: 10))
        .accessibilityElement(children: .combine)
    }

    private func slotRow(_ slot: BenchSlot) -> some View {
        let part = session.part(slot)
        let tint = slot == .supply || slot == .cooler ? CopperInk.copper : CopperInk.mint
        return HStack(spacing: 12) {
            Image(systemName: slot.symbol)
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(part == nil ? CopperInk.mist : tint)
                .frame(width: 37, height: 37)
                .background(tint.opacity(part == nil ? 0.06 : 0.13), in: RoundedRectangle(cornerRadius: 11))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(slot.title)
                    .font(.caption)
                    .foregroundStyle(CopperInk.silver)
                Text(part?.name ?? "Select component")
                    .font(.system(.subheadline, weight: .semibold))
                    .foregroundStyle(part == nil ? CopperInk.silver : CopperInk.chalk)
            }
            Spacer(minLength: 4)
            Image(systemName: part == nil ? "plus.circle" : "chevron.right")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(part == nil ? tint : CopperInk.mist)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 10)
        .frame(minHeight: 60)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

struct CopperSheetFrame<Body: View>: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    var spacing: CGFloat = 19
    @ViewBuilder let content: Body

    var body: some View {
        NavigationStack {
            CopperScroll(spacing: spacing) { content }
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }
                    }
                }
        }
        .preferredColorScheme(.dark)
        .tint(CopperInk.mint)
    }
}

struct CopperFindingsView: View {
    private enum LoadState {
        case loading
        case loaded(BenchInspection, CopperCalculationSource)
        case failed(String)
    }

    let session: CopperSession
    let coordinator: CopperCoordinator
    @State private var state: LoadState = .loading
    @State private var attempt = 0

    var body: some View {
        CopperSheetFrame(title: "Compatibility") {
            switch state {
            case .loaded(let report, let source):
                findings(report, source: source)
            case .loading:
                ProgressView(session.backendOrigin == nil ? "Checking compatibility" : "Checking on server")
                    .foregroundStyle(CopperInk.silver)
                    .padding(16)
            case .failed(let reason):
                CopperEmptyState(title: "Compatibility check unavailable", detail: reason,
                                 symbol: "exclamationmark.shield", accent: CopperInk.red)
                    .accessibilityIdentifier("inspection-failure")
                Button {
                    state = .loading
                    attempt += 1
                } label: {
                    Label("Try again", systemImage: "arrow.clockwise")
                }
                .buttonStyle(CopperPrimary())
            }
        }
        .task(id: attempt) {
            do {
                let result = try await session.checkCompatibility()
                guard !Task.isCancelled else { return }
                if let (report, source) = result {
                    state = .loaded(report, source)
                } else {
                    state = .failed("Select a build and try again.")
                }
            } catch {
                guard !Task.isCancelled else { return }
                state = .failed(CopperBackendError.message(for: error))
            }
        }
    }

    @ViewBuilder private func findings(_ report: BenchInspection, source: CopperCalculationSource) -> some View {
        let blockers = report.blockers.count
        let warnings = report.warnings.count
        let level: BenchSeverity = blockers > 0 ? .blocker : warnings > 0 ? .warning : .pass
        let tint = CopperInk.signal(level)
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                CopperIconTile(symbol: blockers > 0 ? "xmark.shield" : "checkmark.shield", color: tint, size: 37)
                VStack(alignment: .leading, spacing: 4) {
                    CopperSectionTitle(title: report.status)
                    Text(source.title)
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(CopperInk.silver)
                        .accessibilityIdentifier("inspection-source")
                }
            }
            Text("\(blockers) \(blockers == 1 ? "blocker" : "blockers") · \(warnings) \(warnings == 1 ? "warning" : "warnings")")
                .font(.subheadline)
                .foregroundStyle(CopperInk.silver)
            Text("Modeled peak \(report.peakWatts) W · Installed PSU \(report.supplyWatts) W")
                .font(.system(.footnote, design: .monospaced))
                .foregroundStyle(CopperInk.mint)
            Text("The PSU target adds 25% to the estimate and rounds up to the next 50 W.")
                .font(.footnote)
                .foregroundStyle(CopperInk.silver)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .modifier(CopperPanel(accent: tint))
        if report.blockers.isEmpty {
            Button {
                coordinator.open(.firmware)
            } label: {
                Label("Continue to firmware", systemImage: "arrow.right")
            }
            .buttonStyle(CopperPrimary())
            .accessibilityIdentifier("continue-firmware")
        }
        ForEach(report.blockers + report.warnings + report.findings.filter { $0.severity == .pass }) { finding in
            findingRow(finding)
        }
    }

    private func findingRow(_ finding: BenchFinding) -> some View {
        HStack(alignment: .top, spacing: 12) {
            CopperIconTile(symbol: finding.severity == .blocker ? "xmark.octagon" :
                           finding.severity == .warning ? "exclamationmark.triangle" : "checkmark.circle",
                           color: CopperInk.signal(finding.severity), size: 34)
            VStack(alignment: .leading, spacing: 5) {
                CopperCaption(title: finding.severity.rawValue, color: CopperInk.signal(finding.severity))
                Text(finding.title)
                    .font(.headline)
                    .foregroundStyle(CopperInk.chalk)
                Text(finding.detail)
                    .font(.footnote)
                    .foregroundStyle(CopperInk.silver)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .modifier(CopperPanel())
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("finding-\(finding.id)")
    }
}

struct CopperLibraryView: View {
    let session: CopperSession
    @Environment(\.dismiss) private var dismiss
    @State private var editing: CopperRig?
    @State private var removing: CopperRig?
    @State private var newName = ""
    @State private var buildName = ""
    @State private var showRename = false
    @State private var showRemoval = false

    var body: some View {
        CopperSheetFrame(title: "Saved builds") {
            CopperSectionTitle(title: "On this device", detail: "\(session.rigs.count) saved")
            ForEach(session.rigs) { rig in
                savedRow(rig)
            }
            CopperSectionTitle(title: "New build")
            VStack(alignment: .leading, spacing: 10) {
                TextField("Build name", text: $buildName)
                    .textFieldStyle(.roundedBorder)
                    .submitLabel(.go)
                    .onSubmit(createBuild)
                    .accessibilityIdentifier("new-build-name")
                Button(action: createBuild) {
                    Label("Create build", systemImage: "plus")
                }
                .buttonStyle(CopperPrimary())
                .disabled(buildName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .accessibilityIdentifier("save-build")
            }
            .padding(14)
            .modifier(CopperPanel())
        }
        .alert("Rename build", isPresented: $showRename) {
            TextField("Build name", text: $newName)
            Button("Save") {
                if let editing { session.rename(editing.id, to: newName) }
            }
            .disabled(newName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            Button("Cancel", role: .cancel) {}
        }
        .confirmationDialog("Delete this build?", isPresented: $showRemoval, titleVisibility: .visible) {
            Button("Delete build", role: .destructive) {
                if let removing { session.remove(removing.id) }
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    private func createBuild() {
        guard !buildName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        session.addBuild(named: buildName)
        dismiss()
    }

    private func savedRow(_ rig: CopperRig) -> some View {
        HStack {
            Button {
                session.activate(rig.id)
                dismiss()
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: session.rig?.id == rig.id ? "checkmark.circle.fill" : "cpu")
                        .foregroundStyle(CopperInk.mint)
                        .accessibilityHidden(true)
                    Text(rig.name)
                        .font(.headline)
                        .foregroundStyle(CopperInk.chalk)
                    Spacer(minLength: 0)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .accessibilityAddTraits(session.rig?.id == rig.id ? [.isSelected] : [])
            Menu {
                Button("Rename", systemImage: "pencil") {
                    editing = rig
                    newName = rig.name
                    showRename = true
                }
                Button("Duplicate", systemImage: "plus.square.on.square") {
                    session.duplicate(rig)
                    dismiss()
                }
                Button("Delete", systemImage: "trash", role: .destructive) {
                    removing = rig
                    showRemoval = true
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.headline)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Actions for \(rig.name)")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .modifier(CopperPanel())
    }
}
