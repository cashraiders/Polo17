import Foundation

enum BootFormat: String, Codable, CaseIterable, Identifiable, Sendable {
    case uefi = "UEFI"
    case legacy = "Legacy"
    var id: Self { self }
}

enum BootPort: String, Codable, CaseIterable, Identifiable, Sendable {
    case primary = "Primary drive"
    case secondary = "Secondary drive"
    case usb = "USB device"
    var id: Self { self }
}

enum ClockProfile: String, Codable, CaseIterable, Identifiable, Sendable {
    case standard = "JEDEC"
    case rated = "Kit rated"
    case manual = "Manual"
    var id: Self { self }
}

enum FanCurve: String, Codable, CaseIterable, Identifiable, Sendable {
    case quiet = "Quiet"
    case balanced = "Balanced"
    case full = "Full speed"
    var id: Self { self }

    var cooling: Double {
        switch self {
        case .quiet: 0.62
        case .balanced: 0.85
        case .full: 1.13
        }
    }
}

enum BenchLoad: String, Codable, CaseIterable, Identifiable, Sendable {
    case idle = "Idle"
    case cpu = "CPU"
    case mixed = "Combined"
    var id: Self { self }

    var utilization: (cpu: Double, gpu: Double) {
        switch self {
        case .idle: (0.16, 0.10)
        case .cpu: (1, 0.16)
        case .mixed: (0.94, 0.95)
        }
    }
}

struct CopperFirmware: Codable, Equatable, Sendable {
    var bootFormat: BootFormat = .uefi
    var bootPriority: BootPort = .primary
    var fallback = true
    var usbPresent = false
    var clock: ClockProfile = .standard
    var manualRate = 5600
    var fan: FanCurve = .balanced
}

struct CopperRig: Codable, Equatable, Identifiable, Sendable {
    var id = UUID()
    var name: String
    var slots: [BenchSlot: String] = [:]
    var firmware = CopperFirmware()
    var ambient = 22
    var load: BenchLoad = .mixed
}

struct CopperAssembly: Sendable {
    var build: CopperRig
    let catalog: CopperCatalog

    var firmware: CopperFirmware { build.firmware }
    var ambient: Int { build.ambient }
    var load: BenchLoad { build.load }

    func part(_ slot: BenchSlot) -> CopperPart? {
        guard let id = build.slots[slot] else { return nil }
        return catalog.part(id: id, for: slot)
    }
}

enum BenchSeverity: String, Decodable, Sendable {
    case blocker = "Blocker"
    case warning = "Warning"
    case pass = "Pass"
}

struct BenchFinding: Identifiable, Decodable, Sendable {
    let id: String
    let severity: BenchSeverity
    let title: String
    let detail: String
}

struct BenchInspection: Decodable, Sendable {
    let findings: [BenchFinding]
    let peakWatts: Int
    let supplyWatts: Int

    var blockers: [BenchFinding] { findings.filter { $0.severity == .blocker } }
    var warnings: [BenchFinding] { findings.filter { $0.severity == .warning } }
    var recommendedWatts: Int { Self.recommendedWatts(for: peakWatts) }

    static func recommendedWatts(for peakWatts: Int) -> Int {
        ((peakWatts * 125 + 4999) / 5000) * 50
    }
    var status: String {
        if !blockers.isEmpty { return "Blocked" }
        return warnings.isEmpty ? "Ready" : "Caution"
    }
}

struct BenchBoot {
    let target: BootPort?
    let detail: String

    var title: String { target?.rawValue ?? "No boot target" }
}

struct BenchSample: Identifiable, Codable, Equatable, Sendable {
    let tick: Int
    let cpu: Double
    let gpu: Double?
    let cpuWatts: Double
    let gpuWatts: Double?
    let watts: Int
    let throttle: Bool
    let memoryErrors: Int
    var second: Double { Double(tick) / 2 }
    var id: Int { tick }

    var hasValidReadings: Bool {
        (0...300000).contains(cpu) && (0...3000).contains(cpuWatts) &&
        (gpu.map { (0...1000).contains($0) } ?? true) &&
        (gpuWatts.map { (0...3000).contains($0) } ?? true) &&
        (gpu == nil) == (gpuWatts == nil) && (0...21015).contains(watts) && (0...2000).contains(memoryErrors)
    }
}

struct BenchTrajectory: Decodable, Sendable {
    let samples: [BenchSample]
    let halt: String?
}

enum CopperPhysics {
    static let sampleTicks = 120
    static let thermalLimit = 90.0
    static let thermalCutoff = 105.0

    static func inspect(_ rig: CopperAssembly) -> BenchInspection {
        let hardware = CopperHardware(rig)
        let usage = hardware.drivePortUsage
        let peak = hardware.peakWatts
        let supply = hardware.supplyWatts
        var findings: [BenchFinding] = []
        func record(_ id: String, _ severity: BenchSeverity, _ title: String, _ detail: String) {
            findings.append(.init(id: id, severity: severity, title: title, detail: detail))
        }

        let missing = BenchSlot.allCases.filter { slot in
            if slot == .primary {
                return hardware.primary == nil && hardware.secondary == nil && !rig.firmware.usbPresent
            }
            return slot.required && rig.part(slot) == nil
        }
        for slot in missing {
            let detail = slot == .primary
                ? "Install either drive or attach a bootable USB device in Firmware."
                : "Choose a \(slot.title.lowercased()) on the Build tab."
            record("missing-\(slot.rawValue)", .blocker, "\(slot.title) missing", detail)
        }

        if let cpu = hardware.processor, case let .processor(socket, _, _) = cpu.spec {
            if !hardware.hasDisplay {
                record("display", .blocker, "Graphics card required", "\(cpu.name) requires a dedicated graphics card for display output.")
            }
            if case let .board(boardSocket, _, _, _, _) = hardware.board?.spec {
                if !hardware.socketMatches {
                    record("socket", .blocker, "Socket mismatch", "The CPU uses \(socket.rawValue). The board accepts \(boardSocket.rawValue). Replace either part.")
                } else {
                    record("socket", .pass, "Socket matched", "The CPU and motherboard both use \(socket.rawValue).")
                }
            }
            if case let .cooler(_, capacity) = hardware.cooler?.spec {
                if !hardware.coolerMountFits {
                    record("mount", .blocker, "Cooler mount mismatch", "The cooler has no mount for \(socket.rawValue).")
                } else if capacity < cpu.watts {
                    record("cooling", .warning, "Limited cooling capacity", "The \(cpu.watts) W CPU exceeds the \(capacity) W cooler class. Run a CPU load in Test Lab.")
                } else {
                    record("cooling", .pass, "Cooler fits the CPU", "\(capacity) W cooler class for a \(cpu.watts) W processor.")
                }
            }
        }

        if case let .board(_, boardBus, limit, nvme, sata) = hardware.board?.spec {
            if case let .memory(kitBus, _, _, _) = hardware.memory?.spec {
                if !hardware.memoryMatches {
                    record("memory", .blocker, "Memory generation mismatch", "The kit is \(kitBus.rawValue). This board requires \(boardBus.rawValue).")
                } else {
                    record("memory", .pass, "Memory generation matched", "The board and kit both use \(kitBus.rawValue). Board limit is \(limit) MT/s.")
                }
            }
            if !hardware.drivePortsFit {
                record("ports", .blocker, "Drive ports exhausted", "Selected \(usage.nvme) NVMe and \(usage.sata) SATA. The board has \(nvme) NVMe and \(sata) SATA.")
            } else if usage.nvme + usage.sata > 0 {
                record("ports", .pass, "Drive ports available", "\(usage.nvme) of \(nvme) NVMe and \(usage.sata) of \(sata) SATA used.")
            }
        }

        if supply > 0 && peak > 0 {
            if peak > supply {
                record("power", .warning, "Power supply overloaded", "\(peak) W modeled peak exceeds the \(supply) W supply. A heavy load can cut power.")
            } else if supply * 100 < peak * 125 {
                record("power", .warning, "Low power headroom", "\(supply - peak) W spare. The suggested margin is 25% above modeled peak.")
            } else {
                record("power", .pass, "Power headroom available", "\(supply - peak) W spare at modeled peak.")
            }
        }
        return BenchInspection(findings: findings, peakWatts: peak, supplyWatts: supply)
    }

    static func memoryRate(_ rig: CopperAssembly) -> Int? {
        guard case let .memory(_, _, base, rated) = rig.part(.memory)?.spec else { return nil }
        switch rig.firmware.clock {
        case .standard:
            if case let .board(_, _, limit, _, _) = rig.part(.board)?.spec,
               case let .processor(_, _, nominal) = rig.part(.processor)?.spec {
                return min(base, limit, nominal)
            }
            return base
        case .rated: return rated
        case .manual: return rig.firmware.manualRate
        }
    }

    private static func memoryCeilings(_ rig: CopperAssembly) -> (stable: Int, boot: Int)? {
        guard case let .processor(_, _, nominal) = rig.part(.processor)?.spec,
              case let .board(_, bus, limit, _, _) = rig.part(.board)?.spec,
              case let .memory(_, _, _, rated) = rig.part(.memory)?.spec else { return nil }
        let tuningMargin = bus == .ddr5 ? 1000 : 500
        let stable = min(rated, limit, nominal + tuningMargin)
        return (stable, min(limit + (bus == .ddr5 ? 600 : 400), stable + 1200))
    }

    static func memoryCondition(_ rig: CopperAssembly) -> (title: String, severity: BenchSeverity) {
        if case let .board(_, boardMemory, _, _, _) = rig.part(.board)?.spec,
           case let .memory(kitMemory, _, _, _) = rig.part(.memory)?.spec,
           boardMemory != kitMemory {
            return ("Memory generation mismatch", .blocker)
        }
        guard let rate = memoryRate(rig), let limits = memoryCeilings(rig) else { return ("Awaiting hardware", .warning) }
        if rate > limits.boot { return ("POST will fail", .blocker) }
        if rate > limits.stable { return ("Errors under load", .warning) }
        return ("Within model limits", .pass)
    }

    static func resolveBoot(_ rig: CopperAssembly) -> BenchBoot {
        let first = rig.firmware.bootPriority
        let candidates = [first] + (rig.firmware.fallback ? BootPort.allCases.filter { $0 != first } : [])
        for port in candidates {
            let available: Bool
            switch port {
            case .usb:
                available = rig.firmware.usbPresent
            case .primary, .secondary:
                if case let .drive(_, _, support) = rig.part(port == .primary ? .primary : .secondary)?.spec {
                    available = support.supports(rig.firmware.bootFormat)
                } else {
                    available = false
                }
            }
            if available {
                return .init(target: port, detail: port == first
                    ? "\(rig.firmware.bootFormat.rawValue) can boot from this device."
                    : "\(first.rawValue) is unavailable. Fallback selected \(port.rawValue.lowercased()).")
            }
        }
        return .init(target: nil, detail: "Check boot priority and the boot modes supported by the installed drives.")
    }

    static func trace(_ rig: CopperAssembly) -> BenchTrajectory {
        let inspection = inspect(rig)
        if !inspection.blockers.isEmpty {
            return .init(samples: [], halt: inspection.blockers.first?.title ?? "Hardware check blocked")
        }
        if memoryCondition(rig).severity == .blocker {
            return .init(samples: [], halt: "Memory training failed at \(memoryRate(rig) ?? 0) MT/s")
        }
        let boot = resolveBoot(rig)
        guard boot.target != nil else { return .init(samples: [], halt: boot.detail) }
        guard let processor = rig.part(.processor), let cooler = rig.part(.cooler),
              case let .cooler(_, coolerClass) = cooler.spec else {
            return .init(samples: [], halt: "Processor or cooler missing")
        }

        let graphics = rig.part(.graphics)
        let load = rig.load.utilization
        let wattsAtRest = inspection.peakWatts - processor.watts - (graphics?.watts ?? 0)
        let ambient = Double(rig.ambient)
        var cpu = ambient + 6
        var gpu = ambient + 4
        var samples: [BenchSample] = []
        var errors = 0
        var throttle = false
        var overloadSamples = 0
        let memoryMargin = (memoryRate(rig) ?? 0) - (memoryCeilings(rig)?.stable ?? 0)

        let cpuResponse = 1 - pow(0.82, 0.25)
        let gpuResponse = 1 - pow(0.86, 0.25)
        for tick in 0...sampleTicks {
            let second = Double(tick) / 2
            let ramp = 0.25 + 0.75 * min(1, second / 12)
            let cpuWatts = Double(processor.watts) * load.cpu * ramp * (throttle ? 0.72 : 1)
            let gpuWatts = Double(graphics?.watts ?? 0) * load.gpu * ramp
            let heatSoak = gpuWatts * 0.028
            let cpuTarget = ambient + 7 + heatSoak + 59 * cpuWatts / (Double(coolerClass) * rig.firmware.fan.cooling)
            let gpuTarget = ambient + 9 + 0.22 * gpuWatts + cpuWatts * 0.045
            if tick > 0 {
                cpu += (cpuTarget - cpu) * cpuResponse
                gpu += (gpuTarget - gpu) * gpuResponse
            }
            if cpu >= thermalLimit { throttle = true }
            if cpu < thermalLimit - 7 { throttle = false }
            let watts = wattsAtRest + Int((cpuWatts + gpuWatts).rounded())
            overloadSamples = watts > inspection.supplyWatts ? overloadSamples + 1 : 0
            if tick >= 20 && tick.isMultiple(of: 4) && memoryMargin > 0 && rig.load != .idle {
                errors += max(1, memoryMargin / 240)
            }
            samples.append(.init(tick: tick, cpu: cpu, gpu: graphics == nil ? nil : gpu,
                                 cpuWatts: cpuWatts, gpuWatts: graphics == nil ? nil : gpuWatts,
                                 watts: watts, throttle: throttle, memoryErrors: errors))
            if overloadSamples >= 8 { return .init(samples: samples, halt: "Power supply protection tripped") }
            if cpu >= thermalCutoff { return .init(samples: samples, halt: "CPU thermal cutoff at 105 °C") }
            if graphics != nil && gpu >= 110 { return .init(samples: samples, halt: "GPU thermal cutoff at 110 °C") }
        }
        return .init(samples: samples, halt: nil)
    }
}
