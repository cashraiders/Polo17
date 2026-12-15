import SwiftUI

struct QuasarPrefsRegistry {
    static let shared = QuasarPrefsRegistry()

    @AppStorage("APP_STRUCT_TEXT") var text = ""
    @AppStorage("FIRST_LAUNCH") var isFirstLaunch = true
}
