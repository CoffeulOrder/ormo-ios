import Foundation

// 결제수단(카카오페이 등)은 서버가 구분하지 않는 화면 전용 값이라, 주문 생성 시점에 기억해뒀다가
// 조회할 때 같이 붙여준다. 앱을 새로 시작하면 사라지지만, 그때는 이미 지난 주문의 결제수단이라
// 다시 바뀔 일이 없어 기본값(card)으로 보여줘도 괜찮다.
private final class OrderPaymentMethodMemory {
    static let shared = OrderPaymentMethodMemory()
    private var methods: [Int: PaymentMethod] = [:]
    private init() {}

    func set(_ method: PaymentMethod, for orderId: Int) { methods[orderId] = method }
    func get(for orderId: Int) -> PaymentMethod? { methods[orderId] }
}

struct RemoteOrderRepository: OrderRepository {
    private struct OrderItemBody: Encodable {
        let menuId: Int
        let quantity: Int
        let optionItemIds: [Int]
    }

    private struct CreateOrderBody: Encodable {
        let storeId: Int
        let items: [OrderItemBody]
        let withdrawalLimitAgreed: Bool
    }

    // 테스트(@testable import ORMO)에서 mapToCreatedOrder를 직접 검증하려고 private이 아니다.
    struct PortOneCheckoutData: Decodable {
        let storeId: String
        let channelKey: String
        let paymentId: String
        let currency: String
    }

    struct PaymentData: Decodable {
        let orderName: String
        let amount: Int
        // 앱스토어 심사용 테스트 주문(pgProvider == "APP_REVIEW")은 실제 PG 결제가 없어 null이거나
        // 이 필드 자체가 없다.
        let portOne: PortOneCheckoutData?
        let pgProvider: String?
    }

    // POST /orders와 POST /orders/{orderId}/payment-attempts(재시도) 둘 다 이 모양으로 응답한다.
    struct CreateOrderResponseData: Decodable {
        let orderId: Int
        let payment: PaymentData
        // true면 서버가 이미 심사용 테스트 주문으로 접수(REQUESTED)까지 끝낸 상태다.
        let appReview: Bool?
    }

    private struct OrderItemData: Decodable {
        let menuName: String
        let options: [String]
        let quantity: Int
    }

    private struct StoreRefData: Decodable {
        let storeId: Int
        let name: String
    }

    private struct TimelineData: Decodable {
        let placedAt: String?
        let acceptedAt: String?
        let makingAt: String?
        let readyAt: String?
        let completedAt: String?
        let canceledAt: String?
        let rejectedAt: String?
        let autoCanceledAt: String?
        let unclaimedAt: String?
        let partiallyRefundedAt: String?
        let refundedAt: String?
    }

    private struct RefundData: Decodable {
        let refundedAmount: Int
    }

    private struct OrderDetailData: Decodable {
        let orderId: Int
        let status: String
        let store: StoreRefData
        let pickupNo: Int?
        let items: [OrderItemData]
        let subtotalAmount: Int
        let timeline: TimelineData
        let refundStatus: String?
        let refund: RefundData?
        let cancelable: Bool
        let pickupDeadline: String?
    }

    private struct CancelBody: Encodable {
        let reason: String?
    }

    private struct OrderListData: Decodable {
        let content: [EmptyAPIData]
    }

    func createOrder(
        storeId: String,
        storeName: String,
        items: [CartLineItem],
        paymentMethod: PaymentMethod,
        withdrawalLimitAgreed: Bool
    ) async throws -> CreatedOrder {
        guard let storeIdInt = Int(storeId) else { throw APIError.invalidURL }

        let body = CreateOrderBody(
            storeId: storeIdInt,
            items: items.map {
                OrderItemBody(
                    menuId: Int($0.menuItemId) ?? 0,
                    quantity: $0.quantity,
                    optionItemIds: $0.optionItemIds.compactMap(Int.init)
                )
            },
            withdrawalLimitAgreed: withdrawalLimitAgreed
        )

        do {
            return try await performCreate(body: body, paymentMethod: paymentMethod)
        } catch let error as APIError {
            // 이전 시도와 다른 본문으로 같은 Idempotency-Key를 재전송한 경우. 키를 새로 받아 한 번만 재시도한다.
            guard error.serverCode == "OD010" else { throw error }
            IdempotencyKeyProvider.shared.discard()
            return try await performCreate(body: body, paymentMethod: paymentMethod)
        }
    }

    private func performCreate(body: CreateOrderBody, paymentMethod: PaymentMethod) async throws -> CreatedOrder {
        let endpoint = Endpoint(
            method: .post,
            path: "/api/v1/orders",
            body: body,
            idempotencyKey: IdempotencyKeyProvider.shared.currentOrNewKey()
        )
        let data: CreateOrderResponseData = try await APIClient.shared.send(endpoint, decodingDataAs: CreateOrderResponseData.self)
        IdempotencyKeyProvider.shared.discard()
        OrderPaymentMethodMemory.shared.set(paymentMethod, for: data.orderId)
        return try Self.mapToCreatedOrder(data)
    }

    func retryPaymentAttempt(orderId: Int) async throws -> CreatedOrder {
        let endpoint = Endpoint(method: .post, path: "/api/v1/orders/\(orderId)/payment-attempts")
        let data: CreateOrderResponseData = try await APIClient.shared.send(endpoint, decodingDataAs: CreateOrderResponseData.self)
        return try Self.mapToCreatedOrder(data)
    }

    // appReview == true && pgProvider == "APP_REVIEW" 조합만 심사용 테스트 주문으로 인정한다.
    // portOne이 그냥 없다는 이유만으로는 일반 주문을 성공 처리하지 않는다 — 그 경우는 서버 응답이
    // 계약과 다른 것이므로 디코딩 에러로 실패시킨다.
    static func mapToCreatedOrder(_ data: CreateOrderResponseData) throws -> CreatedOrder {
        let isAppReviewOrder = data.appReview == true && data.payment.pgProvider == "APP_REVIEW"

        if isAppReviewOrder {
            return CreatedOrder(
                orderId: data.orderId,
                portOneStoreId: "",
                channelKey: "",
                paymentId: "APP_REVIEW",
                currency: "KRW",
                orderName: data.payment.orderName,
                amount: data.payment.amount,
                isAppReviewOrder: true
            )
        }

        guard let portOne = data.payment.portOne else {
            throw APIError.decoding(
                DecodingError.valueNotFound(
                    PortOneCheckoutData.self,
                    DecodingError.Context(codingPath: [], debugDescription: "일반 주문 응답에 포트원 결제 정보가 없어요")
                )
            )
        }

        return CreatedOrder(
            orderId: data.orderId,
            portOneStoreId: portOne.storeId,
            channelKey: portOne.channelKey,
            paymentId: portOne.paymentId,
            currency: portOne.currency,
            orderName: data.payment.orderName,
            amount: data.payment.amount,
            isAppReviewOrder: false
        )
    }

    func fetchOrder(orderId: Int) async throws -> Order {
        let endpoint = Endpoint(method: .get, path: "/api/v1/orders/\(orderId)")
        let data: OrderDetailData = try await APIClient.shared.send(endpoint, decodingDataAs: OrderDetailData.self)
        return Self.mapToOrder(data)
    }

    func cancelOrder(orderId: Int, reason: String?) async throws {
        let endpoint = Endpoint(method: .post, path: "/api/v1/orders/\(orderId)/cancel", body: CancelBody(reason: reason))
        try await APIClient.shared.send(endpoint)
    }

    func fetchActiveOrderCount() async throws -> Int {
        let endpoint = Endpoint(
            method: .get,
            path: "/api/v1/orders",
            queryItems: [URLQueryItem(name: "filter", value: "ACTIVE"), URLQueryItem(name: "size", value: "50")]
        )
        let data: OrderListData = try await APIClient.shared.send(endpoint, decodingDataAs: OrderListData.self)
        return data.content.count
    }

    static func mapStatus(_ serverStatus: String) -> OrderStatus {
        switch serverStatus {
        case "REQUESTED": .confirming
        case "ACCEPTED": .accepted
        case "PENDING_PAYMENT": .pendingPayment
        case "EXPIRED": .expired
        case "MAKING": .making
        case "READY": .waitingPickup
        case "COMPLETED": .pickedUp
        case "CANCELED": .userCancelled
        case "REJECTED": .cancelled
        case "AUTO_CANCELED": .automaticallyCancelled
        case "UNCLAIMED": .unclaimed
        case "PARTIALLY_REFUNDED": .partiallyRefunded
        case "REFUNDED": .refunded
        default: .unknown
        }
    }

    private static func mapToOrder(_ data: OrderDetailData) -> Order {
        let isRefunded = data.refundStatus == "SUCCEEDED"

        return Order(
            orderId: data.orderId,
            storeId: String(data.store.storeId),
            pickupNumber: data.pickupNo ?? 0,
            storeName: data.store.name,
            status: mapStatus(data.status),
            items: data.items.map { OrderItem(name: $0.menuName, quantity: $0.quantity, optionsSummary: $0.options.joined(separator: " | ")) },
            subtotalPrice: data.subtotalAmount,
            paymentMethod: OrderPaymentMethodMemory.shared.get(for: data.orderId) ?? .card,
            paidAt: APIDateParsing.date(data.timeline.placedAt) ?? Date(),
            confirmedAt: APIDateParsing.date(data.timeline.acceptedAt) ?? APIDateParsing.date(data.timeline.placedAt) ?? Date(),
            madeAt: APIDateParsing.date(data.timeline.makingAt),
            waitingAt: APIDateParsing.date(data.timeline.readyAt),
            pickedUpAt: APIDateParsing.date(data.timeline.completedAt),
            userCancelledAt: APIDateParsing.date(data.timeline.canceledAt ?? data.timeline.autoCanceledAt),
            refundedAt: APIDateParsing.date(data.timeline.refundedAt ?? data.timeline.partiallyRefundedAt)
                ?? (isRefunded ? APIDateParsing.date(data.timeline.canceledAt ?? data.timeline.rejectedAt) : nil),
            unclaimedAt: APIDateParsing.date(data.timeline.unclaimedAt),
            cancelable: data.cancelable,
            refundStatus: data.refundStatus,
            refundedAmount: data.refund?.refundedAmount,
            pickupDeadline: APIDateParsing.date(data.pickupDeadline)
        )
    }
}
