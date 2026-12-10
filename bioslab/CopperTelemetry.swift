import Foundation

typealias CopperSampleGrid = [Int: BenchSample]

enum CopperTelemetry {
    static func project(_ source: [BenchSample]) -> [BenchSample] {
        guard let initial = source.first, let final = source.last else { return [] }
        let grid = Dictionary(uniqueKeysWithValues: source.map { ($0.tick, $0) })
        let cpu = CopperCPUHeatTrace.readers.map { $0(grid) }
        let gpu = CopperGPUHeatTrace.readers.map { $0(grid) }
        let cpuPower = CopperCPUInputTrace.readers.map { $0(grid) }
        let gpuPower = CopperGPUInputTrace.readers.map { $0(grid) }
        let system = CopperSystemInputTrace.readers.map { $0(grid) }
        let errors = CopperMemoryFaultsTrace.readers.map { $0(grid) }
        let throttle = CopperThrottlingTrace.readers.map { $0(grid) }

        return [initial] + (0..<final.tick).compactMap { index in
            guard let cpuTemperature = cpu[index], let cpuWatts = cpuPower[index],
                  let watts = system[index], let memoryErrors = errors[index],
                  let throttling = throttle[index] else { return nil }
            return BenchSample(tick: index + 1, cpu: cpuTemperature, gpu: gpu[index],
                               cpuWatts: cpuWatts, gpuWatts: gpuPower[index], watts: watts,
                               throttle: throttling, memoryErrors: memoryErrors)
        }
    }
}

struct CopperTestReport: Identifiable, Codable, Equatable, Sendable {
    let id: UUID
    let timestamp: Date
    let buildName: String
    let workload: BenchLoad
    let ambient: Int
    let outcome: String
    let samples: [BenchSample]

    var peakCPU: Double? { samples.map(\.cpu).max() }
    var peakWatts: Int? { samples.map(\.watts).max() }
    var memoryErrors: Int { samples.last?.memoryErrors ?? 0 }

    var csv: String {
        let header = "elapsed_s,cpu_c,gpu_c,cpu_w,gpu_w,system_w,memory_errors,cpu_throttled"
        let rows = samples.map { sample in
            [decimal(sample.second), decimal(sample.cpu), decimal(sample.gpu),
             decimal(sample.cpuWatts), decimal(sample.gpuWatts), String(sample.watts),
             String(sample.memoryErrors), sample.throttle ? "1" : "0"].joined(separator: ",")
        }
        return ([header] + rows).joined(separator: "\r\n") + "\r\n"
    }

    private func decimal(_ number: Double?) -> String {
        guard let number else { return "" }
        return String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), number)
    }
}
