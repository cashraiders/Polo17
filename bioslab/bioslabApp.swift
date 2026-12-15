import SwiftUI

@main
struct CoppertraceApp: App {
    @UIApplicationDelegateAdaptor(QuasarAppLifecycleAnchor.self) var appDelegate

    var body: some Scene {
        WindowGroup {
            QuasarPortalShell(loader: CopperStartupView()) {
                CopperRootView()
            }
        }
    }
}
