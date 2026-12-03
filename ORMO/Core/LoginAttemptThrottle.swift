import Foundation

// 서버(AUTH_002)도 계정을 잠그지만, 그건 요청을 보내야만 알 수 있다. 그 전에 프런트에서
// 먼저 스팸성 연속 제출 자체를 막기 위한 보조 장치 — 이메일별로 5회 연속 실패하면 5초간
// 제출 버튼을 잠근다.
//
// 절대 시각(lockedUntil)을 UserDefaults에 저장해서 기준으로 삼는다. 메모리에 카운트다운
// 초를 들고 1초씩 깎는 방식이면 앱을 강제 종료했다 바로 재실행하는 것만으로 잠금을
// 우회할 수 있다 — UserDefaults는 앱을 꺼도·기기를 재부팅해도 남아있고, 다시 켰을 때도
// "그때로부터 5초 뒤"가 아니라 "저장해둔 절대 시각이 지났는지"만 보기 때문에 시간은
// 기기 상태와 무관하게 그대로 흐른다.
enum LoginAttemptThrottle {
    private static let failureThreshold = 5
    private static let lockDuration: TimeInterval = 5
    private static let defaults = UserDefaults.standard

    private struct Record: Codable {
        var failureCount: Int
        var lockedUntil: Date?
    }

    // 로그인 버튼을 누르기 직전·화면 진입 시 호출 — 아직 잠겨있으면 그 절대 시각을 돌려준다.
    // 지난 잠금이면 nil(흔적을 남겨두지 않고 바로 다음 recordFailure에서 자연히 덮어씌워짐).
    static func activeLockedUntil(email: String) -> Date? {
        guard let record = record(for: email), let lockedUntil = record.lockedUntil, lockedUntil > Date() else {
            return nil
        }
        return lockedUntil
    }

    // 이메일·비밀번호가 틀린 실패에서만 호출한다(계정 잠김·재학생 인증 필요 등은 대상이 아님).
    // 5번째 실패에서 잠금을 걸고 카운트를 0으로 되돌려서, 풀리면 다시 5번부터 샌다.
    @discardableResult
    static func recordFailure(email: String) -> Date? {
        var record = record(for: email) ?? Record(failureCount: 0, lockedUntil: nil)
        record.failureCount += 1
        if record.failureCount >= failureThreshold {
            record.failureCount = 0
            record.lockedUntil = Date().addingTimeInterval(lockDuration)
        }
        save(record, email: email)
        return record.lockedUntil
    }

    // 로그인 성공·비밀번호 재설정 완료 시 그 계정의 실패 기록을 지운다.
    static func clear(email: String) {
        defaults.removeObject(forKey: key(email))
    }

    private static func key(_ email: String) -> String {
        "loginAttemptThrottle.\(email.lowercased())"
    }

    private static func record(for email: String) -> Record? {
        guard let data = defaults.data(forKey: key(email)) else { return nil }
        return try? JSONDecoder().decode(Record.self, from: data)
    }

    private static func save(_ record: Record, email: String) {
        guard let data = try? JSONEncoder().encode(record) else { return }
        defaults.set(data, forKey: key(email))
    }
}
