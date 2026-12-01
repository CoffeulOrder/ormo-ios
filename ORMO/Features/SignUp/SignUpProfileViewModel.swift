import Foundation

@Observable
final class SignUpProfileViewModel {
    enum Step {
        case name
        case password
        case passwordConfirmation
    }

    static let nameMaxLength = 9
    static let passwordMinLength = 8

    var step: Step = .name

    var name: String = ""
    var password: String = ""
    var passwordConfirmation: String = ""
    var isPasswordVisible = false
    var isPasswordConfirmationVisible = false

    private(set) var isValidatingNickname = false
    var nicknameValidationMessage: String?
    private let repository: SignUpRepository

    init(repository: SignUpRepository = AppContainer.shared.signUpRepository) {
        self.repository = repository
    }
    private static let nameAllowedCharacters: CharacterSet = {
        var set = CharacterSet()
        set.insert(charactersIn: "a"..."z")
        set.insert(charactersIn: "A"..."Z")
        set.insert(charactersIn: "가"..."힣")
        set.insert(charactersIn: "0"..."9")
        return set
    }()

    var hasInvalidNameCharacters: Bool {
        !name.isEmpty && name.unicodeScalars.contains { !Self.nameAllowedCharacters.contains($0) }
    }

    var isNameValid: Bool {
        !name.isEmpty && name.count <= Self.nameMaxLength && !hasInvalidNameCharacters
    }

    var hasMinLength: Bool { password.count >= Self.passwordMinLength }
    var hasLetterAndDigit: Bool {
        password.contains { $0.isLetter } && password.contains { $0.isNumber }
    }
    var isPasswordRulesSatisfied: Bool { hasMinLength && hasLetterAndDigit }

    // 확인 칸이 다르면: 비밀번호가 서로 달라요
    var isPasswordMismatched: Bool {
        !passwordConfirmation.isEmpty && passwordConfirmation != password
    }
    var isPasswordConfirmationValid: Bool {
        !passwordConfirmation.isEmpty && passwordConfirmation == password
    }

    var isCurrentStepValid: Bool {
        switch step {
        case .name: isNameValid && !isValidatingNickname
        case .password: isPasswordRulesSatisfied
        case .passwordConfirmation: isPasswordConfirmationValid
        }
    }

    func nameChanged(to newValue: String) {
        name = String(newValue.prefix(Self.nameMaxLength))
        nicknameValidationMessage = nil
    }

    func confirmNicknameTapped() async -> Bool {
        guard isNameValid, !isValidatingNickname else { return false }
        let candidate = name
        isValidatingNickname = true
        nicknameValidationMessage = nil
        defer { isValidatingNickname = false }
        do {
            try await repository.validateNickname(candidate)
            guard name == candidate, step == .name else { return false }
            step = .password
            return true
        } catch let failure as NicknameValidationFailure {
            if name == candidate { nicknameValidationMessage = failure.message }
        } catch {
            if name == candidate { nicknameValidationMessage = "닉네임을 확인하지 못했어요. 다시 시도해주세요" }
        }
        return false
    }

    func confirmPasswordTapped() {
        guard isPasswordRulesSatisfied else { return }
        step = .passwordConfirmation
    }
}
