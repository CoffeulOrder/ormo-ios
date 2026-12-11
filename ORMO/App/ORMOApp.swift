//
//  ORMOApp.swift
//  ORMO
//
//  Created by 성민 on 11/15/26.
//

import Sentry
import SwiftUI

@main
struct ORMOApp: App {
    @UIApplicationDelegateAdaptor(OrderPushAppDelegate.self) private var pushDelegate

    init() {
        if let dsn = AppConfig.sentryDSN {
            SentrySDK.start { options in
                options.dsn = dsn
            }
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }
}
