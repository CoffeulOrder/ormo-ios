import Foundation

struct SignUpVerificationRequestFailure: Error {
    let isEmailAlreadyRegistered: Bool
    let isDailyLimitExceeded: Bool

    init(isEmailAlreadyRegistered: Bool = false, isDailyLimitExceeded: Bool = false) {
        self.isEmailAlreadyRegistered = isEmailAlreadyRegistered
        self.isDailyLimitExceeded = isDailyLimitExceeded
    }
}

// verificationToken이 만료되었거나(30분) 이미 다른 요청에 쓰여 폐기된 경우(EV008). 이 경우
// 이메일 인증부터 다시 받아야 한다.
struct SignUpCompletionFailure: Error {
    let requiresReverification: Bool

    init(requiresReverification: Bool = false) {
        self.requiresReverification = requiresReverification
    }
}

enum NicknameValidationFailure: Error {
    case invalid
    case alreadyInUse

    var message: String {
        switch self {
        case .invalid: "사용할 수 없는 닉네임이에요"
        case .alreadyInUse: "이미 사용 중인 닉네임이에요"
        }
    }
}

protocol SignUpRepository {
    func requestVerificationCode(email: String) async throws
    func validateNickname(_ nickname: String) async throws
    func completeSignUp(verificationToken: String, nickname: String, password: String) async throws
}
