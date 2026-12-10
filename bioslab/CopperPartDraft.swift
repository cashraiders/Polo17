import Foundation

enum CopperInputIssue: LocalizedError {
    case invalid(String)

    var errorDescription: String? {
        switch self { case .invalid(let message): message }
    }
}

struct CopperPartDraft: Equatable {
    let slot: BenchSlot
    private let id: String

    var name = ""
    var draw = ""
    var socket = ""
    var mounts = ""
    var memory: MemoryBus?
    var memoryBase = ""
    var memoryLimit = ""
    var nvmeSlots = ""
    var sataPorts = ""
    var integratedGraphics = false
    var capacity = ""
    var ratedTransfer = ""
    var driveLink: DriveLink?
    var boot: DriveBootSupport?

    init(slot: BenchSlot, existing: CopperPart? = nil) {
        self.slot = slot.catalogSlot
        self.id = existing?.id ?? UUID().uuidString
        guard let existing else { return }
        name = existing.name
        draw = String(existing.watts)
        switch existing.spec {
        case let .processor(chip, integrated, base):
            socket = chip.rawValue
            integratedGraphics = integrated
            memoryBase = String(base)
        case let .board(chip, bus, limit, nvme, sata):
            socket = chip.rawValue
            memory = bus
            memoryLimit = String(limit)
            nvmeSlots = String(nvme)
            sataPorts = String(sata)
        case .graphics:
            break
        case let .memory(bus, size, base, rated):
            memory = bus
            capacity = String(size)
            memoryBase = String(base)
            ratedTransfer = String(rated)
        case let .drive(link, size, support):
            driveLink = link
            capacity = String(size)
            boot = support
        case let .supply(size):
            capacity = String(size)
        case let .cooler(sockets, thermalClass):
            mounts = sockets.map(\.rawValue).sorted().joined(separator: ", ")
            capacity = String(thermalClass)
        }
    }

    func validatedPart() throws -> CopperPart {
        let acceptedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !acceptedName.isEmpty, acceptedName.count <= 80 else {
            throw CopperInputIssue.invalid("Enter a component name between 1 and 80 characters.")
        }
        let watts = slot == .supply ? 0 : try number(draw, label: "Power draw", in: 0...3000)
        let spec: BenchSpec
        switch slot {
        case .processor:
            spec = try .processor(chipSocket(socket), integrated: integratedGraphics,
                                  memoryBase: number(memoryBase, label: "Memory controller speed", in: 400...16000))
        case .board:
            spec = try .board(chipSocket(socket), required(memory, label: "Memory generation"),
                              memoryLimit: number(memoryLimit, label: "Maximum memory speed", in: 400...16000),
                              nvmeSlots: number(nvmeSlots, label: "NVMe slots", in: 0...32),
                              sataPorts: number(sataPorts, label: "SATA ports", in: 0...32))
        case .graphics:
            spec = .graphics
        case .memory:
            let base = try number(memoryBase, label: "JEDEC speed", in: 400...16000)
            let rated = try number(ratedTransfer, label: "Rated speed", in: base...16000)
            spec = try .memory(required(memory, label: "Memory generation"),
                               capacity: number(capacity, label: "Memory capacity", in: 1...8192),
                               base: base, rated: rated)
        case .primary, .secondary:
            spec = try .drive(required(driveLink, label: "Drive interface"),
                              capacity: number(capacity, label: "Drive capacity", in: 1...1_000_000),
                              boot: required(boot, label: "Boot support"))
        case .supply:
            spec = try .supply(capacity: number(capacity, label: "Rated output", in: 1...10000))
        case .cooler:
            let sockets = try mounts.split(separator: ",", omittingEmptySubsequences: false)
                .map { try chipSocket(String($0)) }
            guard (1...24).contains(sockets.count) else {
                throw CopperInputIssue.invalid("Enter one to 24 cooler sockets, separated by commas.")
            }
            spec = try .cooler(Set(sockets), capacity: number(capacity, label: "Thermal class", in: 1...5000))
        }
        return CopperPart(id: id, name: acceptedName, watts: watts, spec: spec)
    }

    private func chipSocket(_ value: String) throws -> ChipSocket {
        let socket = ChipSocket(rawValue: value.trimmingCharacters(in: .whitespacesAndNewlines))
        guard !socket.key.isEmpty, socket.rawValue.count <= 32 else {
            throw CopperInputIssue.invalid("Enter a socket label between 1 and 32 characters.")
        }
        return socket
    }

    private func number(_ value: String, label: String, in bounds: ClosedRange<Int>) throws -> Int {
        guard let parsed = Int(value.trimmingCharacters(in: .whitespacesAndNewlines)), bounds.contains(parsed) else {
            throw CopperInputIssue.invalid("\(label) needs a whole number from \(bounds.lowerBound) to \(bounds.upperBound).")
        }
        return parsed
    }

    private func required<Value>(_ value: Value?, label: String) throws -> Value {
        guard let value else { throw CopperInputIssue.invalid("Choose a value for \(label.lowercased()).") }
        return value
    }
}
