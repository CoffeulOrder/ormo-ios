import OSLog
import UIKit
import UserNotifications

@MainActor
final class OrderPushRegistration {
    static let shared = OrderPushRegistration()

    private let logger = Logger(subsystem: "kr.it.orso.ormo", category: "OrderPushRegistration")
    private let path = "/api/v1/devices/apns-token"
    private var deviceToken: String?

    private var environment: String? {
        switch Bundle.main.object(forInfoDictionaryKey: "ORMOAPNsEnvironment") as? String {
        case "development": "SANDBOX"
        case "production": "PRODUCTION"
        default: nil
        }
    }

    private struct Destination: Encodable {
        let token: String
        let environment: String
    }

    func refreshRegistration() async {
        guard !AppConfig.useMock, TokenStore.shared.isLoggedIn, environment != nil else { return }
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        guard TokenStore.shared.isLoggedIn else { return }
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            UIApplication.shared.registerForRemoteNotifications()
        case .denied, .notDetermined:
            await unregister()
        @unknown default:
            break
        }
    }

    func receivedDeviceToken(_ data: Data) async {
        guard !AppConfig.useMock, TokenStore.shared.isLoggedIn, let environment else { return }
        let token = data.map { String(format: "%02x", $0) }.joined()
        deviceToken = token
        do {
            try await APIClient.shared.send(Endpoint(method: .put, path: path,
                                                     body: Destination(token: token, environment: environment)))
        } catch {
            logger.info("Order push device registration will be retried when the app becomes active.")
        }
    }

    func unregister() async {
        guard let deviceToken, let environment else { return }
        self.deviceToken = nil
        UIApplication.shared.unregisterForRemoteNotifications()
        guard TokenStore.shared.isLoggedIn else { return }
        do {
            try await APIClient.shared.send(Endpoint(method: .delete, path: path,
                                                     body: Destination(token: deviceToken, environment: environment)))
        } catch {
            logger.info("Order push device removal could not be confirmed.")
        }
    }

    func registrationFailed() {
        logger.info("APNs registration failed. The app will try again when it becomes active.")
    }
}

final class OrderPushAppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions:
                     [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        Task { await OrderPushRegistration.shared.receivedDeviceToken(deviceToken) }
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        OrderPushRegistration.shared.registrationFailed()
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        guard notification.request.trigger is UNPushNotificationTrigger, TokenStore.shared.isLoggedIn else { return [] }
        return [.banner, .list, .sound]
    }
}
