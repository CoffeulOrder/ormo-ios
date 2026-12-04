import Foundation

@Observable
final class OrderHistoryViewModel {
    private(set) var orders: [Order] = []
    private(set) var isLoaded = false
    var isSoldOutDialogVisible = false

    private let orderHistoryRepository: OrderHistoryRepository
    private let menuRepository: MenuRepository

    init(
        orderHistoryRepository: OrderHistoryRepository = AppContainer.shared.orderHistoryRepository,
        menuRepository: MenuRepository = AppContainer.shared.menuRepository
    ) {
        self.orderHistoryRepository = orderHistoryRepository
        self.menuRepository = menuRepository
    }

    func loadIfNeeded() async {
        guard !isLoaded else { return }
        orders = (try? await orderHistoryRepository.fetchOrderHistory()) ?? []
        isLoaded = true
    }

    func refresh() async {
        orders = (try? await orderHistoryRepository.fetchOrderHistory()) ?? orders
    }

    // 주문에 담겼던 메뉴를 장바구니에 그대로 넣을 수 있는 형태로 돌려준다. 가격·현재 품절 여부는
    // 지금 메뉴에서 이름으로 맞춰 다시 확인하고, 옵션은 OrderReorderBuilder가 이름 매칭으로
    // optionItemIds까지 복원한다(OrderDetailViewModel과 동일한 방식 — 로직은 공용).
    func reorderLineItems(for order: Order) async -> [CartLineItem]? {
        await OrderReorderBuilder.lineItems(for: order, menuRepository: menuRepository)
    }
}
