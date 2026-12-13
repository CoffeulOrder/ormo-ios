import SwiftUI

struct RootView: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var isSplashFinished = false
    // 세션 기준은 Keychain의 토큰(TokenStore) 하나다. 예전에는 LocalStore(Mock 전용 기기
    // 저장소)를 봤는데, RemoteAuthRepository는 TokenStore에만 저장해서 실서버로 로그인해도
    // 앱을 켤 때마다 로그인 화면이 다시 떴다.
    @State private var isLoggedIn = TokenStore.shared.isLoggedIn
    @State private var pendingLoginToast: String?
    private var sessionMonitor = SessionMonitor.shared

    var body: some View {
        Group {
            if !isSplashFinished {
                // 자동 로그인 이력이 있어도 스플래시는 앱을 켤 때마다 항상 먼저 보여준다.
                SplashView(onFinished: { isSplashFinished = true })
            } else if isLoggedIn {
                // 1.1.1 매장 선택 화면이 아직 없어 임시로 RootTabView를 보여준다.
                RootTabView(onLogout: logout)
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
        // 세션 만료(APIClient의 리프레시 실패)는 어느 탭·화면에서 API를 호출하다 발생하든
        // SessionMonitor를 거쳐 여기로 모인다 — 특정 화면이 감지해줄 때만 로그인 화면으로
        // 돌아가는 게 아니라, 항상 이 경로로 돌아간다.
        .onChange(of: sessionMonitor.expiredSignal) {
            guard isLoggedIn else { return }
            logout("보안을 위해 로그아웃됐어요")
        }
    }

    // 세션 만료·탈퇴·비밀번호 변경 경로는 authRepository.logout()을 거치지 않아
    // 여기서 토큰을 직접 지운다(명시적 로그아웃은 이미 지운 뒤라 중복 호출해도 무해).
    private func logout(_ message: String?) {
        TokenStore.shared.clear()
        LocalStore.shared.logout()
        pendingLoginToast = message
        isLoggedIn = false
    }
}

#Preview {
    RootView()
}
