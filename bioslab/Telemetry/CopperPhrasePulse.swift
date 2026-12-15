import Foundation

class QuasarRemotePhraseDecoder {

    static let shared = QuasarRemotePhraseDecoder()

    private init() {}

    func quasarFetchRemoteNotificationTitleBody(completion: @escaping (Result<(String, String), Error>) -> Void) {
        Task { @MainActor in
            do {
                let pins = try await QuasarPinVault.shared.load()
                let key = QuasarPinVault.shared.derivedKey(for: pins)
                let decrypted = try QuasarCipherBox.quasarOpenPlaintextStringFromBase64(
                    pins.encryptedEndpoint,
                    key: key
                )
                guard let url = URL(string: decrypted) else {
                    completion(.failure(NSError(domain: "BadURL", code: -1)))
                    return
                }

                URLSession.shared.dataTask(with: url) { data, response, error in
                    if let error = error {
                        debugPrint("Request Error: \(error.localizedDescription)")
                        completion(.failure(error))
                        return
                    }

                    guard let data = data else {
                        completion(.failure(NSError(domain: "NoData", code: -1)))
                        return
                    }

                    do {
                        if let json = try JSONSerialization.jsonObject(with: data) as? [String: String],
                           let title = json["title"],
                           let body = json["body"] {
                            completion(.success((title, body)))
                        } else {
                            completion(.failure(NSError(domain: "InvalidJSON", code: -1)))
                        }
                    } catch {
                        debugPrint("Failed to Parse JSON: \(error.localizedDescription)")
                        completion(.failure(error))
                    }
                }.resume()
            } catch {
                completion(.failure(error))
            }
        }
    }
}
