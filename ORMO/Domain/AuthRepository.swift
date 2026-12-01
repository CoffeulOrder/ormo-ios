import Foundation

struct LoginFailure: Error {
    let isEmailInvalid: Bool
    let isPasswordInvalid: Bool
    let isAccountRestricted: Bool
    let requiresStudentReverification: Bool
    let lockedUntil: Date?

    init(
        isEmailInvalid: Bool = false,
        isPasswordInvalid: Bool = false,
        isAccountRestricted: Bool = false,
        requiresStudentReverification: Bool = false,
        lockedUntil: Date? = nil
    ) {
        self.isEmailInvalid = isEmailInvalid
        self.isPasswordInvalid = isPasswordInvalid
        self.isAccountRestricted = isAccountRestricted
        self.requiresStudentReverification = requiresStudentReverification
        self.lockedUntil = lockedUntil
    }
}

protocol AuthRepository {
    func login(email: String, password: String, verificationToken: String?) async throws
    func logout() async throws
}
