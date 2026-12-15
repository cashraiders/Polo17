import UIKit
import UserNotifications

public class QuasarAppLifecycleAnchor: NSObject, UIApplicationDelegate {
    public func application(
        _ app: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey : Any]? = nil
    ) -> Bool {
        quasarPrepareUserNotificationCenter(app)
        QuasarStoreScoreBroker.shared.quasarIncrementInAppReviewAppLaunchCount()

        app.registerForRemoteNotifications()

        return true
    }

    private func quasarPrepareUserNotificationCenter(_ application: UIApplication) {
        UNUserNotificationCenter.current().delegate = self

        let notePerms: UNAuthorizationOptions = [.alert, .badge, .sound]
        UNUserNotificationCenter.current().requestAuthorization(
            options: notePerms,
            completionHandler: { _, _ in }
        )
    }

    public func application(_ app: UIApplication,
                            didRegisterForRemoteNotificationsWithDeviceToken fcmToken: Data) {
        let tokenParts = fcmToken.map { data in String(format: "%02.2hhx", data) }
        let token = tokenParts.joined()

        UserDefaults.standard.set(token, forKey: CopperSignalBits.decode(CopperSignalBits.deviceTokenKey))
    }

    public func application(_ app: UIApplication,
                            didFailToRegisterForRemoteNotificationsWithError error: Error) {
    }
}

extension QuasarAppLifecycleAnchor: UNUserNotificationCenterDelegate {
    public func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }

    public func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        completionHandler()
    }
}
