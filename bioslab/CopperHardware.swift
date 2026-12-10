struct CopperHardware {
    var processor: CopperPart?
    var board: CopperPart?
    var graphics: CopperPart?
    var memory: CopperPart?
    var primary: CopperPart?
    var secondary: CopperPart?
    var supply: CopperPart?
    var cooler: CopperPart?

    init(_ assembly: CopperAssembly) {
        processor = assembly.part(.processor)
        board = assembly.part(.board)
        graphics = assembly.part(.graphics)
        memory = assembly.part(.memory)
        primary = assembly.part(.primary)
        secondary = assembly.part(.secondary)
        supply = assembly.part(.supply)
        cooler = assembly.part(.cooler)
    }

    var hasDisplay: Bool {
        guard case let .processor(_, integrated, _) = processor?.spec else { return true }
        return integrated || graphics != nil
    }

    var socketMatches: Bool {
        guard case let .processor(socket, _, _) = processor?.spec,
              case let .board(boardSocket, _, _, _, _) = board?.spec else { return true }
        return socket == boardSocket
    }

    var coolerMountFits: Bool {
        guard case let .processor(socket, _, _) = processor?.spec,
              case let .cooler(sockets, _) = cooler?.spec else { return true }
        return sockets.contains(socket)
    }

    var memoryMatches: Bool {
        guard case let .board(_, bus, _, _, _) = board?.spec,
              case let .memory(kitBus, _, _, _) = memory?.spec else { return true }
        return bus == kitBus
    }

    var drivePortUsage: (nvme: Int, sata: Int) {
        let primaryLink = driveLink(primary)
        let secondaryLink = driveLink(secondary)
        return ((primaryLink == .nvme ? 1 : 0) + (secondaryLink == .nvme ? 1 : 0),
                (primaryLink == .sata ? 1 : 0) + (secondaryLink == .sata ? 1 : 0))
    }

    var drivePortsFit: Bool {
        guard case let .board(_, _, _, nvme, sata) = board?.spec else { return true }
        let usage = drivePortUsage
        return usage.nvme <= nvme && usage.sata <= sata
    }

    var peakWatts: Int {
        let loads = [processor, board, graphics, memory, primary, secondary, cooler]
        guard loads.contains(where: { $0 != nil }) else { return 0 }
        return loads.reduce(15) { $0 + ($1?.watts ?? 0) }
    }

    var supplyWatts: Int {
        if case let .supply(capacity) = supply?.spec { return capacity }
        return 0
    }

    func canFit(_ part: CopperPart, to slot: BenchSlot) -> Bool {
        guard part.spec.slot == slot.catalogSlot else { return false }
        var candidate = self

        switch slot {
        case .processor:
            candidate.processor = part
            return candidate.hasDisplay && candidate.socketMatches && candidate.coolerMountFits
        case .board:
            candidate.board = part
            return candidate.socketMatches && candidate.memoryMatches && candidate.drivePortsFit
        case .graphics:
            candidate.graphics = part
            return candidate.hasDisplay
        case .memory:
            candidate.memory = part
            return candidate.memoryMatches
        case .primary:
            candidate.primary = part
            return candidate.drivePortsFit
        case .secondary:
            candidate.secondary = part
            return candidate.drivePortsFit
        case .supply:
            candidate.supply = part
            return candidate.supplyWatts >= candidate.peakWatts
        case .cooler:
            candidate.cooler = part
            return candidate.coolerMountFits
        }
    }

    private func driveLink(_ part: CopperPart?) -> DriveLink? {
        if case let .drive(link, _, _) = part?.spec { return link }
        return nil
    }
}
