import Foundation

@Observable
final class MyInfoViewModel {
    private(set) var profile: UserProfile?
    // 진행 중인 주문 수. 예전에는 LocalStore(Mock 전용 기기 저장소)를 읽어서 실서버 주문이
    // 반영되지 않고 항상 0이었다. 서버 집계(fetchActiveOrderCount)를 쓴다.
    private(set) var ongoingOrderCount = 0
    var isLogoutDialogVisible = false
    var isWithdrawBlockedDialogVisible = false

    var hasOngoingOrders: Bool { ongoingOrderCount > 0 }

    private let repository: UserProfileRepository
    private let authRepository: AuthRepository
    private let orderRepository: OrderRepository

    init(
        repository: UserProfileRepository = AppContainer.shared.userProfileRepository,
        authRepository: AuthRepository = AppContainer.shared.authRepository,
        orderRepository: OrderRepository = AppContainer.shared.orderRepository
    ) {
        self.repository = repository
        self.authRepository = authRepository
        self.orderRepository = orderRepository
    }

    func loadProfileIfNeeded() async {
        guard profile == nil else { return }
        profile = try? await repository.fetchProfile()
    }

    // 다른 화면에서 주문이 끝났을 수 있어, 화면에 들어올 때마다 다시 받는다. 조회에 실패하면
    // 0으로 두고 탈퇴를 막지 않는다 — 탈퇴 가능 여부는 서버가 최종 판단한다(repository.withdraw).
    func refreshOngoingOrderCount() async {
        ongoingOrderCount = (try? await orderRepository.fetchActiveOrderCount()) ?? 0
    }

    func logout() async {
        // 서버 로그아웃이 실패해도(네트워크 등) 기기에서는 항상 로그아웃된 것처럼 동작해야 한다.
        try? await authRepository.logout()
    }
}
