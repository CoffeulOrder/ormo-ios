// import Clarity // TEMP: Clarity 법무 검토 전까지 비활성화
import SwiftUI

// 0.4.1 연간 재인증 안내 — 로그인 시도가 403 AUTH_006(이번 학기 재학생 인증 기록 없음)으로
// 막혔을 때 보여준다. 비밀번호는 이미 맞았으므로 이 화면은 학교 이메일 인증코드 발송까지만
// 맡고, 실제 로그인 재시도(verificationToken 포함)는 호출부(LoginView/LoginViewModel)가 한다.
struct StudentReverificationView: View {
    @State private var viewModel: StudentReverificationViewModel
    @FocusState private var isEmailFocused: Bool
    var onCodeRequested: (String) -> Void = { _ in }

    init(email: String, onCodeRequested: @escaping (String) -> Void = { _ in }) {
        _viewModel = State(initialValue: StudentReverificationViewModel(email: email))
        self.onCodeRequested = onCodeRequested
    }

    var body: some View {
        ZStack(alignment: .top) {
            VStack(spacing: 0) {
                topNavigationBar
                ScrollView {
                    VStack(spacing: 0) {
                        illustration
                        titleView
                        fieldsView
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                bottomCTA
            }
            .background(backgroundGradient.ignoresSafeArea())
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
        .onChange(of: viewModel.emailLocalPart) {
            viewModel.emailChanged()
        }
    }

    // Figma Form 패널의 blue-50 → white 그라데이션(56.61% 지점에서 흰색 전환)을 화면 전체
    // 기준으로 근사한 값. 절대 좌표 대신 비율로 맞춘다.
    private var backgroundGradient: LinearGradient {
        LinearGradient(
            stops: [
                .init(color: Colors.baseBlue50, location: 0),
                .init(color: Colors.backgroundDefault, location: 0.55),
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    private var topNavigationBar: some View {
        HStack(spacing: 0) {
            Spacer()

            // Figma 프로토타입에 연결된 동작이 없다 — 인증을 완료할 때까지 이 화면을 계속
            // 띄워야 해서 지금은 탭해도 닫히지 않는 장식용 아이콘으로만 둔다.
            Image(.closeIcon)
                .resizable()
                .scaledToFit()
                .frame(width: 24, height: 24)
                .frame(width: 40, height: 40)
        }
        .padding(.horizontal, Spacing.spacing8)
        .frame(height: 56)
    }

    private var illustration: some View {
        Image(.studentReverificationIllustration)
            .resizable()
            .scaledToFit()
            .frame(maxWidth: .infinity)
            .padding(.horizontal, Spacing.spacing20)
            .padding(.top, Spacing.spacing20)
    }

    private var titleView: some View {
        Text("재학생 인증을 \n다시 해주세요")
            .typography(Typography.displayXsSemibold)
            .foregroundStyle(Colors.textPrimary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, Spacing.spacing20)
            .padding(.vertical, 10) // Figma 원본값이 10px (spacing 토큰 중 일치 항목 없음)
    }

    private var fieldsView: some View {
        VStack(alignment: .leading, spacing: Spacing.spacing8) {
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
            .background(Colors.backgroundDefault)
            .overlay(
                RoundedRectangle(cornerRadius: Radius.lg)
                    .stroke(fieldBorderColor, lineWidth: viewModel.fieldErrorMessage != nil || isEmailFocused ? 2 : 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: Radius.lg))

            if let fieldErrorMessage = viewModel.fieldErrorMessage {
                errorFooter(fieldErrorMessage)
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

            Text(message)
                .typography(Typography.bodySmRegular)
                .foregroundStyle(Colors.textDanger)
        }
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
                        Text("인증코드 받기")
                            .typography(Typography.bodyLgSemibold)
                            .foregroundStyle(viewModel.isSubmitEnabled ? Colors.textOnFill : Colors.textQuaternary)
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .background(viewModel.isSubmitEnabled ? Colors.fillBrand : Colors.fillNeutralWeak)
                .clipShape(RoundedRectangle(cornerRadius: Radius.lg))
            }
            .buttonStyle(.plain)
            .disabled(!viewModel.isSubmitEnabled)
            .padding(.horizontal, Spacing.spacing20)
            .background(Colors.backgroundDefault)
        }
    }

    private func submitTapped() {
        Task {
            if await viewModel.requestVerificationCode() {
                onCodeRequested(viewModel.fullEmail)
            }
        }
    }
}

#Preview {
    StudentReverificationView(email: "ormo@eulji.ac.kr")
}
