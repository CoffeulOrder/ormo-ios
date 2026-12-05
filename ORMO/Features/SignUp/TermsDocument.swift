import Foundation

enum TermsDocument: Hashable {
    case serviceTerms
    case privacyPolicy

    var title: String {
        switch self {
        case .serviceTerms: "서비스 이용약관"
        case .privacyPolicy: "개인정보 처리방침"
        }
    }

    // 회사 웹사이트에 게시한 전문 페이지. 가입 동의 화면도, 내 정보 > 약관 및 정책도 같은 페이지를
    // 웹뷰로 그대로 보여준다 — 법무 문구를 앱 코드와 웹 양쪽에 따로 두지 않기 위해서다.
    var webURL: URL {
        switch self {
        case .serviceTerms: URL(string: "https://ormo.orso.it.kr/terms-inapp")!
        case .privacyPolicy: URL(string: "https://ormo.orso.it.kr/privacy-policy-inapp")!
        }
    }
}
