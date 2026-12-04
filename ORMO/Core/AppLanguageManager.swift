import Foundation

enum AppLanguage: String, CaseIterable, Identifiable {
    case system
    case korean
    case english

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .system: "기기 설정"
        case .korean: "한국어"
        case .english: "English"
        }
    }

    // iOS가 실제로 언어를 전환할 때 읽는 코드. system은 오버라이드를 지워 기기 설정을 그대로 따른다.
    fileprivate var systemLanguageCodes: [String]? {
        switch self {
        case .system: nil
        case .korean: ["ko"]
        case .english: ["en"]
        }
    }
}

// 화면 문자열이 아직 전부 하드코딩된 한국어라 지금은 선택값을 저장·적용하는 구조만 만든다
// (실제 번역은 추후 작업). 적용은 UserDefaults의 AppleLanguages를 직접 덮어쓰는 방식 —
// iOS 표준 방법이지만, 이미 메모리에 올라온 리소스는 이번 실행 중엔 안 바뀌고 앱을 완전히
// 종료했다 다시 켜야 반영된다.
@Observable
final class AppLanguageManager {
    static let shared = AppLanguageManager()

    private static let selectionKey = "appLanguage.selection.v1"
    private static let systemLanguagesKey = "AppleLanguages"

    private(set) var selection: AppLanguage

    private init() {
        selection = UserDefaults.standard.string(forKey: Self.selectionKey).flatMap(AppLanguage.init(rawValue:)) ?? .system
    }

    func select(_ language: AppLanguage) {
        selection = language
        UserDefaults.standard.set(language.rawValue, forKey: Self.selectionKey)
        if let codes = language.systemLanguageCodes {
            UserDefaults.standard.set(codes, forKey: Self.systemLanguagesKey)
        } else {
            UserDefaults.standard.removeObject(forKey: Self.systemLanguagesKey)
        }
    }
}
