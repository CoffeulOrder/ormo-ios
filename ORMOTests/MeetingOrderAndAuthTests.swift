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

    @Test func appReviewOrderSkipsPortOneAndIsRecognizedStrictly() throws {
        let data = RemoteOrderRepository.CreateOrderResponseData(
            orderId: 42,
            payment: RemoteOrderRepository.PaymentData(orderName: "심사용 테스트 주문", amount: 4500, portOne: nil, pgProvider: "APP_REVIEW"),
            appReview: true
        )

        let created = try RemoteOrderRepository.mapToCreatedOrder(data)

        #expect(created.isAppReviewOrder)
        #expect(created.orderId == 42)
        #expect(created.amount == 4500)
    }

    @Test func normalOrderWithPortOneIsNotTreatedAsAppReview() throws {
        let data = RemoteOrderRepository.CreateOrderResponseData(
            orderId: 1,
            payment: RemoteOrderRepository.PaymentData(
                orderName: "일반 주문",
                amount: 9000,
                portOne: RemoteOrderRepository.PortOneCheckoutData(storeId: "store-1", channelKey: "channel-1", paymentId: "payment-1", currency: "KRW"),
                pgProvider: "TOSSPAYMENTS"
            ),
            appReview: nil
        )

        let created = try RemoteOrderRepository.mapToCreatedOrder(data)

        #expect(!created.isAppReviewOrder)
        #expect(created.portOneStoreId == "store-1")
        #expect(created.paymentId == "payment-1")
    }

    @Test func normalOrderMissingPortOneFailsInsteadOfSucceedingSilently() {
        let data = RemoteOrderRepository.CreateOrderResponseData(
            orderId: 2,
            payment: RemoteOrderRepository.PaymentData(orderName: "일반 주문", amount: 9000, portOne: nil, pgProvider: nil),
            appReview: nil
        )

        #expect(throws: (any Error).self) {
            try RemoteOrderRepository.mapToCreatedOrder(data)
        }
    }

    @Test func appReviewOrderSubmissionSkipsPaymentConfirmAndFetchesOrder() async {
        let order = Order.mock(orderId: 77, pickupNumber: 15, storeName: "테스트 매장")
        let cart = CartStore()
        let paymentRepository = AssertNoConfirmPaymentRepository()
        let model = PaymentProcessingViewModel(
            orderId: 77,
            paymentId: "APP_REVIEW",
            paymentMethod: .card,
            totalPrice: 4500,
            storeName: "테스트 매장",
            cart: cart,
            isAppReviewOrder: true,
            orderRepository: CancellationRepository(latest: order, failure: nil),
            paymentRepository: paymentRepository
        )

        await model.submit()

        #expect(model.outcome == .success)
        #expect(model.completedOrderPickupNumber == 15)
        #expect(!paymentRepository.wasCalled)
    }

    @Test func appReviewOrderCompleteScreenSaysNothingWasCharged() {
        #expect(OrderCompleteView.paymentNotice(isAppReviewOrder: true) == "테스트 결제 · 실제 청구 없음")
        #expect(OrderCompleteView.paymentNotice(isAppReviewOrder: false) == nil)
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

    @Test(arguments: [
        ("COMPLETED", "픽업 완료", false),
        ("CANCELED", "주문 취소", true),
        ("REJECTED", "매장 주문 취소", true),
        ("AUTO_CANCELED", "자동 취소", true),
        ("REFUNDED", "환불 완료", false),
        ("PARTIALLY_REFUNDED", "부분 환불", false),
        ("UNCLAIMED", "미수령", false),
        ("NEW_SERVER_STATUS", "상태 확인 중", false)
    ])
    func historyShowsActualStatus(serverStatus: String, label: String, isCancelled: Bool) {
        let status = RemoteOrderRepository.mapStatus(serverStatus)
        #expect(status.historyLabel == label)
        #expect(status.isCancelled == isCancelled)
    }

    @Test func refundProgressUsesRecordedPickupTime() {
        var order = Order.mock(storeName: "테스트 매장")
        order.status = .refunded
        #expect(order.refundedProgress == [true, false, false, false])

        order.madeAt = order.paidAt
        order.waitingAt = order.paidAt
        #expect(order.refundedProgress == [true, true, true, false])

        order.pickedUpAt = order.paidAt
        #expect(order.refundedProgress == [true, true, true, true])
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

    @Test func successfulEmailResetUnlocksLoginBeforeCompletionNavigation() async {
        let login = await lockedLoginModel()
        let reset = PasswordResetNewPasswordViewModel(
            verificationToken: "email-proof",
            passwordResetRepository: ResetRepositoryStub()
        ) {
            login.passwordResetSucceeded(email: "LOCKED@g.eulji.ac.kr")
        }
        reset.password = "new-password1"
        reset.passwordConfirmation = reset.password
        await reset.submitTapped()

        #expect(reset.isCompleted)
        #expect(!login.isLockedOut)
        #expect(login.lockoutRemainingSeconds == 0)
        #expect(login.emailLocalPart == "locked")
        #expect(login.selectedSchoolEmailDomain == "g.eulji.ac.kr")
        #expect(login.password.isEmpty)
    }

    @Test func failedEmailResetKeepsTheLoginLock() async {
        let login = await lockedLoginModel()
        let reset = PasswordResetNewPasswordViewModel(
            verificationToken: "invalid-email-proof",
            passwordResetRepository: ResetRepositoryStub(failure: .invalidURL)
        ) {
            login.passwordResetSucceeded(email: "locked@g.eulji.ac.kr")
        }
        reset.password = "new-password1"
        reset.passwordConfirmation = reset.password
        await reset.submitTapped()

        #expect(!reset.isCompleted)
        #expect(login.isLockedOut)
        login.passwordResetSucceeded(email: "locked@g.eulji.ac.kr")
    }

    @Test func resetForDifferentEmailKeepsLockUntilUserSwitchesLoginForm() async {
        let login = await lockedLoginModel()
        let reset = PasswordResetNewPasswordViewModel(
            verificationToken: "email-proof",
            passwordResetRepository: ResetRepositoryStub()
        ) {
            login.passwordResetSucceeded(email: "different@g.eulji.ac.kr")
        }
        reset.password = "new-password1"
        reset.passwordConfirmation = reset.password
        await reset.submitTapped()

        #expect(reset.isCompleted)
        #expect(login.isLockedOut)
        #expect(login.emailLocalPart == "locked")

        login.passwordResetCompleted(email: "different@g.eulji.ac.kr")
        #expect(!login.isLockedOut)
        #expect(login.emailLocalPart == "different")
        #expect(login.snackbarMessage == "비밀번호를 변경했어요")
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

    private func lockedLoginModel() async -> LoginViewModel {
        let model = LoginViewModel(
            authRepository: LockedLoginRepository(),
            verificationCodeRepository: MockVerificationCodeRepository(),
            schoolEmailDomainRepository: MockSchoolEmailDomainRepository()
        )
        model.emailLocalPart = "locked"
        model.selectedSchoolEmailDomain = "g.eulji.ac.kr"
        model.password = "old-password"
        model.loginTapped()
        await waitForSubmission(model)
        #expect(model.isLockedOut)
        return model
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

private final class AssertNoConfirmPaymentRepository: PaymentRepository {
    private(set) var wasCalled = false

    func confirmPayment(
        orderId: Int,
        paymentId: String,
        method: PaymentMethod,
        totalPrice: Int,
        previousFailureCount: Int
    ) async throws -> PaymentOutcome {
        wasCalled = true
        return .success
    }
}

private struct LockedLoginRepository: AuthRepository {
    func login(email: String, password: String, verificationToken: String?) async throws {
        throw LoginFailure(lockedUntil: Date().addingTimeInterval(900))
    }

    func logout() async throws {}
}

private struct ResetRepositoryStub: PasswordResetRepository {
    var failure: APIError?

    func resetPassword(verificationToken: String, newPassword: String) async throws {
        if let failure { throw failure }
    }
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
