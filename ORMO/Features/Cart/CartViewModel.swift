import Foundation

struct OrderUnavailableAlert: Identifiable, Hashable {
    let id = UUID()
    let title: String
    let message: String
}

@Observable
final class CartViewModel {
    let cart: CartStore
    let store: Store?
    // Figma 기본값: 테이크아웃 · 신용·체크카드가 미리 선택되어 있다(토스페이 결제수단 제거로 변경).
    var pickupMethod: PickupMethod = .takeout
    var paymentMethod: PaymentMethod = .card
    // 주문마다 다시 체크해야 한다(미리 체크 금지) — 화면을 새로 열 때마다 false로 시작한다.
    var hasAgreedToNoCancellation = false
    // nil이 아니면 "매장이 지금 주문을 못 받는다"는 Alert Dialog를 띄운다.
    var orderUnavailableAlert: OrderUnavailableAlert?
    // true가 되면 결제 확인 중 화면으로 넘어가라는 신호. 화면이 소비한 뒤 false로 되돌린다.
    var didStartPayment = false
    // 결제 확인 중 화면이 결제를 확인할 때 필요한, 방금 만든 주문(PENDING_PAYMENT).
    private(set) var createdOrder: CreatedOrder?
    var isCreatingOrder = false

    private let cafeRepository: CafeRepository
    private let orderRepository: OrderRepository

    init(
        cart: CartStore,
        store: Store?,
        cafeRepository: CafeRepository = AppContainer.shared.cafeRepository,
        orderRepository: OrderRepository = AppContainer.shared.orderRepository
    ) {
        self.cart = cart
        self.store = store
        self.cafeRepository = cafeRepository
        self.orderRepository = orderRepository
    }

    var isCheckoutEnabled: Bool { hasAgreedToNoCancellation && !cart.isEmpty && !isCreatingOrder }
    var checkoutTotalPrice: Int { cart.payableTotalPrice }

    func checkoutTapped() {
        guard let store else { return }
        Task {
            let acceptance = (try? await cafeRepository.fetchOrderAcceptance(storeId: store.id)) ?? .accepting
            switch acceptance {
            case .accepting:
                await createOrderAndStartPayment(store: store)
            case .closedForToday(let reopensAtText):
                orderUnavailableAlert = OrderUnavailableAlert(
                    title: "오늘 영업이 끝났어요",
                    message: "\(reopensAtText)부터 주문할 수 있어요"
                )
            case .paused(let resumesAtText):
                orderUnavailableAlert = OrderUnavailableAlert(
                    title: "매장이 잠시 주문을 받지 않아요",
                    message: "\(resumesAtText)부터 다시 주문할 수 있어요"
                )
            }
        }
    }

    private func createOrderAndStartPayment(store: Store) async {
        isCreatingOrder = true
        defer { isCreatingOrder = false }

        do {
            createdOrder = try await orderRepository.createOrder(
                storeId: store.id,
                storeName: store.name,
                items: cart.items,
                paymentMethod: paymentMethod,
                withdrawalLimitAgreed: hasAgreedToNoCancellation
            )
            didStartPayment = true
        } catch let error as APIError {
            orderUnavailableAlert = OrderUnavailableAlert(title: "주문할 수 없어요", message: error.serverMessage ?? "잠시 후 다시 시도해주세요")
        } catch {
            orderUnavailableAlert = OrderUnavailableAlert(title: "주문할 수 없어요", message: "잠시 후 다시 시도해주세요")
        }
    }
}
