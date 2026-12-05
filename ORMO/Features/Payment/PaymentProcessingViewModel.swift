import Foundation

@Observable
final class PaymentProcessingViewModel {
    let orderId: Int
    let paymentMethod: PaymentMethod
    let totalPrice: Int
    let storeName: String
    var outcome: PaymentOutcome?
    // 결제 성공 시 받아온 주문의 픽업 번호. 주문 완료 화면에 넘겨준다.
    private(set) var completedOrderPickupNumber: Int?

    let paymentId: String
    // true면 서버가 이미 심사용 테스트 주문(APP_REVIEW)으로 접수를 끝낸 상태라, 실제 결제
    // 승인 요청(PG 호출)을 보내지 않고 주문을 조회만 해서 성공으로 처리한다.
    let isAppReviewOrder: Bool
    private let cart: CartStore
    private let orderRepository: OrderRepository
    private let paymentRepository: PaymentRepository

    init(
        orderId: Int,
        paymentId: String,
        paymentMethod: PaymentMethod,
        totalPrice: Int,
        storeName: String,
        cart: CartStore,
        isAppReviewOrder: Bool = false,
        orderRepository: OrderRepository = AppContainer.shared.orderRepository,
        paymentRepository: PaymentRepository = AppContainer.shared.paymentRepository
    ) {
        self.orderId = orderId
        self.paymentId = paymentId
        self.paymentMethod = paymentMethod
        self.totalPrice = totalPrice
        self.storeName = storeName
        self.cart = cart
        self.isAppReviewOrder = isAppReviewOrder
        self.orderRepository = orderRepository
        self.paymentRepository = paymentRepository
    }

    func submit() async {
        guard !isAppReviewOrder else {
            let order = try? await orderRepository.fetchOrder(orderId: orderId)
            cart.clearAfterSuccessfulPayment()
            completedOrderPickupNumber = order?.pickupNumber ?? 0
            outcome = .success
            return
        }

        let previousFailureCount = cart.paymentFailureCount
        let result = (try? await paymentRepository.confirmPayment(
            orderId: orderId,
            paymentId: paymentId,
            method: paymentMethod,
            totalPrice: totalPrice,
            previousFailureCount: previousFailureCount
        )) ?? .failure

        switch result {
        case .success:
            let order = try? await orderRepository.fetchOrder(orderId: orderId)
            cart.clearAfterSuccessfulPayment()
            completedOrderPickupNumber = order?.pickupNumber ?? 0
        case .failure:
            cart.recordPaymentFailure()
        case .expired:
            break
        }
        outcome = result
    }
}
