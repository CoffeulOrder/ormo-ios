import SwiftUI

struct RootView: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var isSplashFinished = false
    // 세션 기준은 Keychain의 토큰(TokenStore) 하나다. 예전에는 LocalStore(Mock 전용 기기
    // 저장소)를 봤는데, RemoteAuthRepository는 TokenStore에만 저장해서 실서버로 로그인해도
    // 앱을 켤 때마다 로그인 화면이 다시 떴다.
    @State private var isLoggedIn = TokenStore.shared.isLoggedIn
    @State private var pendingLoginToast: String?

    var body: some View {
        if !isSplashFinished {
            // 자동 로그인 이력이 있어도 스플래시는 앱을 켤 때마다 항상 먼저 보여준다.
            SplashView(onFinished: { isSplashFinished = true })
        } else if isLoggedIn {
            // 1.1.1 매장 선택 화면이 아직 없어 임시로 RootTabView를 보여준다.
            RootTabView(onLogout: { message in
                // 세션 만료·탈퇴·비밀번호 변경 경로는 authRepository.logout()을 거치지 않아
                // 여기서 토큰을 직접 지운다(명시적 로그아웃은 이미 지운 뒤라 중복 호출해도 무해).
                TokenStore.shared.clear()
                LocalStore.shared.logout()
                pendingLoginToast = message
                isLoggedIn = false
            })
            .task(id: scenePhase) {
                guard scenePhase == .active else { return }
                await OrderPushRegistration.shared.refreshRegistration()
            }
        } else {
            LoginView(
                onAuthenticated: { isLoggedIn = true },
                pendingToastMessage: pendingLoginToast
            )
        }
    }
}

#Preview {
    RootView()
}
