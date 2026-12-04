import Foundation

// 실서버 영수증 API(결제·사업자 정보)를 Mock에서 재현할 방법이 없어, LocalStore의 주문으로
// 항목만 채우고 결제·사업자 정보는 고정값을 돌려준다.
struct MockReceiptRepository: ReceiptRepository {
    func fetchReceipt(orderId: Int) async throws -> Receipt {
        try? await Task.sleep(for: .seconds(0.3))
        guard let order = LocalStore.shared.orders.first(where: { $0.orderId == orderId }) else {
            throw APIError.server(code: "OD005", message: "주문을 찾을 수 없어요", status: "404")
        }

        let totalQuantity = max(order.items.reduce(0) { $0 + $1.quantity }, 1)
        let unitPrice = order.subtotalPrice / totalQuantity
        let items = order.items.map { item in
            ReceiptItem(
                menuName: item.name,
                options: item.optionsSummary.isEmpty ? [] : item.optionsSummary.components(separatedBy: " | "),
                unitPrice: unitPrice,
                quantity: item.quantity,
                lineAmount: unitPrice * item.quantity
            )
        }

        return Receipt(
            orderId: order.orderId,
            storeName: order.storeName,
            pickupNumber: order.pickupNumber,
            seller: ReceiptSeller(
                businessName: order.storeName,
                representativeName: "홍길동",
                businessRegistrationNumber: "000-00-00000",
                phone: "031-000-0000",
                address: "경기도 성남시 수정구 상성대로 567번길 1층 일부호(양지동)"
            ),
            items: items,
            subtotalAmount: order.subtotalPrice,
            discountAmount: 0,
            paidAmount: order.subtotalPrice,
            refundedAmount: order.refundedAmount ?? 0,
            refundStatus: order.refundStatus,
            payment: ReceiptPayment(
                method: "CARD",
                methodCode: nil,
                easyPayProvider: nil,
                maskedCardNumber: "1234-56**-****-7890",
                installmentMonths: nil,
                approvalNumber: "12345678",
                approvedAt: order.paidAt
            )
        )
    }
}
