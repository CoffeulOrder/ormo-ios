import Foundation
import SwiftUI

@Observable
final class LoginViewModel {

    var emailLocalPart: String = ""
    var password: String = ""
    var isPasswordVisible = false

    var schoolEmailDomains: [String] = []
    var selectedSchoolEmailDomain: String = ""
    var isSchoolEmailDomainSheetVisible = false
    var hasMultipleSchoolEmailDomains: Bool { schoolEmailDomains.count > 1 }

    var passwordErrorMessage: String?
    var emailShakeTrigger: Int = 0
    var passwordShakeTrigger: Int = 0

    var lockoutRemainingSeconds: Int = 0
    var isLockedOut: Bool { lockoutRemainingSeconds > 0 }
    var isLoginSucceeded = false
    private(set) var isSubmitting = false
    private(set) var studentReverificationEmail: String?
    var isSnackbarVisible = false
    var snackbarMessage = "비밀번호 입력 횟수를 초과했어요"
    var snackbarIcon: ImageResource = .alertIconLarge
    var isRestrictedAccountDialogVisible = false
    var isPasswordResetRequested = false

    var lockoutCountdownText: String {
        let minutes = lockoutRemainingSeconds / 60
        let seconds = lockoutRemainingSeconds % 60
        return String(format: "%d:%02d 후 로그인", minutes, seconds)
    }

    private let authRepository: AuthRepository
    private let verificationCodeRepository: VerificationCodeRepository
    private var studentReverificationPassword: String?
    private let schoolEmailDomainRepository: SchoolEmailDomainRepository
    private var lockedEmail: String?
    private var countdownTask: Task<Void, Never>?
    private var snackbarTask: Task<Void, Never>?

    init(
        authRepository: AuthRepository = AppContainer.shared.authRepository,
        verificationCodeRepository: VerificationCodeRepository = AppContainer.shared.verificationCodeRepository,
        schoolEmailDomainRepository: SchoolEmailDomainRepository = AppContainer.shared.schoolEmailDomainRepository
    ) {
        self.authRepository = authRepository
        self.verificationCodeRepository = verificationCodeRepository
        self.schoolEmailDomainRepository = schoolEmailDomainRepository
    }

    func loadSchoolEmailDomainsIfNeeded() async {
        guard schoolEmailDomains.isEmpty else { return }
        guard let domains = try? await schoolEmailDomainRepository.fetchDomains(), !domains.isEmpty else { return }
        schoolEmailDomains = domains
        selectedSchoolEmailDomain = domains[0]
    }

    func selectSchoolEmailTapped() {
        guard hasMultipleSchoolEmailDomains else { return }
        isSchoolEmailDomainSheetVisible = true
    }

    func selectSchoolEmailDomain(_ domain: String) {
        selectedSchoolEmailDomain = domain
        isSchoolEmailDomainSheetVisible = false
    }

    func loginTapped() {
        guard !isSubmitting else { return }
        let email = "\(emailLocalPart)@\(selectedSchoolEmailDomain)"
        // isLockedOut은 메모리 값이라 앱을 강제 종료했다 바로 다시 켜면 false로 돌아온다.
        // 제출 직전에 영구 저장된 잠금도 한 번 더 확인해서, 그 경우에도 우회가 안 되게 한다.
        if let lockedUntil = LoginAttemptThrottle.activeLockedUntil(email: email) {
            startLockout(until: lockedUntil, email: email)
            return
        }
        guard !isLockedOut else { return }
        startLogin(email: email, submittedPassword: password)
    }

    // 화면에 들어올 때(백그라운드에서 돌아오는 경우 포함) 이미 걸려있는 잠금이 있으면
    // 카운트다운·버튼 비활성화를 바로 복원한다.
    func resumeLockoutIfNeeded() {
        guard !emailLocalPart.isEmpty, !selectedSchoolEmailDomain.isEmpty else { return }
        let email = "\(emailLocalPart)@\(selectedSchoolEmailDomain)"
        guard let lockedUntil = LoginAttemptThrottle.activeLockedUntil(email: email) else { return }
        startLockout(until: lockedUntil, email: email)
    }

    func completeStudentReverification(verificationToken: String) {
        guard let email = studentReverificationEmail, let submittedPassword = studentReverificationPassword else { return }
        cancelStudentReverification()
        startLogin(email: email, submittedPassword: submittedPassword, verificationToken: verificationToken)
    }

    func cancelStudentReverification() {
        studentReverificationEmail = nil
        studentReverificationPassword = nil
    }

    private func startLogin(email: String, submittedPassword: String, verificationToken: String? = nil) {
        isSubmitting = true
        Task {
            defer { isSubmitting = false }
            do {
                try await authRepository.login(email: email, password: submittedPassword, verificationToken: verificationToken)
                LoginAttemptThrottle.clear(email: email)
                password = ""
                passwordErrorMessage = nil
                isLoginSucceeded = true
            } catch let failure as LoginFailure {
                if let lockedUntil = failure.lockedUntil {
                    startLockout(until: lockedUntil, email: email)
                    return
                }
                if failure.requiresStudentReverification {
                    guard verificationToken == nil else {
                        passwordErrorMessage = "재학생 인증을 완료하지 못했어요. 다시 로그인해주세요"
                        return
                    }
                    do {
                        try await verificationCodeRepository.requestCode(email: email, purpose: .studentReverification)
                        studentReverificationPassword = submittedPassword
                        studentReverificationEmail = email
                        passwordErrorMessage = nil
                    } catch {
                        passwordErrorMessage = "인증 메일을 보내지 못했어요. 다시 시도해주세요"
                    }
                    return
                }
                if failure.isAccountRestricted {
                    isRestrictedAccountDialogVisible = true
                    return
                }
                if failure.isEmailInvalid || failure.isPasswordInvalid {
                    if let lockedUntil = LoginAttemptThrottle.recordFailure(email: email) {
                        startLockout(until: lockedUntil, email: email)
                        return
                    }
                    passwordErrorMessage = "이메일이나 비밀번호를 다시 확인해 주세요"
                    emailShakeTrigger += 1
                    passwordShakeTrigger += 1
                    try? await Task.sleep(for: .seconds(1))
                }
            } catch {
                passwordErrorMessage = verificationToken == nil
                    ? "로그인하지 못했어요. 다시 시도해주세요"
                    : "재학생 인증을 완료하지 못했어요. 다시 로그인해주세요"
            }
        }
    }

    func forgotPasswordTapped() {
        isPasswordResetRequested = true
    }

    // 재설정을 완료한 계정의 잠금만 성공 응답 시점에 해제한다.
    func passwordResetSucceeded(email: String) {
        guard lockedEmail?.caseInsensitiveCompare(email) == .orderedSame else { return }
        clearLockout()
        if "\(emailLocalPart)@\(selectedSchoolEmailDomain)".caseInsensitiveCompare(email) == .orderedSame {
            password = ""
            passwordErrorMessage = nil
        }
    }

    // 완료 화면에서 "로그인하기"를 누르면 재설정한 계정으로 로그인 폼을 전환한다.
    func passwordResetCompleted(email: String) {
        let parts = email.split(separator: "@", maxSplits: 1)
        emailLocalPart = parts.first.map(String.init) ?? ""
        if parts.count > 1 {
            selectedSchoolEmailDomain = String(parts[1])
        }
        password = ""
        passwordErrorMessage = nil
        clearLockout()
        presentToast("비밀번호를 변경했어요")
    }

    private func clearLockout() {
        countdownTask?.cancel()
        countdownTask = nil
        if let lockedEmail {
            LoginAttemptThrottle.clear(email: lockedEmail)
        }
        lockedEmail = nil
        lockoutRemainingSeconds = 0
    }

    // 비밀번호 변경·탈퇴 등 다른 화면에서 로그아웃된 뒤 로그인 화면에 띄워줄 토스트.
    func presentToast(_ message: String) {
        snackbarMessage = message
        snackbarIcon = .toastSuccessIcon
        showSnackbar()
    }

    func dismissRestrictedAccountDialog() {
        isRestrictedAccountDialogVisible = false
    }

    func contactSupportTapped() {
        // TODO: 고객센터 문의 채널 연결 (카카오 채널·메일 중 확인 필요)
        isRestrictedAccountDialogVisible = false
    }

    private func startLockout(until lockedUntil: Date, email: String) {
        lockedEmail = email
        lockoutRemainingSeconds = max(0, Int(ceil(lockedUntil.timeIntervalSinceNow)))
        snackbarMessage = "비밀번호 입력 횟수를 초과했어요"
        snackbarIcon = .alertIconLarge
        showSnackbar()

        countdownTask?.cancel()
        countdownTask = Task {
            while lockoutRemainingSeconds > 0 {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled else { return }
                lockoutRemainingSeconds = max(0, Int(ceil(lockedUntil.timeIntervalSinceNow)))
            }
            lockedEmail = nil
        }
    }

    private func showSnackbar() {
        isSnackbarVisible = true
        snackbarTask?.cancel()
        snackbarTask = Task {
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled else { return }
            isSnackbarVisible = false
        }
    }
}
