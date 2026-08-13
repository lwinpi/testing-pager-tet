import SwiftUI

@main
struct VoiceIPApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var callManager = CallManager.shared

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environmentObject(callManager)
        }
    }
}
