import Foundation

enum ReceiptLoadState: Equatable {
    case loading
    case loaded
    case failed(message: String)
}

@Observable
final class ReceiptViewModel {
    private(set) var receipt: Receipt?
    private(set) var loadState: ReceiptLoadState = .loading

    private let orderId: Int
    private let receiptRepository: ReceiptRepository

    init(orderId: Int, receiptRepository: ReceiptRepository = AppContainer.shared.receiptRepository) {
        self.orderId = orderId
        self.receiptRepository = receiptRepository
    }

    func load() async {
        loadState = .loading
        do {
            receipt = try await receiptRepository.fetchReceipt(orderId: orderId)
            loadState = .loaded
        } catch let error as APIError {
            loadState = .failed(message: Self.message(for: error))
        } catch {
            loadState = .failed(message: "영수증을 불러오지 못했어요. 다시 시도해주세요")
        }
    }

    private static func message(for error: APIError) -> String {
        switch (error.statusCode, error.serverCode) {
        case (403, "AUTH_005"): "이용할 수 없는 계정이에요"
        case (404, "OD005"): "주문을 찾을 수 없어요"
        case (409, "PY009"): "아직 결제 승인 내역이 없어요"
        default: "영수증을 불러오지 못했어요. 다시 시도해주세요"
        }
    }
}
