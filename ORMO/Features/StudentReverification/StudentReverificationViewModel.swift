import Foundation

@Observable
final class StudentReverificationViewModel {
    var emailLocalPart: String

    var schoolEmailDomains: [String] = []
    var selectedSchoolEmailDomain: String
    var isSchoolEmailDomainSheetVisible = false
    var hasMultipleSchoolEmailDomains: Bool { schoolEmailDomains.count > 1 }

    var isLoading = false
    var requestErrorMessage: String?

    // 아이디에 공백·한글·특수문자가 있으면 형식 오류 (0.1.1 로그인과 같은 규칙)
    private static let allowedCharacters = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._%+-")

    var hasValidFormat: Bool {
        !emailLocalPart.isEmpty && emailLocalPart.unicodeScalars.allSatisfy { Self.allowedCharacters.contains($0) }
    }
    var hasFormatError: Bool { !emailLocalPart.isEmpty && !hasValidFormat }

    var fieldErrorMessage: String? {
        if hasFormatError { return "이메일 형식을 확인해주세요" }
        return requestErrorMessage
    }

    var isSubmitEnabled: Bool { hasValidFormat && !isLoading }
    var fullEmail: String { "\(emailLocalPart)@\(selectedSchoolEmailDomain)" }

    private let schoolEmailDomainRepository: SchoolEmailDomainRepository
    private let verificationCodeRepository: VerificationCodeRepository

    // email: 로그인 시도가 403 AUTH_006(이번 학기 인증 기록 없음)으로 막힌 바로 그 계정 이메일.
    // 아직 로그인 전이라 토큰이 없어 fetchProfile()을 쓸 수 없고, 로그인 실패 응답에 담겨 온
    // 이메일을 그대로 쪼개 채운다. 명세서상 재인증은 "로그인하는 계정의 학교 이메일"로만
    // 통과하므로, 기본값은 이 이메일이어야 한다.
    init(
        email: String,
        schoolEmailDomainRepository: SchoolEmailDomainRepository = AppContainer.shared.schoolEmailDomainRepository,
        verificationCodeRepository: VerificationCodeRepository = AppContainer.shared.verificationCodeRepository
    ) {
        self.schoolEmailDomainRepository = schoolEmailDomainRepository
        self.verificationCodeRepository = verificationCodeRepository

        let parts = email.split(separator: "@", maxSplits: 1)
        emailLocalPart = parts.first.map(String.init) ?? ""
        selectedSchoolEmailDomain = parts.count > 1 ? String(parts[1]) : ""
    }

    func loadSchoolEmailDomainsIfNeeded() async {
        guard schoolEmailDomains.isEmpty else { return }
        guard let domains = try? await schoolEmailDomainRepository.fetchDomains(), !domains.isEmpty else { return }
        // 계정 도메인이 서버 목록에 없을 수도 있어(학교 추가 전 가입자 등), 항상 포함되게 한다.
        schoolEmailDomains = domains.contains(selectedSchoolEmailDomain) ? domains : [selectedSchoolEmailDomain] + domains
    }

    func selectSchoolEmailTapped() {
        guard hasMultipleSchoolEmailDomains else { return }
        isSchoolEmailDomainSheetVisible = true
    }

    func selectSchoolEmailDomain(_ domain: String) {
        selectedSchoolEmailDomain = domain
        isSchoolEmailDomainSheetVisible = false
    }

    func emailChanged() {
        requestErrorMessage = nil
    }

    @discardableResult
    func requestVerificationCode() async -> Bool {
        guard isSubmitEnabled else { return false }

        isLoading = true
        defer { isLoading = false }

        do {
            try await verificationCodeRepository.requestCode(email: fullEmail, purpose: .studentReverification)
            return true
        } catch {
            requestErrorMessage = "인증 메일을 보내지 못했어요. 다시 시도해주세요"
            return false
        }
    }
}
