import Foundation
import Observation

enum CopperTab: String, CaseIterable, Identifiable {
    case build = "Build"
    case firmware = "Firmware"
    case lab = "Test Lab"
    case settings = "Settings"

    var id: Self { self }

    var symbol: String {
        switch self {
        case .build: "cpu"
        case .firmware: "slider.horizontal.3"
        case .lab: "waveform.path"
        case .settings: "gearshape"
        }
    }
}

enum CopperSheet: Identifiable {
    case rack(BenchSlot)
    case findings
    case library

    var id: String {
        switch self {
        case .rack(let slot): slot.rawValue
        case .findings: "findings"
        case .library: "library"
        }
    }
}

@MainActor @Observable
final class CopperCoordinator {
    enum Phase { case splash, introduction, bench }

    var phase: Phase = .splash
    var tab: CopperTab = .build
    var sheet: CopperSheet?

    func open(_ tab: CopperTab) {
        sheet = nil
        self.tab = tab
    }
}

struct CopperArchive: Codable, Sendable {
    static let reportLimit = 30
    static let maximumBackupSize = 16 * 1024 * 1024

    var version = 2
    var rigs: [CopperRig] = []
    var active: UUID?
    var introduced = false
    var migrationNotice = false
    var catalog = CopperCatalog()
    var reports: [CopperTestReport] = []

    func validated() throws -> Self {
        guard version == 2, Set(rigs.map(\.id)).count == rigs.count,
              (rigs.isEmpty ? active == nil : rigs.contains { $0.id == active }),
              reports.count <= Self.reportLimit, Set(reports.map(\.id)).count == reports.count else {
            throw CopperInputIssue.invalid("This file is not a supported BIOS Lab backup.")
        }
        for (id, part) in catalog.parts {
            guard UUID(uuidString: id) != nil, id == part.id,
                  try CopperPartDraft(slot: part.spec.slot, existing: part).validatedPart() == part else {
                throw CopperInputIssue.invalid("The backup contains an invalid component.")
            }
        }
        for rig in rigs {
            guard !rig.name.isEmpty, rig.name.count <= 44, (16...42).contains(rig.ambient),
                  (400...16000).contains(rig.firmware.manualRate),
                  rig.slots.allSatisfy({ catalog.part(id: $0.value, for: $0.key) != nil }) else {
                throw CopperInputIssue.invalid("The backup contains an invalid build or a missing part.")
            }
        }
        for report in reports {
            guard !report.buildName.isEmpty, report.buildName.count <= 44,
                  !report.outcome.isEmpty, report.outcome.count <= 240, (16...42).contains(report.ambient),
                  !report.samples.isEmpty, report.samples.count <= CopperPhysics.sampleTicks + 1,
                  report.samples.enumerated().allSatisfy({ $0.offset == $0.element.tick &&
                      $0.element.hasValidReadings }) else {
                throw CopperInputIssue.invalid("The backup contains an invalid diagnostic report.")
            }
        }
        return self
    }
}

private struct LegacyCopperArchive: Decodable {
    let rigs: [CopperRig]
    let active: UUID
    let introduced: Bool

    func migrate() -> CopperArchive {
        let quietFirmware = CopperFirmware(fan: .quiet)
        let retained = rigs.filter { rig in
            let oldStarter = rig.name == "Reference build" && rig.firmware == CopperFirmware()
                && rig.ambient == 22 && rig.load == .mixed
            let oldThermal = rig.name == "Thermal test build" && rig.firmware == quietFirmware
                && rig.ambient == 32 && rig.load == .cpu
            return !oldStarter && !oldThermal
        }.map { rig in
            var converted = rig
            converted.slots.removeAll()
            return converted
        }

        let selected = retained.first(where: { $0.id == active })?.id ?? retained.first?.id
        return CopperArchive(rigs: retained, active: selected, introduced: introduced,
                             migrationNotice: !retained.isEmpty)
    }
}

private final class CopperArchiveStore: @unchecked Sendable {
    private static let archiveKey = "com.coppertrace.archive.v2"
    private static let legacyKey = "com.coppertrace.archive.v1"
    private static let queue = DispatchQueue(label: "com.coppertrace.archive", qos: .utility)

    private let defaults: UserDefaults
    private let lock = NSLock()
    private var pending: CopperArchive?
    private var isDraining = false

    init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    func load() -> CopperArchive {
        Self.queue.sync {
            let decoder = JSONDecoder()
            if let data = defaults.data(forKey: Self.archiveKey),
               let decoded = try? decoder.decode(CopperArchive.self, from: data).validated() {
                return decoded
            }
            if let data = defaults.data(forKey: Self.legacyKey),
               let decoded = try? decoder.decode(LegacyCopperArchive.self, from: data) {
                let converted = decoded.migrate()
                write(converted)
                return converted
            }
            return CopperArchive()
        }
    }

    func schedule(_ archive: CopperArchive) {
        let startWorker = lock.withLock {
            pending = archive
            guard !isDraining else { return false }
            isDraining = true
            return true
        }
        if startWorker { Self.queue.async { self.drain() } }
    }

    func flush() { Self.queue.sync {} }

    private func drain() {
        while let snapshot = lock.withLock({ () -> CopperArchive? in
            let snapshot = pending
            pending = nil
            if snapshot == nil { isDraining = false }
            return snapshot
        }) {
            write(snapshot)
        }
    }

    private func write(_ archive: CopperArchive) {
        guard let data = try? JSONEncoder().encode(archive) else { return }
        defaults.set(data, forKey: Self.archiveKey)
        defaults.removeObject(forKey: Self.legacyKey)
    }
}

@MainActor @Observable
final class CopperSession {
    private static let backendKey = "com.coppertrace.backend-origin.v1"

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let store: CopperArchiveStore
    @ObservationIgnored private var shelves: [BenchSlot: CopperCatalogShelf] = [:]
    @ObservationIgnored private var runTask: Task<Void, Never>?
    @ObservationIgnored private var runningBuild: CopperRig?
    private var active: UUID?
    private(set) var rigs: [CopperRig]
    private(set) var introduced: Bool
    private(set) var hasMigrationNotice: Bool
    private(set) var catalog: CopperCatalog
    private(set) var reports: [CopperTestReport]
    private(set) var samples: [BenchSample] = []
    private(set) var runState: CopperRunState = .idle
    private(set) var runSource: CopperCalculationSource?
    private(set) var backendOrigin: URL?

    init(defaults: UserDefaults = .standard) {
        let store = CopperArchiveStore(defaults: defaults)
        let archive = store.load()
        self.store = store
        self.defaults = defaults
        backendOrigin = defaults.string(forKey: Self.backendKey) == "" ? nil : CopperBackend.defaultOrigin
        rigs = archive.rigs
        active = archive.active
        introduced = archive.introduced
        hasMigrationNotice = archive.migrationNotice
        catalog = archive.catalog
        reports = archive.reports
    }

    var rig: CopperRig? { rigs.first { $0.id == active } }
    var assembly: CopperAssembly? { rig.map { CopperAssembly(build: $0, catalog: catalog) } }
    func setServerEnabled(_ enabled: Bool) {
        guard enabled != (backendOrigin != nil) else { return }
        if runState == .running { stopBench() }
        backendOrigin = enabled ? CopperBackend.defaultOrigin : nil
        if enabled {
            defaults.removeObject(forKey: Self.backendKey)
        } else {
            defaults.set("", forKey: Self.backendKey)
        }
    }

    func checkCompatibility() async throws -> (BenchInspection, CopperCalculationSource)? {
        guard let assembly else { return nil }
        if backendOrigin != nil {
            let result = try await CopperBackend().inspect(assembly)
            try Task.checkCancellation()
            return (result, .server)
        }
        return (CopperPhysics.inspect(assembly), .device)
    }

    private var archive: CopperArchive {
        CopperArchive(rigs: rigs, active: active, introduced: introduced,
                      migrationNotice: hasMigrationNotice, catalog: catalog, reports: reports)
    }

    func catalogShelf(for slot: BenchSlot) -> CopperCatalogShelf {
        let currentCatalog = catalog
        let category = slot.catalogSlot
        if let shelf = shelves[category] { return shelf }

        let shelf = currentCatalog.shelf(for: category)
        shelves[category] = shelf
        return shelf
    }

    func finishIntroduction() {
        introduced = true
        persist()
    }

    func dismissMigrationNotice() {
        hasMigrationNotice = false
        persist()
    }

    func part(_ slot: BenchSlot) -> CopperPart? {
        assembly?.part(slot)
    }

    func fit(_ part: CopperPart?, to slot: BenchSlot) {
        if let part, catalog.part(id: part.id, for: slot) == nil { return }
        revise { $0.slots[slot] = part?.id }
    }

    func savePart(_ part: CopperPart, installIn slot: BenchSlot?) {
        if let saved = catalog.parts[part.id], saved.spec.slot != part.spec.slot { return }

        let activeUsesPart = rig?.slots.values.contains(part.id) == true
        if activeUsesPart || slot != nil { clearRun() }
        shelves[part.spec.slot] = nil
        catalog.save(part)
        if let slot, part.spec.slot == slot.catalogSlot,
           let index = rigs.firstIndex(where: { $0.id == active }) {
            rigs[index].slots[slot] = part.id
        }
        persist()
    }

    func buildsUsingPart(_ part: CopperPart) -> Int {
        rigs.filter { $0.slots.values.contains(part.id) }.count
    }

    func removePart(_ part: CopperPart) {
        if rig?.slots.values.contains(part.id) == true { clearRun() }
        shelves[part.spec.slot] = nil
        catalog.remove(part.id)
        for index in rigs.indices {
            rigs[index].slots = rigs[index].slots.filter { $0.value != part.id }
        }
        persist()
    }

    func tune<Value>(_ key: WritableKeyPath<CopperFirmware, Value>, to value: Value) {
        revise { $0.firmware[keyPath: key] = value }
    }

    func restoreFirmware() { revise { $0.firmware = CopperFirmware() } }

    func setAmbient(_ value: Int) { revise { $0.ambient = min(42, max(16, value)) } }

    func setLoad(_ load: BenchLoad) { revise { $0.load = load } }

    func activate(_ id: UUID) {
        guard id != active, rigs.contains(where: { $0.id == id }) else { return }
        clearRun()
        active = id
        persist()
    }

    func addBuild(named rawName: String) {
        let name = buildName(rawName)
        guard !name.isEmpty else { return }
        append(CopperRig(name: name))
    }

    func duplicate(_ rig: CopperRig) {
        var copy = rig
        copy.id = UUID()
        copy.name = String(rig.name.prefix(39)) + " copy"
        append(copy)
    }

    func rename(_ id: UUID, to rawName: String) {
        let name = buildName(rawName)
        guard !name.isEmpty, let index = rigs.firstIndex(where: { $0.id == id }) else { return }
        rigs[index].name = name
        persist()
    }

    func remove(_ id: UUID) {
        guard let index = rigs.firstIndex(where: { $0.id == id }) else { return }
        rigs.remove(at: index)
        if id == active {
            active = rigs.first?.id
            clearRun()
        }
        persist()
    }

    func loadSampleData() -> Int {
        var updatedCatalog = catalog
        let examples = CopperSampleData.addMissingBuilds(existingIDs: Set(rigs.map(\.id)), catalog: &updatedCatalog)
        guard let first = examples.first else { return 0 }

        shelves.removeAll()
        catalog = updatedCatalog
        rigs.append(contentsOf: examples)
        if active == nil { active = first.id }
        persist()
        return examples.count
    }

    func eraseBench() {
        clearRun()
        apply(CopperArchive(introduced: true))
        persist()
    }

    func backup() async throws -> Data {
        let snapshot = archive
        return try await Task.detached(priority: .utility) {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys]
            let data = try encoder.encode(snapshot)
            guard data.count <= CopperArchive.maximumBackupSize else {
                throw CopperInputIssue.invalid("This workspace is larger than the 16 MB backup limit.")
            }
            return data
        }.value
    }

    nonisolated static func readBackup(_ data: Data) throws -> CopperArchive {
        guard data.count <= CopperArchive.maximumBackupSize else {
            throw CopperInputIssue.invalid("Choose a backup smaller than 16 MB.")
        }
        do {
            return try JSONDecoder().decode(CopperArchive.self, from: data).validated()
        } catch let issue as CopperInputIssue {
            throw issue
        } catch {
            throw CopperInputIssue.invalid("Choose a JSON backup previously exported by BIOS Lab.")
        }
    }

    func restoreBackup(_ backup: CopperArchive) {
        clearRun()
        apply(backup)
        introduced = true
        persist()
    }

    func removeReport(_ id: UUID) {
        reports.removeAll { $0.id == id }
        persist()
    }

    func runBench() {
        guard let assembly else { return }
        clearRun()
        runningBuild = assembly.build
        runState = .running
        let useServer = backendOrigin != nil
        let preparation = Task.detached(priority: .userInitiated) {
            let trace = useServer ? try await CopperBackend().diagnose(assembly) : CopperPhysics.trace(assembly)
            try Task.checkCancellation()
            let readings = CopperTelemetry.project(trace.samples)
            let source: CopperCalculationSource = useServer ? .server : .device
            return (BenchTrajectory(samples: readings, halt: trace.halt), source)
        }
        runTask = Task { [weak self] in
            let prepared = await withTaskCancellationHandler {
                await preparation.result
            } onCancel: {
                preparation.cancel()
            }
            guard !Task.isCancelled else { return }
            let trajectory: BenchTrajectory
            let source: CopperCalculationSource
            switch prepared {
            case .success(let result):
                (trajectory, source) = result
            case .failure(let error):
                self?.runState = .serverFailed(CopperBackendError.message(for: error))
                self?.runningBuild = nil
                self?.runTask = nil
                return
            }
            self?.runSource = source

            let readings = trajectory.samples
            guard !readings.isEmpty else {
                self?.runState = .halted(trajectory.halt ?? "System could not start")
                self?.runningBuild = nil
                self?.runTask = nil
                return
            }

            for start in stride(from: 0, to: readings.count, by: 4) {
                do {
                    try await Task.sleep(for: .milliseconds(250))
                } catch {
                    return
                }
                guard let self else { return }
                samples.append(contentsOf: readings[start..<min(start + 4, readings.count)])
            }
            guard let self else { return }
            runState = trajectory.halt.map(CopperRunState.halted) ?? .completed
            retainReport(outcome: trajectory.halt ?? completedOutcome())
            runTask = nil
        }
    }

    func stopBench() {
        guard runState == .running else { return }
        runTask?.cancel()
        runTask = nil
        runState = .stopped
        retainReport(outcome: "Stopped by user")
    }

    private func completedOutcome() -> String {
        var findings: [String] = []
        if samples.contains(where: \.throttle) { findings.append("CPU throttling") }
        if let errors = samples.last?.memoryErrors, errors > 0 { findings.append("\(errors) memory errors") }
        return findings.isEmpty ? "Stable under this load" : findings.joined(separator: " · ")
    }

    private func retainReport(outcome: String) {
        defer { runningBuild = nil }
        guard let build = runningBuild, !samples.isEmpty else { return }
        let report = CopperTestReport(id: UUID(), timestamp: .now, buildName: build.name,
                                      workload: build.load, ambient: build.ambient, outcome: outcome, samples: samples)
        reports.insert(report, at: 0)
        if reports.count > CopperArchive.reportLimit {
            reports.removeLast(reports.count - CopperArchive.reportLimit)
        }
        persist()
    }

    private func buildName(_ value: String) -> String {
        String(value.trimmingCharacters(in: .whitespacesAndNewlines).prefix(44))
    }

    private func append(_ newRig: CopperRig) {
        clearRun()
        rigs.append(newRig)
        active = newRig.id
        persist()
    }

    private func clearRun() {
        runTask?.cancel()
        runTask = nil
        if runState == .running { retainReport(outcome: "Interrupted by a workspace change") }
        runningBuild = nil
        samples = []
        runSource = nil
        runState = .idle
    }

    private func revise(_ change: (inout CopperRig) -> Void) {
        guard let index = rigs.firstIndex(where: { $0.id == active }) else { return }
        var revised = rigs[index]
        change(&revised)
        guard revised != rigs[index] else { return }
        clearRun()
        rigs[index] = revised
        persist()
    }

    func flushPersistence() { store.flush() }

    private func apply(_ archive: CopperArchive) {
        shelves.removeAll()
        rigs = archive.rigs
        active = archive.active
        introduced = archive.introduced
        hasMigrationNotice = archive.migrationNotice
        catalog = archive.catalog
        reports = archive.reports
    }

    private func persist() { store.schedule(archive) }
}

enum CopperRunState: Equatable {
    case idle, running, completed, stopped, halted(String), serverFailed(String)
}
