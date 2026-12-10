import Foundation

enum BenchSlot: String, CaseIterable, Codable, Identifiable, Sendable {
    case processor, board, graphics, memory, primary, secondary, supply, cooler

    var id: Self { self }
    var catalogSlot: Self { self == .secondary ? .primary : self }
    static let catalogSlots = allCases.filter { $0 != .secondary }

    var title: String {
        switch self {
        case .processor: "Processor"
        case .board: "Motherboard"
        case .graphics: "Graphics card"
        case .memory: "Memory kit"
        case .primary: "Primary drive"
        case .secondary: "Secondary drive"
        case .supply: "Power supply"
        case .cooler: "CPU cooler"
        }
    }

    var catalogTitle: String { catalogSlot == .primary ? "Storage drives" : title }

    var symbol: String {
        switch self {
        case .processor: "cpu"
        case .board: "square.grid.3x3"
        case .graphics: "rectangle.connected.to.line.below"
        case .memory: "memorychip"
        case .primary: "internaldrive"
        case .secondary: "internaldrive.fill"
        case .supply: "bolt"
        case .cooler: "fan"
        }
    }

    var required: Bool { self != .graphics && self != .secondary }
}

struct ChipSocket: Codable, Hashable, Sendable {
    let rawValue: String

    var key: String { rawValue.uppercased().filter { $0.isLetter || $0.isNumber } }

    static func == (left: Self, right: Self) -> Bool { left.key == right.key }

    func hash(into hasher: inout Hasher) { hasher.combine(key) }
}

enum MemoryBus: String, Codable, CaseIterable, Identifiable, Sendable {
    case ddr3 = "DDR3"
    case ddr4 = "DDR4"
    case ddr5 = "DDR5"

    var id: Self { self }
}

enum DriveLink: String, Codable, CaseIterable, Identifiable, Sendable {
    case nvme = "NVMe"
    case sata = "SATA"

    var id: Self { self }
}

enum DriveBootSupport: String, Codable, CaseIterable, Identifiable, Sendable {
    case dataOnly = "Data only"
    case uefi = "UEFI only"
    case legacy = "Legacy only"
    case both = "UEFI and Legacy"

    var id: Self { self }

    func supports(_ mode: BootFormat) -> Bool {
        self == .both || (self == .uefi && mode == .uefi) || (self == .legacy && mode == .legacy)
    }
}

enum BenchSpec: Codable, Equatable, Sendable {
    case processor(ChipSocket, integrated: Bool, memoryBase: Int)
    case board(ChipSocket, MemoryBus, memoryLimit: Int, nvmeSlots: Int, sataPorts: Int)
    case graphics
    case memory(MemoryBus, capacity: Int, base: Int, rated: Int)
    case drive(DriveLink, capacity: Int, boot: DriveBootSupport)
    case supply(capacity: Int)
    case cooler(Set<ChipSocket>, capacity: Int)

    var slot: BenchSlot {
        switch self {
        case .processor: .processor
        case .board: .board
        case .graphics: .graphics
        case .memory: .memory
        case .drive: .primary
        case .supply: .supply
        case .cooler: .cooler
        }
    }
}

struct CopperPart: Identifiable, Codable, Equatable, Sendable {
    let id: String
    let name: String
    let watts: Int
    let spec: BenchSpec

    var detail: String {
        switch spec {
        case let .processor(socket, integrated, memoryBase):
            "\(socket.rawValue) · \(watts) W · \(memoryBase) MT/s · \(integrated ? "iGPU" : "discrete GPU required")"
        case let .board(socket, memory, limit, nvme, sata):
            "\(socket.rawValue) · \(memory.rawValue) up to \(limit) MT/s · \(nvme) NVMe / \(sata) SATA · \(watts) W"
        case .graphics:
            "\(watts) W peak draw"
        case let .memory(memory, capacity, base, rated):
            "\(capacity) GB · \(memory.rawValue) · \(base) / \(rated) MT/s · \(watts) W"
        case let .drive(link, capacity, boot):
            "\(capacity.formatted()) GB · \(link.rawValue) · \(watts) W · \(boot.rawValue)"
        case let .supply(capacity):
            "\(capacity) W rated output"
        case let .cooler(sockets, capacity):
            "\(capacity) W thermal class · \(watts) W draw · \(sockets.map(\.rawValue).sorted().joined(separator: " / "))"
        }
    }
}

struct CopperCatalog: Codable, Equatable, Sendable {
    private(set) var parts: [String: CopperPart] = [:]

    var countsBySlot: [BenchSlot: Int] {
        parts.values.reduce(into: [:]) { $0[$1.spec.slot, default: 0] += 1 }
    }

    func part(id: String, for slot: BenchSlot) -> CopperPart? {
        guard let part = parts[id], part.spec.slot == slot.catalogSlot else { return nil }
        return part
    }

    mutating func save(_ part: CopperPart) { parts[part.id] = part }

    mutating func remove(_ id: String) { parts.removeValue(forKey: id) }

    func shelf(for slot: BenchSlot) -> CopperCatalogShelf {
        CopperCatalogShelf(parts.values.filter { $0.spec.slot == slot.catalogSlot })
    }
}

struct CopperCatalogShelf {
    struct Entry: Identifiable {
        let part: CopperPart
        let detail: String
        let searchText: String

        var id: String { part.id }

        init(_ part: CopperPart) {
            self.part = part
            detail = part.detail
            searchText = "\(part.name) \(detail)"
        }
    }

    let entries: [Entry]

    init(_ parts: [CopperPart]) {
        entries = parts.sorted {
            let order = $0.name.localizedStandardCompare($1.name)
            return order == .orderedSame ? $0.id < $1.id : order == .orderedAscending
        }.map(Entry.init)
    }

    func search(_ query: String, in slot: BenchSlot, compatibleWith hardware: CopperHardware?) -> [Entry] {
        let tokens = query.split(whereSeparator: \.isWhitespace).map(String.init)
        if tokens.isEmpty && hardware == nil { return entries }
        return entries.filter { entry in
            guard tokens.allSatisfy({ entry.searchText.localizedStandardContains($0) }) else { return false }
            return hardware?.canFit(entry.part, to: slot) ?? true
        }
    }
}
