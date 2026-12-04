import Foundation

struct ReceiptSeller: Hashable {
    let businessName: String?
    let representativeName: String?
    let businessRegistrationNumber: String?
    let phone: String?
    let address: String?
}

struct ReceiptPayment: Hashable {
    let method: String
    let easyPayProvider: String?
    let maskedCardNumber: String?
    let installmentMonths: Int?
    let approvalNumber: String?
    let approvedAt: Date?
}

struct ReceiptItem: Hashable {
    let menuName: String
    let options: [String]
    let unitPrice: Int
    let quantity: Int
    let lineAmount: Int
}

struct Receipt: Hashable {
    let orderId: Int
    let storeName: String
    let pickupNumber: Int?
    let seller: ReceiptSeller
    let items: [ReceiptItem]
    let subtotalAmount: Int
    let discountAmount: Int
    let paidAmount: Int
    let refundedAmount: Int
    let refundStatus: String?
    let payment: ReceiptPayment
}

protocol ReceiptRepository {
    func fetchReceipt(orderId: Int) async throws -> Receipt
}
