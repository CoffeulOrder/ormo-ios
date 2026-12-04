import SwiftUI

struct LanguageSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    private let manager = AppLanguageManager.shared
    @State private var isContentVisible = false
    @State private var isRestartAlertVisible = false

    var body: some View {
        VStack(spacing: 0) {
            topNavigationBar
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(AppLanguage.allCases) { language in
                        languageRow(language)
                    }
                }
                .padding(.vertical, Spacing.spacing8)
                .opacity(isContentVisible ? 1 : 0)
                .offset(y: isContentVisible ? 0 : 10)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Colors.backgroundDefault.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            withAnimation(.easeOut(duration: 0.35)) {
                isContentVisible = true
            }
        }
        .alert("앱을 다시 시작해야 적용돼요", isPresented: $isRestartAlertVisible) {
            Button("확인", role: .cancel) {}
        } message: {
            Text("홈 화면에서 앱을 껐다가 다시 켜주세요")
        }
    }

    private var topNavigationBar: some View {
        ZStack {
            Text("언어 설정")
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

    private func languageRow(_ language: AppLanguage) -> some View {
        Button(action: { selected(language) }) {
            HStack(spacing: Spacing.spacing12) {
                Text(LocalizedStringKey(language.displayName))
                    .typography(Typography.bodyMdRegular)
                    .foregroundStyle(Colors.textPrimary)

                Spacer()

                Radio(isSelected: manager.selection == language, size: 20)
            }
            .padding(.horizontal, Spacing.spacing20)
            .padding(.vertical, Spacing.spacing16)
        }
        .buttonStyle(.plain)
    }

    private func selected(_ language: AppLanguage) {
        guard language != manager.selection else { return }
        manager.select(language)
        isRestartAlertVisible = true
    }
}

#Preview {
    NavigationStack {
        LanguageSettingsView()
    }
}
