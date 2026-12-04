import Foundation
import SwiftUI
import Testing
import UIKit
@testable import ORMO

@MainActor
struct ReceiptTests {
    @Test func repositoryDecodesNullAndMissingPaymentAndSellerFields() async throws {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [ReceiptURLProtocol.self]
        let session = URLSession(configuration: configuration)
        defer { session.invalidateAndCancel() }
        let baseURL = try #require(URL(string: "https://receipts.example.invalid"))
        let repository = RemoteReceiptRepository(client: APIClient(baseURL: baseURL, session: session))

        let withNulls = try await repository.fetchReceipt(orderId: 42)
        #expect(withNulls.orderId == 42)
        #expect(withNulls.seller == nil)
        #expect(withNulls.payment.methodLabel == "")
        #expect(withNulls.payment.installmentLabel == "")

        let withMissingFields = try await repository.fetchReceipt(orderId: 43)
        #expect(withMissingFields.orderId == 43)
        #expect(withMissingFields.seller == nil)
        #expect(withMissingFields.payment.methodLabel == PaymentMethod.card.displayName)
        #expect(withMissingFields.payment.installmentLabel == "일시불")
    }

    @Test func localizedPaymentLabelsPreserveKnownValuesAndHideMachineCodes() {
        #expect(payment("카드 결제", code: "CARD").methodLabel == "카드 결제")
        #expect(payment("PaymentMethodCard").methodLabel == PaymentMethod.card.displayName)
        #expect(payment("EASY_PAY", provider: "NAVER_PAY").methodLabel == PaymentMethod.naverPay.displayName)
        #expect(payment("EASY_PAY", provider: "KAKAOPAY").methodLabel == PaymentMethod.kakaoPay.displayName)
        #expect(payment("EASY_PAY", provider: "UNKNOWN_PROVIDER").methodLabel == "간편결제")
        #expect(payment("NEW_METHOD").methodLabel == "기타 결제")
    }

    @Test func installmentLabelDistinguishesUnknownZeroAndPositiveValues() {
        #expect(payment("CARD").installmentLabel == "")
        #expect(payment("CARD", months: 0).installmentLabel == "일시불")
        #expect(payment("CARD", months: 1).installmentLabel == "1개월")
        #expect(payment("CARD", months: 3).installmentLabel == "3개월")
        #expect(payment("CARD", months: -1).installmentLabel == "")
    }

    @Test func latestRefundStatusIsIndependentOfTheApprovedAndRefundedAmounts() {
        let pending = exampleReceipt(status: "REQUESTED")
        #expect(pending.paidAmount == 5000)
        #expect(pending.refundedAmount == 1500)
        #expect(pending.refundStatusLabel == "최근 환불 요청 처리 중")

        let failed = exampleReceipt(status: "FAILED")
        #expect(failed.refundedAmount == 1500)
        #expect(failed.refundStatusLabel == "최근 환불 요청 실패")

        let succeeded = exampleReceipt(status: "SUCCEEDED")
        #expect(succeeded.refundedAmount == 1500)
        #expect(succeeded.refundStatusLabel == nil)
    }

    @Test func longReceiptExportRendersAddressAtBottomAndRefundTotals() throws {
        let receipt = exampleReceipt(address: "경기도 성남시 수정구 산성대로 553번길 별관 일층 학생복지관")
        let document = try ReceiptImageDocument.render(receipt: receipt, colorScheme: .light)
        let image = try #require(UIImage(data: document.imageData)?.cgImage)
        #expect(document.imageData.starts(with: [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]))
        #expect(image.width == 780)
        #expect(image.height > 1800)

        // Only the final seller row differs, so identical data would indicate clipping.
        let otherAddress = exampleReceipt(address: "경기도 성남시 수정구 산성대로 778번길 별관 일층 학생복지관")
        let changedBottom = try ReceiptImageDocument.render(receipt: otherAddress, colorScheme: .light)
        #expect(changedBottom.imageData != document.imageData)

        let noRefund = exampleReceipt(
            address: "경기도 성남시 수정구 산성대로 553번길 별관 일층 학생복지관",
            status: nil,
            refundedAmount: 0
        )
        let withoutTotals = try ReceiptImageDocument.render(receipt: noRefund, colorScheme: .light)
        let withoutTotalsImage = try #require(UIImage(data: withoutTotals.imageData)?.cgImage)
        #expect(image.height > withoutTotalsImage.height)
    }

    private func payment(
        _ method: String?,
        code: String? = nil,
        provider: String? = nil,
        months: Int? = nil
    ) -> ReceiptPayment {
        ReceiptPayment(
            method: method,
            methodCode: code,
            easyPayProvider: provider,
            maskedCardNumber: nil,
            installmentMonths: months,
            approvalNumber: nil,
            approvedAt: nil
        )
    }

    private func exampleReceipt(
        address: String = "",
        status: String? = "REQUESTED",
        refundedAmount: Int = 1500
    ) -> Receipt {
        Receipt(
            orderId: 42,
            storeName: "을지대학교 성남캠퍼스 학생복지관 후문 범석관 카페 오르소 매장",
            pickupNumber: 4,
            seller: ReceiptSeller(
                businessName: "대학생복지지원협동조합 성남캠퍼스 학생복지관 범석관 매장",
                representativeName: nil,
                businessRegistrationNumber: nil,
                phone: nil,
                address: address
            ),
            items: (1...20).map {
                ReceiptItem(
                    menuName: "계절 한정 얼음 가득 복숭아 과일차 \($0)",
                    options: ["샷 추가", "우유 변경", "얼음 적게", "기본 당도 선택"],
                    unitPrice: 250,
                    quantity: 1,
                    lineAmount: 250
                )
            },
            subtotalAmount: 5000,
            discountAmount: 0,
            paidAmount: 5000,
            refundedAmount: refundedAmount,
            refundStatus: status,
            payment: payment("CARD", months: 0)
        )
    }
}

private final class ReceiptURLProtocol: URLProtocol, @unchecked Sendable {
    override class func canInit(with request: URLRequest) -> Bool { true }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url,
              url.host == "receipts.example.invalid",
              request.httpMethod == "GET",
              ["/api/v1/orders/42/receipt", "/api/v1/orders/43/receipt"].contains(url.path),
              let response = HTTPURLResponse(
                  url: url, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: nil
              ) else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }

        let withNulls = url.path.contains("/42/")
        let seller = withNulls ? #""seller": null,"# : ""
        let payment = withNulls ? #"{"method":null,"installmentMonths":null}"#
            : #"{"methodCode":"CARD","installmentMonths":0}"#
        let body = """
            {"timestamp":"2026-12-05T00:00:00+09:00","status":200,"code":"SUCCESS","message":"",
             "data":{"orderId":\(withNulls ? 42 : 43),"store":{"storeId":1,"name":"테스트 매장"},
                     \(seller)
                     "items":[],"subtotalAmount":5000,"discountAmount":0,"paidAmount":5000,
                     "refundedAmount":0,"payment":\(payment)}}
            """
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}
