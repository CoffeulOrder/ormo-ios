import Foundation

struct RemoteReceiptRepository: ReceiptRepository {
    private struct StoreRefData: Decodable {
        let storeId: Int
        let name: String
    }

    private struct SellerData: Decodable {
        let businessName: String?
        let representativeName: String?
        let businessRegistrationNumber: String?
        let phone: String?
        let address: String?
    }

    private struct ReceiptItemData: Decodable {
        let menuName: String
        let options: [String]
        let unitPrice: Int
        let quantity: Int
        let lineAmount: Int
    }

    private struct PaymentData: Decodable {
        let method: String
        let easyPayProvider: String?
        let maskedCardNumber: String?
        let installmentMonths: Int?
        let approvalNumber: String?
        let approvedAt: String?
    }

    private struct ReceiptData: Decodable {
        let orderId: Int
        let store: StoreRefData
        let pickupNo: Int?
        let seller: SellerData
        let items: [ReceiptItemData]
        let subtotalAmount: Int
        let discountAmount: Int
        let paidAmount: Int
        let refundedAmount: Int
        let refundStatus: String?
        let payment: PaymentData
    }

    func fetchReceipt(orderId: Int) async throws -> Receipt {
        let endpoint = Endpoint(method: .get, path: "/api/v1/orders/\(orderId)/receipt")
        let data: ReceiptData = try await APIClient.shared.send(endpoint, decodingDataAs: ReceiptData.self)

        return Receipt(
            orderId: data.orderId,
            storeName: data.store.name,
            pickupNumber: data.pickupNo,
            seller: ReceiptSeller(
                businessName: data.seller.businessName,
                representativeName: data.seller.representativeName,
                businessRegistrationNumber: data.seller.businessRegistrationNumber,
                phone: data.seller.phone,
                address: data.seller.address
            ),
            items: data.items.map {
                ReceiptItem(
                    menuName: $0.menuName,
                    options: $0.options,
                    unitPrice: $0.unitPrice,
                    quantity: $0.quantity,
                    lineAmount: $0.lineAmount
                )
            },
            subtotalAmount: data.subtotalAmount,
            discountAmount: data.discountAmount,
            paidAmount: data.paidAmount,
            refundedAmount: data.refundedAmount,
            refundStatus: data.refundStatus,
            payment: ReceiptPayment(
                method: data.payment.method,
                easyPayProvider: data.payment.easyPayProvider,
                maskedCardNumber: data.payment.maskedCardNumber,
                installmentMonths: data.payment.installmentMonths,
                approvalNumber: data.payment.approvalNumber,
                approvedAt: APIDateParsing.date(data.payment.approvedAt)
            )
        )
    }
}
