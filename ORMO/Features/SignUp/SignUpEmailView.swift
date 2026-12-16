// import Clarity // TEMP: Clarity 법무 검토 전까지 비활성화
import SwiftUI

struct SignUpEmailView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(SignUpRouter.self) private var router
    @State private var viewModel = SignUpEmailViewModel()
    @State private var isTitleVisible = false
    @State private var isBottomCTAVisible = false
    @FocusState private var isEmailFocused: Bool
    var onNavigateToLogin: (String) -> Void = { _ in }

    var body: some View {
        ZStack(alignment: .top) {
            VStack(spacing: 0) {
                topNavigationBar
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        titleView
                        fieldsView
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                bottomCTA
            }
            .background(Colors.backgroundDefault.ignoresSafeArea())
            .ignoresSafeArea(.keyboard)
            .contentShape(Rectangle())
            .onTapGesture { isEmailFocused = false }

            BottomSheetContainer(isPresented: $viewModel.isSchoolEmailDomainSheetVisible) {
                SchoolEmailDomainSheet(
                    domains: viewModel.schoolEmailDomains,
                    selectedDomain: viewModel.selectedSchoolEmailDomain,
                    onSelect: viewModel.selectSchoolEmailDomain
                )
            }
            .ignoresSafeArea(edges: .bottom)
        }
        .toolbar(.hidden, for: .navigationBar)
        .task {
            await viewModel.loadSchoolEmailDomainsIfNeeded()
        }
        .onAppear {
            // Figma smart-animate 타이밍: Title 0~17.5%(350ms), Bottom CTA 6~26%(지연 120ms, 400ms), ease-out
            withAnimation(.easeOut(duration: 0.35)) {
                isTitleVisible = true
            }
            withAnimation(.easeOut(duration: 0.4).delay(0.12)) {
                isBottomCTAVisible = true
            }
        }
        .onChange(of: viewModel.emailLocalPart) {
            viewModel.emailChanged()
        }
    }

    private var topNavigationBar: some View {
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
        .padding(.horizontal, Spacing.spacing8)
        .frame(height: 56)
        .background(Colors.backgroundDefault)
    }

    private var titleView: some View {
        Text("학교 이메일을 입력해주세요")
            .typography(Typography.displayXsSemibold)
            .foregroundStyle(Colors.textPrimary)
            .padding(.horizontal, Spacing.spacing20)
            .padding(.vertical, 10) // Figma 원본값이 10px (spacing 토큰 중 일치 항목 없음)
            .frame(maxWidth: .infinity, alignment: .leading)
            .opacity(isTitleVisible ? 1 : 0)
            .offset(y: isTitleVisible ? 0 : 10)
    }

    private var fieldsView: some View {
        VStack(alignment: .leading, spacing: Spacing.spacing8) {
            Text("이메일")
                .typography(Typography.bodySmSemibold)
                .foregroundStyle(Colors.textSecondary)

            HStack(spacing: Spacing.spacing8) {
                TextField(
                    "",
                    text: $viewModel.emailLocalPart,
                    prompt: Text("ORMO").foregroundStyle(Colors.textQuaternary)
                )
                .foregroundStyle(Colors.textPrimary)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.emailAddress)
                .textContentType(.username)
                .submitLabel(.done)
                .onSubmit {
                    isEmailFocused = false
                    submitTapped()
                }
                .focused($isEmailFocused)
                // .clarityMask() // TEMP: Clarity 법무 검토 전까지 비활성화

                Text("@\(viewModel.selectedSchoolEmailDomain)")
                    .foregroundStyle(Colors.textQuaternary)

                if viewModel.hasMultipleSchoolEmailDomains {
                    Button(action: viewModel.selectSchoolEmailTapped) {
                        Image(.chevronDown)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 24, height: 24)
                    }
                    .buttonStyle(.plain)
                }
            }
            .typography(Typography.bodyMdRegular)
            .padding(.horizontal, Spacing.spacing16)
            .frame(height: 56)
            .overlay(
                RoundedRectangle(cornerRadius: Radius.lg)
                    .stroke(fieldBorderColor, lineWidth: viewModel.fieldErrorMessage != nil || isEmailFocused ? 2 : 1)
            )

            if let fieldErrorMessage = viewModel.fieldErrorMessage {
                errorFooter(fieldErrorMessage)
            } else {
                Text("학교 메일로 재학생인지 확인해요")
                    .typography(Typography.bodySmRegular)
                    .foregroundStyle(Colors.textSecondary)
            }
        }
        .padding(Spacing.spacing20)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // Figma Text Input 상태 우선순위: Invalid(빨강 2px) > Focused(브랜드 블루 2px) > Enabled(1px).
    private var fieldBorderColor: Color {
        if viewModel.fieldErrorMessage != nil { return Colors.borderDanger }
        if isEmailFocused { return Colors.fillBrand }
        return Colors.fieldBorder
    }

    private func errorFooter(_ message: String) -> some View {
        HStack(spacing: Spacing.spacing4) {
            Image(.errorIcon)
                .resizable()
                .scaledToFit()
                .frame(width: 16, height: 16)

            Text(LocalizedStringKey(message))
                .typography(Typography.bodySmRegular)
                .foregroundStyle(Colors.textDanger)
        }
    }

    private var isCTAEnabled: Bool {
        viewModel.isAlreadyRegistered || viewModel.isSubmitEnabled
    }

    private var bottomCTA: some View {
        VStack(spacing: 0) {
            LinearGradient(
                colors: [Colors.backgroundDefault.opacity(0), Colors.backgroundDefault],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: Spacing.spacing40)

            Button(action: submitTapped) {
                Group {
                    if viewModel.isLoading {
                        ProgressView()
                            .tint(Colors.textOnFill)
                    } else {
                        Text(viewModel.isAlreadyRegistered ? "로그인하기" : "인증코드 받기")
                            .typography(Typography.bodyLgSemibold)
                            .foregroundStyle(isCTAEnabled ? Colors.textOnFill : Colors.textQuaternary)
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .background(isCTAEnabled ? Colors.fillBrand : Colors.fillNeutralWeak)
                .clipShape(RoundedRectangle(cornerRadius: Radius.lg))
            }
            .buttonStyle(.plain)
            .disabled(!isCTAEnabled)
            .padding(.horizontal, Spacing.spacing20)
            .background(Colors.backgroundDefault)
        }
        .opacity(isBottomCTAVisible ? 1 : 0)
        .offset(y: isBottomCTAVisible ? 0 : 32)
    }

    private func submitTapped() {
        if viewModel.isAlreadyRegistered {
            onNavigateToLogin(viewModel.emailLocalPart)
            return
        }

        Task {
            if await viewModel.requestVerificationCode() {
                router.signUpEmail = viewModel.fullEmail
                router.push(.verificationCode)
            }
        }
    }
}

#Preview {
    SignUpEmailView()
        .environment(SignUpRouter())
}
