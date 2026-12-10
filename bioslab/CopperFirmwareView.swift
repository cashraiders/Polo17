import SwiftUI

struct CopperChoiceStrip<Choice: Hashable & RawRepresentable>: View where Choice.RawValue == String {
    let title: String
    let choices: [Choice]
    let selection: Choice
    var accent = CopperInk.mint
    let select: (Choice) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(CopperInk.chalk)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 6) {
                    ForEach(choices, id: \.self) { choice in
                        option(choice)
                    }
                }
                VStack(spacing: 6) {
                    ForEach(choices, id: \.self) { choice in
                        option(choice)
                    }
                }
            }
        }
    }

    private func option(_ choice: Choice) -> some View {
        let chosen = selection == choice
        return Button {
            select(choice)
        } label: {
            Text(choice.rawValue)
                .font(.footnote.weight(.semibold))
                .fixedSize(horizontal: true, vertical: false)
                .padding(.horizontal, 10)
                .frame(maxWidth: .infinity, minHeight: 44)
                .foregroundStyle(chosen ? accent : CopperInk.silver)
                .background(chosen ? accent.opacity(0.13) : CopperInk.deep,
                            in: RoundedRectangle(cornerRadius: 10))
                .overlay {
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(chosen ? accent.opacity(0.58) : CopperInk.border.opacity(0.7))
                        .allowsHitTesting(false)
                }
        }
        .accessibilityAddTraits(chosen ? [.isSelected] : [])
    }
}

struct CopperFirmwareView: View {
    let session: CopperSession
    let coordinator: CopperCoordinator
    @State private var showRestore = false

    var body: some View {
        CopperScroll(accent: CopperInk.lavender) {
            CopperHeader(title: "Virtual BIOS", subtitle: "Set the boot path, memory speed and fan curve.", accent: CopperInk.lavender) {
                EmptyView()
            }
            if let assembly = session.assembly {
                ignitionPanel(assembly)
                clockPanel(assembly)
                coolingPanel(assembly)
                Button {
                    coordinator.open(.lab)
                } label: {
                    Label("Open Test Lab", systemImage: "waveform.path")
                }
                .buttonStyle(CopperPrimary(fill: CopperInk.lavender))
                Button {
                    showRestore = true
                } label: {
                    Label("Restore BIOS defaults", systemImage: "arrow.counterclockwise")
                }
                .buttonStyle(CopperSecondary(color: CopperInk.lavender))
            } else {
                CopperEmptyState(title: "Create a build first",
                                 detail: "BIOS settings are saved with each build you create.",
                                 symbol: "slider.horizontal.3", accent: CopperInk.lavender)
                Button {
                    coordinator.open(.build)
                } label: {
                    Label("Open Build", systemImage: "arrow.right")
                }
                .buttonStyle(CopperPrimary(fill: CopperInk.lavender))
            }
        }
        .confirmationDialog("Restore BIOS defaults?", isPresented: $showRestore, titleVisibility: .visible) {
            Button("Restore defaults", role: .destructive) { session.restoreFirmware() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Restore boot, memory and cooling settings for this build.")
        }
    }

    private func ignitionPanel(_ assembly: CopperAssembly) -> some View {
        let firmware = assembly.firmware
        let boot = CopperPhysics.resolveBoot(assembly)
        return VStack(alignment: .leading, spacing: 13) {
            panelLabel("Boot sequence", symbol: "arrow.up.forward.app", color: CopperInk.mint)
            CopperChoiceStrip(title: "Boot mode", choices: BootFormat.allCases, selection: firmware.bootFormat,
                              accent: CopperInk.mint) {
                session.tune(\.bootFormat, to: $0)
            }
            Menu {
                Picker("First boot device", selection: switchFor(\.bootPriority)) {
                    ForEach(BootPort.allCases) { port in
                        Text(port.rawValue).tag(port)
                    }
                }
            } label: {
                HStack {
                    Text("First boot device").foregroundStyle(CopperInk.chalk)
                    Spacer(minLength: 8)
                    HStack(spacing: 5) {
                        Text(firmware.bootPriority.rawValue)
                        Image(systemName: "chevron.up.chevron.down").font(.caption2.weight(.semibold))
                    }
                    .foregroundStyle(CopperInk.mint)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 7)
                    .background(CopperInk.mint.opacity(0.09), in: Capsule())
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .font(.subheadline.weight(.semibold))
            .accessibilityIdentifier("boot-device")
            Toggle("Try other devices if boot fails", isOn: switchFor(\.fallback))
                .frame(minHeight: 44)
                .accessibilityIdentifier("boot-fallback")
            Toggle("Attach bootable USB device", isOn: switchFor(\.usbPresent))
                .frame(minHeight: 44)
                .accessibilityIdentifier("boot-usb")
            terminalLine(title: boot.title, detail: boot.detail,
                         severity: boot.target == nil ? .blocker : .pass)
        }
        .font(.subheadline)
        .padding(15)
        .modifier(CopperPanel(accent: CopperInk.mint))
    }

    private func clockPanel(_ assembly: CopperAssembly) -> some View {
        let firmware = assembly.firmware
        let condition = CopperPhysics.memoryCondition(assembly)
        let rate = CopperPhysics.memoryRate(assembly).map { "\($0) MT/s" } ?? "Memory not installed"
        return VStack(alignment: .leading, spacing: 13) {
            panelLabel("Memory training", symbol: "memorychip", color: CopperInk.lavender)
            CopperChoiceStrip(title: "Speed profile", choices: ClockProfile.allCases,
                              selection: firmware.clock, accent: CopperInk.lavender) {
                session.tune(\.clock, to: $0)
            }
            if firmware.clock == .manual {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Manual transfer rate")
                        .font(.subheadline.weight(.semibold))
                    Slider(value: Binding(get: { Double(session.rig?.firmware.manualRate ?? firmware.manualRate) },
                                          set: { session.tune(\.manualRate, to: Int($0)) }),
                           in: 400...16000, step: 100)
                        .tint(CopperInk.lavender)
                        .accessibilityLabel("Manual transfer rate")
                        .accessibilityValue("\(firmware.manualRate) MT/s")
                }
            }
            terminalLine(title: rate, detail: condition.title, severity: condition.severity)
                .accessibilityIdentifier("clock-result")
        }
        .padding(15)
        .modifier(CopperPanel(accent: CopperInk.lavender))
    }

    private func coolingPanel(_ assembly: CopperAssembly) -> some View {
        let firmware = assembly.firmware
        let description: String
        switch firmware.fan {
        case .quiet: description = "Lower fan speed. Processor temperature rises faster under sustained load."
        case .balanced: description = "Moderate fan speed for sustained workloads."
        case .full: description = "Maximum fan speed. The cooler removes heat fastest at this setting."
        }
        return VStack(alignment: .leading, spacing: 13) {
            panelLabel("Cooling policy", symbol: "fan", color: CopperInk.copper)
            CopperChoiceStrip(title: "Fan curve", choices: FanCurve.allCases,
                              selection: firmware.fan, accent: CopperInk.copper) {
                session.tune(\.fan, to: $0)
            }
            HStack(alignment: .center, spacing: 10) {
                Image(systemName: "wind")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(CopperInk.copper)
                    .accessibilityHidden(true)
                Text(description)
                    .font(.footnote)
                    .foregroundStyle(CopperInk.silver)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(11)
            .background(CopperInk.shade.opacity(0.47), in: RoundedRectangle(cornerRadius: 11))
        }
        .padding(15)
        .modifier(CopperPanel(accent: CopperInk.copper))
    }

    private func switchFor<Value>(_ key: WritableKeyPath<CopperFirmware, Value>) -> Binding<Value> {
        Binding(get: { (session.rig?.firmware ?? CopperFirmware())[keyPath: key] },
                set: { session.tune(key, to: $0) })
    }

    private func panelLabel(_ title: String, symbol: String, color: Color) -> some View {
        HStack(spacing: 10) {
            CopperIconTile(symbol: symbol, color: color, size: 34)
            Text(title)
                .font(.system(.title3, weight: .bold))
                .foregroundStyle(CopperInk.chalk)
        }
        .accessibilityAddTraits(.isHeader)
    }

    private func terminalLine(title: String, detail: String, severity: BenchSeverity) -> some View {
        let tint = CopperInk.signal(severity)
        return HStack(alignment: .top, spacing: 9) {
            Image(systemName: severity == .pass ? "arrow.right.circle" : "exclamationmark.circle")
                .foregroundStyle(tint)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(.footnote, design: .monospaced, weight: .bold))
                    .foregroundStyle(tint)
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(CopperInk.silver)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(11)
        .background(tint.opacity(0.07), in: RoundedRectangle(cornerRadius: 11))
        .overlay {
            RoundedRectangle(cornerRadius: 11)
                .strokeBorder(tint.opacity(0.20))
                .allowsHitTesting(false)
        }
        .accessibilityElement(children: .combine)
    }
}
