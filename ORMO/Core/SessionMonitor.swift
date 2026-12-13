import Foundation

// APIClient가 리프레시까지 실패해 세션을 종료시킬 때(APIError.sessionExpired) 알리는 전역 신호.
// 특정 화면(지금은 HomeMenuView)에서만 세션 만료를 감지하면, 나중에 하단 탭이 늘어났을 때
// 다른 탭에 있던 사용자는 빠져나갈 구멍이 생긴다. RootView가 이 신호를 직접 구독해서
// 어느 화면에 있든 로그인 화면으로 돌려보낸다.
@Observable
final class SessionMonitor {
    static let shared = SessionMonitor()

    // Bool 대신 카운터를 쓴다 — 두 번 연속 만료돼도(예: 재로그인 직후 다시 만료) 값이
    // 그대로면 SwiftUI의 onChange가 "안 바뀌었다"고 보고 넘어가는 걸 피하기 위해서다.
    private(set) var expiredSignal = 0

    private init() {}

    func markExpired() {
        expiredSignal += 1
    }
}
