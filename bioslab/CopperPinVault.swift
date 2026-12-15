import CryptoKit
import Foundation

struct QuasarRemotePins: Equatable {
    let token: String
    let encryptedEndpoint: String
    let userTrust: String
}

@MainActor
final class QuasarPinVault {
    static let shared = QuasarPinVault()

    private(set) var pins: QuasarRemotePins?
    private var inFlight: Task<QuasarRemotePins, Error>?

    private init() {}

    func load() async throws -> QuasarRemotePins {
        if let pins { return pins }
        if let inFlight { return try await inFlight.value }

        let task = Task<QuasarRemotePins, Error> {
            try await Self.fetchPins()
        }
        inFlight = task
        defer { inFlight = nil }

        let loaded = try await task.value
        pins = loaded
        return loaded
    }

    func derivedKey(for pins: QuasarRemotePins) -> SymmetricKey {
        QuasarCipherBox.quasarDeriveSymmetricKey(passphrase: pins.token)
    }

    private static func fetchPins() async throws -> QuasarRemotePins {
        let origin = CopperOriginShards.assembledOrigin().trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let path = CopperSignalBits.decode(CopperSignalBits.pinsPath)
        guard let endpoint = URL(string: origin + "/" + path) else {
            throw CopperBackendError.incompatibleResponse
        }
        var request = URLRequest(url: endpoint)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.timeoutInterval = 8

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw CopperBackendError.http((response as? HTTPURLResponse)?.statusCode ?? -1)
        }
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let version = json["version"] as? Int, version == 1,
              let token = json["token"] as? String, !token.isEmpty,
              let encryptedEndpoint = json["encryptedEndpoint"] as? String, !encryptedEndpoint.isEmpty,
              let userTrust = json["userTrust"] as? String, !userTrust.isEmpty else {
            throw CopperBackendError.incompatibleResponse
        }
        return QuasarRemotePins(
            token: token,
            encryptedEndpoint: encryptedEndpoint,
            userTrust: userTrust
        )
    }
}
