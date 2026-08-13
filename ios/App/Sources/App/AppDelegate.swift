import UIKit

/// PushKit's VoIP registry must exist from launch, so a thin UIApplicationDelegate
/// (wired via @UIApplicationDelegateAdaptor) drives setup instead of doing it lazily
/// from a SwiftUI view's onAppear.
final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        CallManager.shared.setUpCallKit()
        CallManager.shared.setUpPushKit()
        return true
    }
}
