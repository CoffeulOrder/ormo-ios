import Foundation
import Testing
@testable import ORMO

@MainActor
struct MeetingOrderAndAuthTests {
    @Test func successfulCancellationDisplaysServerOrder() async {
        var final = Order.mock(orderId: 27, storeName: "테스트 매장")
        final.status = .userCancelled
        final.cancelable = false
        final.refundStatus = "REQUESTED"
        let model = cancellationModel(latest: final)

        let result = await model.cancelOrder()

        #expect(result == .succeeded)
        #expect(model.order.status == .userCancelled)
        #expect(model.order.refundStatus == "REQUESTED")
        #expect(!model.order.canCancel)
    }

    @Test func cancellationConflictRefreshesActualStatus() async {
        var final = Order.mock(orderId: 27, storeName: "테스트 매장")
        final.status = .accepted
        final.cancelable = false
        let model = cancellationModel(
            latest: final,
            failure: .server(code: "OD008", message: "이미 처리된 주문", status: "409")
        )

        let result = await model.cancelOrder()

        #expect(result == .unavailable)
        #expect(model.order.status == .accepted)
        #expect(!model.order.canCancel)
    }

    @Test func failedCancellationLeavesCurrentStatus() async {
        let latest = Order.mock(orderId: 27, storeName: "테스트 매장")
        let model = cancellationModel(latest: latest, failure: .invalidURL)

        let result = await model.cancelOrder()

        #expect(result == .failed)
        #expect(model.order.status == .confirming)
        #expect(model.order.canCancel)
    }

    @Test func serverCancellationFlagOverridesRequestedState() async {
        var latest = Order.mock(orderId: 27, storeName: "테스트 매장")
        latest.cancelable = false
        let model = OrderDetailViewModel(
            order: latest,
            repository: CancellationRepository(latest: latest, failure: .invalidURL),
            menuRepository: MockMenuRepository()
        )

        let result = await model.cancelOrder()

        #expect(result == .unavailable)
    }

    @Test func orderStatusReflectsServerLifecycle() {
        #expect(RemoteOrderRepository.mapStatus("REQUESTED") == .confirming)
        #expect(RemoteOrderRepository.mapStatus("ACCEPTED") == .accepted)
        #expect(RemoteOrderRepository.mapStatus("AUTO_CANCELED") == .automaticallyCancelled)
        #expect(RemoteOrderRepository.mapStatus("UNCLAIMED") == .unclaimed)
        #expect(RemoteOrderRepository.mapStatus("PARTIALLY_REFUNDED") == .partiallyRefunded)
        #expect(RemoteOrderRepository.mapStatus("REFUNDED") == .refunded)
        #expect(RemoteOrderRepository.mapStatus("NEW_SERVER_STATUS") == .unknown)
    }

    @Test func studentVerificationRetriesLoginWithProof() async {
        let auth = StudentAuthRepository()
        let verification = StudentVerificationCodeRepository()
        let model = LoginViewModel(
            authRepository: auth,
            verificationCodeRepository: verification,
            schoolEmailDomainRepository: MockSchoolEmailDomainRepository()
        )
        model.emailLocalPart = "testing"
        model.selectedSchoolEmailDomain = "eulji.ac.kr"
        model.password = "test-password"

        model.loginTapped()
        await waitForSubmission(model)

        #expect(verification.requestedEmail == "testing@eulji.ac.kr")
        #expect(verification.requestedPurpose == .studentReverification)
        #expect(model.studentReverificationEmail == "testing@eulji.ac.kr")
        #expect(!model.isLoginSucceeded)

        model.completeStudentReverification(verificationToken: "test-proof")
        await waitForSubmission(model)

        #expect(auth.submittedProof == "test-proof")
        #expect(model.isLoginSucceeded)
        #expect(model.studentReverificationEmail == nil)
        #expect(model.password.isEmpty)
    }

    @Test func pickupDeadlinePrefersServerValueAndUsesLegacyReadyTime() {
        var order = Order.mock(storeName: "테스트 매장")
        let readyAt = Date(timeIntervalSince1970: 2_000)
        let serverDeadline = Date(timeIntervalSince1970: 2_480)
        order.status = .waitingPickup
        order.waitingAt = readyAt
        order.pickupDeadline = serverDeadline

        #expect(order.resolvedPickupDeadline == serverDeadline)

        order.pickupDeadline = nil
        #expect(order.resolvedPickupDeadline == readyAt.addingTimeInterval(1_200))
    }

    @Test func wrongCurrentPasswordReturnsOriginalUnauthorizedError() {
        let data = Data(#"{"status":401,"code":"U004","message":"비밀번호가 올바르지 않아요"}"#.utf8)

        #expect(!APIClient.shouldRefresh(status: 401, requiresAuth: true, data: data))
    }

    @Test func authenticatedExpiryAllowsTokenRefresh() {
        let data = Data(#"{"status":401,"code":"C002","message":"다시 로그인해주세요"}"#.utf8)

        #expect(APIClient.shouldRefresh(status: 401, requiresAuth: true, data: data))
        #expect(!APIClient.shouldRefresh(status: 401, requiresAuth: false, data: data))
        #expect(!APIClient.shouldRefresh(status: 403, requiresAuth: true, data: data))
    }

    @Test func authenticated401WithoutEnvelopeCodeAllowsTokenRefresh() {
        let missingCode = Data(#"{"status":401}"#.utf8)
        let malformed = Data("unauthorized".utf8)

        #expect(APIClient.shouldRefresh(status: 401, requiresAuth: true, data: missingCode))
        #expect(APIClient.shouldRefresh(status: 401, requiresAuth: true, data: malformed))
    }

    @Test func accountLockDecodesBackendDeadline() throws {
        let json = """
        {
          "timestamp":"2026-12-01T10:00:00Z","status":423,"code":"AUTH_002","message":"잠금",
          "data":{"lockedUntil":"2026-12-01T10:15:00.123Z"}
        }
        """
        let response = try JSONDecoder().decode(APIEnvelope<String>.self, from: Data(json.utf8))

        #expect(response.status == "423")
        #expect(response.lockedUntil == APIDateParsing.date("2026-12-01T10:15:00.123Z"))
        #expect(response.data == nil)
    }

    @Test func nicknameInputMatchesAllowedCharactersAndLength() {
        let model = SignUpProfileViewModel(repository: MockSignUpRepository())
        model.name = "오르모123ABC"
        #expect(model.isNameValid)

        model.name = "오르모 123"
        #expect(!model.isNameValid)

        model.name = "ABCDEFGHIJ"
        #expect(!model.isNameValid)

        model.name = "오르모34!"
        #expect(!model.isNameValid)
    }

    private func waitForSubmission(_ model: LoginViewModel) async {
        for _ in 0..<100 {
            guard model.isSubmitting else { return }
            try? await Task.sleep(for: .milliseconds(10))
        }
    }

    private func cancellationModel(latest: Order, failure: APIError? = nil) -> OrderDetailViewModel {
        OrderDetailViewModel(
            order: .mock(orderId: 27, storeName: "테스트 매장"),
            repository: CancellationRepository(latest: latest, failure: failure),
            menuRepository: MockMenuRepository()
        )
    }
}

private struct CancellationRepository: OrderRepository {
    let latest: Order
    let failure: APIError?

    func createOrder(
        storeId: String,
        storeName: String,
        items: [CartLineItem],
        paymentMethod: PaymentMethod,
        withdrawalLimitAgreed: Bool
    ) async throws -> CreatedOrder {
        throw APIError.invalidURL
    }

    func retryPaymentAttempt(orderId: Int) async throws -> CreatedOrder {
        throw APIError.invalidURL
    }

    func fetchOrder(orderId: Int) async throws -> Order { latest }

    func cancelOrder(orderId: Int, reason: String?) async throws {
        if let failure { throw failure }
    }

    func fetchActiveOrderCount() async throws -> Int { 0 }
}

private final class StudentAuthRepository: AuthRepository {
    private(set) var submittedProof: String?

    func login(email: String, password: String, verificationToken: String?) async throws {
        guard let verificationToken else { throw LoginFailure(requiresStudentReverification: true) }
        submittedProof = verificationToken
    }

    func logout() async throws {}
}

private final class StudentVerificationCodeRepository: VerificationCodeRepository {
    private(set) var requestedEmail: String?
    private(set) var requestedPurpose: VerificationPurpose?

    func requestCode(email: String, purpose: VerificationPurpose) async throws {
        requestedEmail = email
        requestedPurpose = purpose
    }

    func verify(email: String, purpose: VerificationPurpose, code: String) async throws -> String {
        "test-proof"
    }
}
