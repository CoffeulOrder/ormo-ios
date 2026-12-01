import Foundation

@Observable
final class OrderDetailViewModel {
    enum CancellationResult: Equatable {
        case succeeded
        case unavailable
        case failed
    }

    private(set) var order: Order
    private(set) var isCancelling = false

    private let repository: OrderRepository
    private let menuRepository: MenuRepository
    private let autoProgress: Bool
    private var refreshRevision = 0

    init(
        orderId: Int,
        repository: OrderRepository = AppContainer.shared.orderRepository,
        menuRepository: MenuRepository = AppContainer.shared.menuRepository
    ) {
        self.repository = repository
        self.menuRepository = menuRepository
        var placeholder = Order.mock(orderId: orderId, storeName: "")
        placeholder.status = .unknown
        placeholder.cancelable = false
        self.order = placeholder
        self.autoProgress = true
    }

    // 프리뷰에서 각 상태(확인 중/만드는 중/픽업 대기/매장 취소/픽업 완료)를 바로 확인하기 위한 생성자.
    // 자동 진행 Task는 걸지 않는다 — 특정 상태를 고정해서 보는 게 목적이라서.
    init(
        order: Order,
        repository: OrderRepository = AppContainer.shared.orderRepository,
        menuRepository: MenuRepository = AppContainer.shared.menuRepository
    ) {
        self.repository = repository
        self.menuRepository = menuRepository
        self.order = order
        self.autoProgress = false
    }

    // Mock에서는 MockOrderRepository.fetchOrder 안에서 MockOrderProgressionScheduler가 알아서
    // 진행을 걸어준다(화면과 무관하게). 실서버는 그런 흉내가 필요 없으니 여기서는 저장소 구현이
    // 뭐든 그냥 fetch → 반영만 반복한다.
    private static var pollInterval: Duration { AppConfig.useMock ? .seconds(1) : .seconds(3) }

    // 화면을 보고 있는 동안 서버 주문을 다시 읽고, 취소 전 시작한 오래된 조회 결과는 건너뛴다.
    func start() async {
        guard autoProgress else { return }
        var didLoad = false
        while !Task.isCancelled {
            let revision = refreshRevision
            if let latest = try? await repository.fetchOrder(orderId: order.orderId),
               !Task.isCancelled, !isCancelling, revision == refreshRevision {
                order = latest
                if !didLoad {
                    didLoad = true
                    await OrderLiveActivityController.start(for: latest, queueCount: 3)
                } else {
                    await OrderLiveActivityController.update(for: latest)
                }
            }
            try? await Task.sleep(for: Self.pollInterval)
        }
    }

    func cancelOrder() async -> CancellationResult {
        guard !isCancelling else { return .unavailable }
        guard order.canCancel else { return .unavailable }
        isCancelling = true
        refreshRevision += 1
        defer { isCancelling = false }

        do {
            try await repository.cancelOrder(orderId: order.orderId, reason: nil)
        } catch let error as APIError where error.statusCode == 409 {
            if let latest = try? await repository.fetchOrder(orderId: order.orderId) {
                order = latest
                await OrderLiveActivityController.update(for: latest)
            } else {
                order.cancelable = false
            }
            return .unavailable
        } catch {
            return .failed
        }

        if let latest = try? await repository.fetchOrder(orderId: order.orderId) {
            order = latest
        } else {
            // 취소 요청은 이미 성공했다. 조회가 복구되면 서버의 시각과 환불 상태를 다시 가져온다.
            order.status = .userCancelled
            order.cancelable = false
        }
        await OrderLiveActivityController.end(for: order)
        return .succeeded
    }

    // 주문에 담겼던 메뉴를 장바구니에 그대로 넣을 수 있는 형태로 돌려준다. 그때 고른 옵션(optionsSummary)은
    // 그대로 가져가고, 가격·현재 품절 여부만 지금 메뉴에서 이름으로 맞춰 다시 확인한다(OrderHistoryViewModel과 동일한 방식).
    // 담긴 메뉴가 전부 품절이면 nil을 돌려준다.
    func reorderLineItems() async -> [CartLineItem]? {
        guard let menu = try? await menuRepository.fetchStoreMenu(storeId: order.storeId) else {
            return order.items.map { orderItem in
                CartLineItem(
                    id: UUID().uuidString,
                    menuItemId: orderItem.name,
                    menuItemName: orderItem.name,
                    quantity: orderItem.quantity,
                    unitPrice: order.subtotalPrice / max(order.items.count, 1),
                    optionsSummary: orderItem.optionsSummary
                )
            }
        }

        let availableItems = menu.recentOrders + menu.categories.flatMap(\.items)
        let lineItems = order.items.compactMap { orderItem -> CartLineItem? in
            guard let match = availableItems.first(where: { $0.name == orderItem.name }), !match.isSoldOut else { return nil }
            return CartLineItem(
                id: UUID().uuidString,
                menuItemId: match.id,
                menuItemName: match.name,
                quantity: orderItem.quantity,
                unitPrice: match.price,
                optionsSummary: orderItem.optionsSummary
            )
        }
        return lineItems.isEmpty ? nil : lineItems
    }
}
