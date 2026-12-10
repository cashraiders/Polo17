import SwiftUI

struct CopperRootView: View {
    @State private var coordinator = CopperCoordinator()
    @State private var session = CopperSession()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        @Bindable var route = coordinator
        ZStack {
            if coordinator.phase == .splash { CopperBackdrop() }
            switch coordinator.phase {
            case .splash:
                CopperStartupView()
                    .task {
                        do {
                            try await Task.sleep(for: reduceMotion ? .milliseconds(450) : .milliseconds(1350))
                        } catch {
                            return
                        }
                        navigate(to: session.introduced ? .bench : .introduction)
                    }
            case .introduction:
                CopperIntroductionView {
                    session.finishIntroduction()
                    coordinator.open(.build)
                    navigate(to: .bench)
                }
            case .bench:
                TabView(selection: $route.tab) {
                    ForEach(CopperTab.allCases) { tab in
                        NavigationStack {
                            screen(for: tab)
                        }
                        .tabItem { Label(tab.rawValue, systemImage: tab.symbol) }
                        .tag(tab)
                    }
                }
                .sheet(item: $route.sheet) { sheet in
                    switch sheet {
                    case .rack(let slot):
                        CopperRackView(session: session, slot: slot)
                    case .findings:
                        CopperFindingsView(session: session, coordinator: coordinator)
                    case .library:
                        CopperLibraryView(session: session)
                    }
                }
            }
        }
        .tint(CopperInk.mint)
        .preferredColorScheme(.dark)
        .foregroundStyle(CopperInk.chalk)
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { session.flushPersistence() }
        }
    }

    @ViewBuilder private func screen(for tab: CopperTab) -> some View {
        switch tab {
        case .build:
            CopperBuildView(session: session, coordinator: coordinator)
                .toolbar(.hidden, for: .navigationBar)
        case .firmware:
            CopperFirmwareView(session: session, coordinator: coordinator)
                .toolbar(.hidden, for: .navigationBar)
        case .lab:
            CopperLabView(session: session, coordinator: coordinator)
                .toolbar(.hidden, for: .navigationBar)
        case .settings:
            CopperSettingsView(session: session, coordinator: coordinator)
                .toolbar(.hidden, for: .navigationBar)
        }
    }

    private func navigate(to phase: CopperCoordinator.Phase) {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.22)) {
            coordinator.phase = phase
        }
    }
}

struct CopperStartupView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 21) {
            Group {
                if reduceMotion {
                    CircuitEtching()
                } else {
                    TimelineView(.animation(minimumInterval: 1.0 / 30)) { timeline in
                        let phase = timeline.date.timeIntervalSinceReferenceDate
                            .truncatingRemainder(dividingBy: 0.92) / 0.92
                        CircuitEtching(signal: CopperInk.mint, scan: phase)
                    }
                }
            }
            .frame(width: 190, height: 190)
            .padding(22)
            .background {
                RoundedRectangle(cornerRadius: 38)
                    .fill(RadialGradient(colors: [CopperInk.turquoise.opacity(0.24), CopperInk.deep],
                                         center: .center, startRadius: 18, endRadius: 150))
            }
            .overlay {
                RoundedRectangle(cornerRadius: 38)
                    .strokeBorder(CopperInk.mint.opacity(0.22))
            }
            VStack(spacing: 8) {
                Text("BIOS Lab")
                    .font(.system(.largeTitle, weight: .heavy))
                    .tracking(-1.5)
                CopperCaption(title: "Initializing the bench", color: CopperInk.mint)
            }
        }
        .padding()
        .accessibilityElement(children: .combine)
    }
}
