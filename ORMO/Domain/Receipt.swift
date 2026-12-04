import Foundation

struct ReceiptSeller: Hashable {
    let businessName: String?
    let representativeName: String?
    let businessRegistrationNumber: String?
    let phone: String?
    let address: String?
}

struct ReceiptPayment: Hashable {
    let method: String?
    let methodCode: String?
    let easyPayProvider: String?
    let maskedCardNumber: String?
    let installmentMonths: Int?
    let approvalNumber: String?
    let approvedAt: Date?

    var methodLabel: String {
        let displayText = method?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let displayText, displayText.unicodeScalars.contains(where: { (0xAC00...0xD7A3).contains($0.value) }) {
            return displayText
        }

        let code = Self.normalizedCode(methodCode) ?? Self.normalizedCode(displayText)
        let provider = Self.normalizedCode(easyPayProvider)
        let providerLabel = Self.providerLabel(for: provider)

        switch code {
        case "CARD", "PAYMENTMETHODCARD":
            return PaymentMethod.card.displayName
        case "EASYPAY", "PAYMENTMETHODEASYPAY":
            return providerLabel ?? "간편결제"
        case "TRANSFER", "PAYMENTMETHODTRANSFER":
            return "계좌이체"
        case "VIRTUALACCOUNT", "PAYMENTMETHODVIRTUALACCOUNT":
            return "가상계좌"
        case "MOBILE", "PAYMENTMETHODMOBILE":
            return "휴대폰 결제"
        case nil where provider == nil:
            return ""
        default:
            return Self.providerLabel(for: code) ?? providerLabel ?? (provider == nil ? "기타 결제" : "간편결제")
        }
    }

    var installmentLabel: String {
        guard let installmentMonths, installmentMonths >= 0 else { return "" }
        return installmentMonths == 0 ? "일시불" : "\(installmentMonths)개월"
    }

    private static func normalizedCode(_ value: String?) -> String? {
        let code = value?.uppercased().filter { $0.isLetter || $0.isNumber } ?? ""
        return code.isEmpty ? nil : code
    }

    private static func providerLabel(for code: String?) -> String? {
        switch code {
        case "NAVERPAY": PaymentMethod.naverPay.displayName
        case "KAKAOPAY": PaymentMethod.kakaoPay.displayName
        case "TOSSPAY": "토스페이"
        default: nil
        }
    }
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
    let seller: ReceiptSeller?
    let items: [ReceiptItem]
    let subtotalAmount: Int
    let discountAmount: Int
    let paidAmount: Int
    let refundedAmount: Int
    let refundStatus: String?
    let payment: ReceiptPayment

    var refundStatusLabel: String? {
        switch refundStatus {
        case "REQUESTED": "최근 환불 요청 처리 중"
        case "FAILED": "최근 환불 요청 실패"
        default: nil
        }
    }
}

protocol ReceiptRepository {
    func fetchReceipt(orderId: Int) async throws -> Receipt
}
