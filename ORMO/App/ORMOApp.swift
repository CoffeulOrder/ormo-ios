//
//  ORMOApp.swift
//  ORMO
//
//  Created by 성민 on 11/15/26.
//

// import Clarity // TEMP: Clarity 법무 검토·승인 전까지 비활성화(패키지 자체를 project.xcproj에서 뺐다)
import FirebaseCore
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

        FirebaseApp.configure()

        // TEMP: Clarity는 법무 검토·PM·대표 승인 전까지 완전히 비활성화했다. 패키지 자체를
        // project.xcproj의 "packages"·"package-product-members"에서 뺐다(Xcode/SPM은 빌드
        // 설정별 조건부 링크를 지원하지 않아 #if DEBUG만으로는 Release 바이너리에서 못 뺐다).
        // 재도입 시: 1) project.xcproj의 Clarity 관련 주석 2곳 해제, 2) 이 파일과
        // 아래 "재도입 시 해제할 파일" 목록의 `import Clarity`/`.clarityMask()`/`ClaritySDK.*` 주석 해제.
        // let clarityConfig = ClarityConfig(projectId: "ztc46rxcpr", logLevel: .verbose)
        // ClaritySDK.initialize(config: clarityConfig) // TEMP: Clarity 법무 검토 전까지 비활성화
    }

    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }
}
