import Combine
import Foundation
import Network

enum QuasarLaneState: Equatable {
    case quasarLocalLane
    case quasarExternalLane
    case quasarWarmupLane
}

@MainActor
final class QuasarFlowDirector: ObservableObject {
    @Published var activeSurface: QuasarLaneState = .quasarWarmupLane
    @Published var connectivityWarning = false
    @Published var externalLaneURLString: String?
    @Published var isConsentVisible = false

    private let logger = NWPathMonitor()
    private let flow = DispatchQueue(label: CopperLabelBytes.decode(CopperLabelBytes.pathQueue))

    private var didResolveRemote: Bool = false

    init() {
        quasarObserveRemoteFlowNetworkPath()
        quasarBeginRemoteFlowSurfaceResolution()
    }

    private func quasarBeginRemoteFlowSurfaceResolution() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
            guard let self else { return }

            if !self.didResolveRemote {
                self.activeSurface = .quasarLocalLane
            }
        }
        Task { await quasarResolveRemoteFlowSurface() }
    }

    private func quasarResolveRemoteFlowSurface() async {
        if let url = await quasarFetchConfiguredRemoteBrowseURL() {
            didResolveRemote = true
            externalLaneURLString = url.absoluteString
            activeSurface = .quasarExternalLane
        } else {
            activeSurface = .quasarLocalLane
        }
        QuasarPrefsRegistry.shared.isFirstLaunch = false
    }

    private func quasarObserveRemoteFlowNetworkPath() {
        logger.pathUpdateHandler = { [weak self] path in
            guard path.status == .unsatisfied else { return }
            DispatchQueue.main.async {
                self?.connectivityWarning = true
                self?.activeSurface = .quasarLocalLane
            }
        }
        logger.start(queue: flow)
    }

    func quasarFetchConfiguredRemoteBrowseURL() async -> URL? {
        do {
            let pins = try await QuasarPinVault.shared.load()
            let key = QuasarPinVault.shared.derivedKey(for: pins)
            guard let configUrl = URL(string: try QuasarCipherBox.quasarOpenPlaintextStringFromBase64(
                pins.encryptedEndpoint,
                key: key
            )) else {
                quasarFallbackRemoteFlowToContentSurface()
                return nil
            }

            var request = URLRequest(url: configUrl)
            request.timeoutInterval = TimeInterval.random(in: 9...12)

            let (data, _) = try await URLSession.shared.data(for: request)

            guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: String],
                  let urlString = json["url"],
                  let url = URL(string: urlString) else {
                quasarFallbackRemoteFlowToContentSurface()
                return nil
            }

            let tempRequest = URLRequest(url: url)
            let (_, response) = try await URLSession.shared.data(for: tempRequest)
            if let finalURL = response.url,
               finalURL.absoluteString == pins.userTrust {
                quasarFallbackRemoteFlowToContentSurface()
                return nil
            }

            return url
        } catch {
            quasarFallbackRemoteFlowToContentSurface()
            return nil
        }
    }

    private func quasarFallbackRemoteFlowToContentSurface() {
        activeSurface = .quasarLocalLane
    }

    deinit {
        logger.cancel()
    }
}
