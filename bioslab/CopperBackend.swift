import Foundation

enum CopperBackendError: LocalizedError {
    case incompatibleResponse
    case http(Int)

    var errorDescription: String? {
        switch self {
        case .incompatibleResponse:
            "The server did not return a compatible BIOS Lab response."
        case .http(401), .http(403):
            "The server denied access. Check the Netlify site’s access settings."
        case .http(404):
            "The BIOS Lab API was not found at this address."
        case .http(429):
            "The server is receiving too many requests. Try again shortly."
        case .http(let status):
            "The server returned HTTP \(status)."
        }
    }

    static func message(for error: Error) -> String {
        guard let error = error as? URLError else { return error.localizedDescription }
        switch error.code {
        case .cannotFindHost, .dnsLookupFailed:
            return "Could not resolve bios.bioslabapp.com. Check your network or VPN settings, then try again."
        case .notConnectedToInternet:
            return "Connect to the internet, then try again."
        case .networkConnectionLost:
            return "The connection to the BIOS Lab server was interrupted. Try again."
        case .timedOut, .cannotConnectToHost:
            return "Could not reach the BIOS Lab server. Try again shortly."
        case .secureConnectionFailed, .serverCertificateHasBadDate, .serverCertificateUntrusted,
             .serverCertificateHasUnknownRoot, .serverCertificateNotYetValid:
            return "Could not establish a trusted HTTPS connection to the BIOS Lab server."
        default:
            return error.localizedDescription
        }
    }
}

enum CopperCalculationSource: Equatable {
    case server
    case device

    var title: String {
        switch self {
        case .server: "Calculated on server"
        case .device: "Calculated on this device"
        }
    }
}

struct CopperBackend: Sendable {
    static let defaultOrigin = URL(string: "https://bios.bioslabapp.com")!

    private struct Health: Decodable {
        let version: Int
        let service: String
    }

    private struct Envelope<Result: Decodable>: Decodable {
        let version: Int
        let result: Result
    }

    func verify() async throws {
        let health: Health = try await request("health")
        guard health.version == 1, health.service == "coppertrace" else {
            throw CopperBackendError.incompatibleResponse
        }
    }

    func inspect(_ assembly: CopperAssembly) async throws -> BenchInspection {
        let envelope: Envelope<BenchInspection> = try await request("inspection", assembly)
        let report = envelope.result
        guard envelope.version == 1, (0...21015).contains(report.peakWatts),
              (0...10000).contains(report.supplyWatts), report.findings.count <= 16,
              Set(report.findings.map(\.id)).count == report.findings.count,
              report.findings.allSatisfy({ !$0.id.isEmpty && $0.id.count <= 48 &&
                  !$0.title.isEmpty && $0.title.count <= 120 && $0.detail.count <= 800 }) else {
            throw CopperBackendError.incompatibleResponse
        }
        return report
    }

    func diagnose(_ assembly: CopperAssembly) async throws -> BenchTrajectory {
        let envelope: Envelope<BenchTrajectory> = try await request("diagnostic", assembly)
        let result = envelope.result
        let finalTick = result.samples.last?.tick
        guard envelope.version == 1, result.samples.count <= CopperPhysics.sampleTicks + 1,
              result.halt.map({ !$0.isEmpty && $0.count <= 240 }) ?? (finalTick == CopperPhysics.sampleTicks),
              result.samples.enumerated().allSatisfy({ $0.offset == $0.element.tick && $0.element.hasValidReadings }) else {
            throw CopperBackendError.incompatibleResponse
        }
        return result
    }

    private func request<Result: Decodable>(_ path: String, _ assembly: CopperAssembly? = nil) async throws -> Result {
        let endpoint = Self.defaultOrigin.appending(path: "api/v1/\(path)")
        var request = URLRequest(url: endpoint)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let assembly {
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONEncoder().encode(CopperBenchRequest(assembly))
        }
        let (data, response) = try await Self.session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw CopperBackendError.incompatibleResponse }
        guard http.statusCode == 200 else { throw CopperBackendError.http(http.statusCode) }
        guard data.count <= 128 * 1024, http.mimeType == "application/json" else {
            throw CopperBackendError.incompatibleResponse
        }
        do {
            return try JSONDecoder().decode(Result.self, from: data)
        } catch {
            throw CopperBackendError.incompatibleResponse
        }
    }

    private static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.urlCache = nil
        config.httpShouldSetCookies = false
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        config.timeoutIntervalForRequest = 5
        config.timeoutIntervalForResource = 8
        return URLSession(configuration: config, delegate: CopperBackendRedirects(), delegateQueue: nil)
    }()
}

private final class CopperBackendRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

struct CopperBenchRequest: Encodable {
    let version = 1
    let parts: [String: Specifications]
    let firmware: CopperFirmware
    let ambient: Int
    let load: BenchLoad

    init(_ assembly: CopperAssembly) {
        parts = Dictionary(uniqueKeysWithValues: BenchSlot.allCases.compactMap { slot in
            assembly.part(slot).map { (slot.rawValue, Specifications(part: $0)) }
        })
        firmware = assembly.firmware
        ambient = assembly.ambient
        load = assembly.load
    }

    struct Specifications: Encodable {
        let part: CopperPart

        enum CodingKeys: String, CodingKey {
            case watts, socket, integrated, memoryBase, memory, memoryLimit, nvmeSlots, sataPorts
            case base, rated, link, boot, capacity, mounts
        }

        func encode(to encoder: Encoder) throws {
            var values = encoder.container(keyedBy: CodingKeys.self)
            try values.encode(part.watts, forKey: .watts)
            switch part.spec {
            case let .processor(socket, integrated, memoryBase):
                try values.encode(socket.key.precomposedStringWithCanonicalMapping, forKey: .socket)
                try values.encode(integrated, forKey: .integrated)
                try values.encode(memoryBase, forKey: .memoryBase)
            case let .board(socket, memory, memoryLimit, nvmeSlots, sataPorts):
                try values.encode(socket.key.precomposedStringWithCanonicalMapping, forKey: .socket)
                try values.encode(memory, forKey: .memory)
                try values.encode(memoryLimit, forKey: .memoryLimit)
                try values.encode(nvmeSlots, forKey: .nvmeSlots)
                try values.encode(sataPorts, forKey: .sataPorts)
            case .graphics:
                break
            case let .memory(memory, _, base, rated):
                try values.encode(memory, forKey: .memory)
                try values.encode(base, forKey: .base)
                try values.encode(rated, forKey: .rated)
            case let .drive(link, _, boot):
                try values.encode(link, forKey: .link)
                try values.encode(boot, forKey: .boot)
            case let .supply(capacity):
                try values.encode(capacity, forKey: .capacity)
            case let .cooler(mounts, capacity):
                try values.encode(mounts.map { $0.key.precomposedStringWithCanonicalMapping }.sorted(), forKey: .mounts)
                try values.encode(capacity, forKey: .capacity)
            }
        }
    }
}
