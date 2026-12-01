import Foundation

// 이용 제한 계정 테스트: restricted@eulji.ac.kr (비밀번호 무관)
// 그 외에는 LocalStore에 실제로 등록된 계정(데모 계정 ormo@eulji.ac.kr / ormo1234 포함)으로 로그인된다.
struct MockAuthRepository: AuthRepository {
    func login(email: String, password: String, verificationToken: String?) async throws {
        let normalizedEmail = email.lowercased()

        if normalizedEmail == "restricted@eulji.ac.kr" {
            throw LoginFailure(isAccountRestricted: true)
        }

        let account = LocalStore.shared.account(for: normalizedEmail)
        let isEmailInvalid = account == nil
        let isPasswordInvalid = account?.password != password

        guard !isEmailInvalid, !isPasswordInvalid, let account else {
            throw LoginFailure(isEmailInvalid: isEmailInvalid, isPasswordInvalid: isPasswordInvalid)
        }

        LocalStore.shared.login(email: account.email)
        // RootView가 세션을 TokenStore 기준으로 판단하므로, Mock 모드에서도 토큰을 남겨
        // 자동 로그인이 실서버와 똑같이 동작하게 한다(값 자체는 쓰이지 않는 자리채움).
        TokenStore.shared.save(accessToken: "mock-access-token", refreshToken: "mock-refresh-token")
    }

    func logout() async throws {
        LocalStore.shared.logout()
        TokenStore.shared.clear()
    }
}
