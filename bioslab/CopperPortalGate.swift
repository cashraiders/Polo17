import SwiftUI

public struct QuasarPortalShell<Content: View, Loader: View>: View {
    private let loader: Loader
    private let content: Content
    @StateObject private var viewModel = QuasarFlowDirector()
    @Environment(\.scenePhase) private var scenePhase

    public init(loader: Loader, @ViewBuilder content: () -> Content) {
        self.loader = loader
        self.content = content()
    }

    public init() where Content == EmptyView, Loader == EmptyView {
        self.loader = EmptyView()
        self.content = EmptyView()
    }

    public var body: some View {
        ZStack {
            if viewModel.activeSurface == .quasarLocalLane {
                content
            } else if viewModel.activeSurface == .quasarExternalLane {
                externalLaneChrome
            } else if viewModel.activeSurface == .quasarWarmupLane {
                loader
            }
        }
        .onAppear(perform: quasarRefreshInAppReviewEligibilityIfNeeded)
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                quasarRefreshInAppReviewEligibilityIfNeeded()
            }
        }
    }

    private var externalLaneChrome: some View {
        VStack {
            consentActionBar
            externalLaneBody
        }
    }

    @ViewBuilder
    private var consentActionBar: some View {
        if viewModel.isConsentVisible {
            Button(CopperSignalBits.decode(CopperSignalBits.consentLabel)) {
                withAnimation {
                    viewModel.activeSurface = .quasarLocalLane
                    quasarRefreshInAppReviewEligibilityIfNeeded()
                }
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 32)
            .padding(.vertical, 12)
            .background(.black)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .padding()
        }
    }

    @ViewBuilder
    private var externalLaneBody: some View {
        if let url = viewModel.externalLaneURLString {
            QuasarViewportBridge(url: url, viewModel: viewModel)
        }
    }

    private func quasarRefreshInAppReviewEligibilityIfNeeded() {
        QuasarStoreScoreBroker.shared.quasarRequestInAppReviewAfterEligibilityDelay()
    }
}
