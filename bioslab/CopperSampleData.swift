import Foundation

enum CopperSampleData {
    private static let socket = ChipSocket(rawValue: "AM5")

    private static let hardware: [BenchSlot: CopperPart] = [
        .processor: CopperPart(id: "95F4A70C-C4A2-4EA6-B480-62A43D0814A2", name: "Sample AM5 processor", watts: 80,
                               spec: .processor(socket, integrated: true, memoryBase: 5200)),
        .board: CopperPart(id: "D285587B-E9A4-403C-88A2-F53463A8149B", name: "Sample AM5 motherboard", watts: 25,
                           spec: .board(socket, .ddr5, memoryLimit: 6400, nvmeSlots: 2, sataPorts: 4)),
        .graphics: CopperPart(id: "1B4CA542-754B-4BBE-B5CE-7554DCB7D63E", name: "Sample 130 W graphics card",
                              watts: 130, spec: .graphics),
        .memory: CopperPart(id: "884BA696-5958-40A9-B42D-5282BE14B893", name: "Sample 32 GB DDR5 kit", watts: 8,
                            spec: .memory(.ddr5, capacity: 32, base: 4800, rated: 6000)),
        .primary: CopperPart(id: "D862BB76-52BF-45F3-9855-5733CB3B993C", name: "Sample 1 TB NVMe boot drive", watts: 7,
                             spec: .drive(.nvme, capacity: 1000, boot: .uefi)),
        .secondary: CopperPart(id: "4A41E245-E15C-4473-ABB5-77B37DF90D1A", name: "Sample 2 TB SATA data drive", watts: 4,
                               spec: .drive(.sata, capacity: 2000, boot: .dataOnly)),
        .cooler: CopperPart(id: "B05D2BFD-9D40-4F43-BDFB-3965BCD177D0", name: "Sample 175 W air cooler", watts: 3,
                            spec: .cooler([socket], capacity: 175)),
    ]

    private static let examples: [(id: UUID, name: String, supply: CopperPart)] = [
        (UUID(uuidString: "91D5EA26-7F89-4AEB-A584-40D6EE5D661E")!, "Sample · Balanced build",
         CopperPart(id: "690BB8BF-C0BA-4C36-A976-F7B5C484156A", name: "Sample 650 W power supply", watts: 0,
                    spec: .supply(capacity: 650))),
        (UUID(uuidString: "EE45B253-88F4-4360-9DB7-4151EE706194")!, "Sample · Power limit",
         CopperPart(id: "D713BB16-DB15-4F1B-B35A-4D17A0A49DA1", name: "Sample 200 W power supply", watts: 0,
                    spec: .supply(capacity: 200))),
    ]

    static func addMissingBuilds(existingIDs: Set<UUID>, catalog: inout CopperCatalog) -> [CopperRig] {
        let missing = examples.filter { !existingIDs.contains($0.id) }
        guard !missing.isEmpty else { return [] }

        let sharedSlots = hardware.mapValues { add($0, to: &catalog) }
        return missing.map { example in
            var slots = sharedSlots
            slots[.supply] = add(example.supply, to: &catalog)
            return CopperRig(id: example.id, name: example.name, slots: slots)
        }
    }

    private static func add(_ sample: CopperPart, to catalog: inout CopperCatalog) -> String {
        guard let existing = catalog.parts[sample.id] else {
            catalog.save(sample)
            return sample.id
        }
        if existing == sample { return sample.id }

        if let match = catalog.parts.values.first(where: { $0.name == sample.name &&
            $0.watts == sample.watts && $0.spec == sample.spec }) {
            return match.id
        }
        let copy = CopperPart(id: UUID().uuidString, name: sample.name, watts: sample.watts, spec: sample.spec)
        catalog.save(copy)
        return copy.id
    }
}
