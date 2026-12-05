import SwiftUI

// 서비스 이용약관·개인정보 처리방침을 회사 웹사이트(ormo.orso.it.kr)에서 그대로 불러와 보여준다.
// "내 정보 > 약관 및 정책"과 회원가입 동의 화면의 "자세히 보기"(〉) 둘 다 여기로 들어온다 —
// 외부 Safari로 나가지 않고 WKWebView로 앱 안에서 바로 보여준다.
struct WebPageView: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    let url: URL

    @State private var isLoading = true
    @State private var loadFailed = false
    @State private var reloadToken = UUID()

    var body: some View {
        VStack(spacing: 0) {
            topNavigationBar
            ZStack {
                WebView(url: url, isLoading: $isLoading, loadFailed: $loadFailed)
                    .id(reloadToken)
                    .opacity(loadFailed ? 0 : 1)

                if isLoading && !loadFailed {
                    SkeletonLoadingView()
                }

                if loadFailed {
                    errorView
                }
            }
        }
        .background(Colors.backgroundDefault.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
    }

    private var topNavigationBar: some View {
        ZStack {
            Text(LocalizedStringKey(title))
                .typography(Typography.bodyLgSemibold)
                .foregroundStyle(Colors.textStrong)

            HStack(spacing: 0) {
                Button(action: { dismiss() }) {
                    Image(.arrowBackIos)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 24, height: 24)
                        .frame(width: 40, height: 40)
                }
                .buttonStyle(.plain)

                Spacer()
            }
        }
        .padding(.horizontal, Spacing.spacing8)
        .frame(height: 56)
        .background(Colors.backgroundDefault)
    }

    private var errorView: some View {
        ResultView(
            icon: .alertCircleLargeIcon,
            title: "페이지를 불러오지 못했어요",
            message: "다시 시도해주세요",
            buttonTitle: "다시 시도",
            action: {
                loadFailed = false
                isLoading = true
                reloadToken = UUID()
            }
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }
}

#Preview {
    WebPageView(title: "서비스 이용약관", url: URL(string: "https://ormo.orso.it.kr/terms")!)
}
