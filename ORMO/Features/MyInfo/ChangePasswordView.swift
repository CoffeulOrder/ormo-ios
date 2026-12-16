// import Clarity // TEMP: Clarity 법무 검토 전까지 비활성화
import SwiftUI

struct ChangePasswordView: View {
    private enum Field {
        case currentPassword
        case newPassword
        case confirmation
    }

    @Environment(\.dismiss) private var dismiss
    @State private var viewModel = ChangePasswordViewModel()
    @FocusState private var focusedField: Field?
    @State private var isTitleVisible = false
    @State private var isBottomCTAVisible = false

    var body: some View {
        VStack(spacing: 0) {
            topNavigationBar
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    titleView
                    fieldsView
                }
            }
            .safeAreaInset(edge: .bottom) {
                bottomCTA
            }
        }
        .background(Colors.backgroundDefault.ignoresSafeArea())
        .ignoresSafeArea(.keyboard)
        .contentShape(Rectangle())
        .onTapGesture { focusedField = nil }
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            withAnimation(.easeOut(duration: 0.35)) {
                isTitleVisible = true
            }
            withAnimation(.easeOut(duration: 0.4).delay(0.12)) {
                isBottomCTAVisible = true
            }
        }
        .alert("비밀번호를 변경했어요", isPresented: $viewModel.isCompleted) {
            Button("확인") { dismiss() }
        }
        .alert("비밀번호를 변경하지 못했어요", isPresented: $viewModel.didFail) {
            Button("확인", role: .cancel) {}
        } message: {
            Text("잠시 후 다시 시도해주세요")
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
        Text("비밀번호를 변경해주세요")
            .typography(Typography.displayXsSemibold)
            .foregroundStyle(Colors.textPrimary)
            .padding(.horizontal, Spacing.spacing20)
            .padding(.vertical, 10) // Figma 원본값이 10px (spacing 토큰 중 일치 항목 없음)
            .frame(maxWidth: .infinity, alignment: .leading)
            .opacity(isTitleVisible ? 1 : 0)
            .offset(y: isTitleVisible ? 0 : 10)
    }

    private var fieldsView: some View {
        VStack(alignment: .leading, spacing: Spacing.spacing24) {
            currentPasswordField
            newPasswordField
            passwordConfirmationField
        }
        .padding(Spacing.spacing20)
    }

    private var currentPasswordField: some View {
        VStack(alignment: .leading, spacing: Spacing.spacing8) {
            Text("현재 비밀번호")
                .typography(Typography.bodySmSemibold)
                .foregroundStyle(Colors.textSecondary)

            HStack(spacing: Spacing.spacing8) {
                Group {
                    if viewModel.isCurrentPasswordVisible {
                        TextField("", text: $viewModel.currentPassword)
                    } else {
                        SecureField("", text: $viewModel.currentPassword)
                    }
                }
                .typography(Typography.bodyMdRegular)
                .foregroundStyle(Colors.textPrimary)
                .textContentType(.password)
                .focused($focusedField, equals: .currentPassword)
                .submitLabel(.next)
                .onSubmit { focusedField = .newPassword }
                .onChange(of: viewModel.currentPassword) { viewModel.currentPasswordChanged() }
                // Clarity는 입력 필드를 자동으로 마스킹하지 않아, 비밀번호가 화면 녹화에
                // 그대로 노출되지 않도록 직접 마스킹한다.
                // .clarityMask() // TEMP: Clarity 법무 검토 전까지 비활성화

                Button(action: { viewModel.isCurrentPasswordVisible.toggle() }) {
                    Image(viewModel.isCurrentPasswordVisible ? .eyeIcon : .eyeOffIcon)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, Spacing.spacing16)
            .frame(height: 56)
            .overlay(
                RoundedRectangle(cornerRadius: Radius.lg)
                    .stroke(
                        fieldBorderColor(isFocused: focusedField == .currentPassword, isInvalid: viewModel.isCurrentPasswordInvalid),
                        lineWidth: fieldBorderWidth(isFocused: focusedField == .currentPassword, isInvalid: viewModel.isCurrentPasswordInvalid)
                    )
            )

            if viewModel.isCurrentPasswordInvalid {
                errorFooter("현재 비밀번호가 올바르지 않아요")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // Figma Text Input 상태 우선순위: Invalid(빨강 2px) > Focused(브랜드 블루 2px) > Enabled(1px).
    private func fieldBorderColor(isFocused: Bool, isInvalid: Bool) -> Color {
        if isInvalid { return Colors.borderDanger }
        if isFocused { return Colors.fillBrand }
        return Colors.fieldBorder
    }

    private func fieldBorderWidth(isFocused: Bool, isInvalid: Bool) -> CGFloat {
        (isFocused || isInvalid) ? 2 : 1
    }

    private var newPasswordField: some View {
        VStack(alignment: .leading, spacing: Spacing.spacing8) {
            Text("새 비밀번호")
                .typography(Typography.bodySmSemibold)
                .foregroundStyle(Colors.textSecondary)

            HStack(spacing: Spacing.spacing8) {
                Group {
                    if viewModel.isPasswordVisible {
                        TextField("", text: $viewModel.password)
                    } else {
                        SecureField("", text: $viewModel.password)
                    }
                }
                .typography(Typography.bodyMdRegular)
                .foregroundStyle(Colors.textPrimary)
                .textContentType(.newPassword)
                .focused($focusedField, equals: .newPassword)
                .submitLabel(.next)
                .onSubmit { focusedField = .confirmation }
                // .clarityMask() // TEMP: Clarity 법무 검토 전까지 비활성화

                Button(action: { viewModel.isPasswordVisible.toggle() }) {
                    Image(viewModel.isPasswordVisible ? .eyeIcon : .eyeOffIcon)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, Spacing.spacing16)
            .frame(height: 56)
            .overlay(
                RoundedRectangle(cornerRadius: Radius.lg)
                    .stroke(
                        fieldBorderColor(isFocused: focusedField == .newPassword, isInvalid: viewModel.isSameAsCurrentPassword),
                        lineWidth: fieldBorderWidth(isFocused: focusedField == .newPassword, isInvalid: viewModel.isSameAsCurrentPassword)
                    )
            )

            if viewModel.isSameAsCurrentPassword {
                errorFooter("기존 비밀번호와 다른 비밀번호를 입력해 주세요")
            } else {
                HStack(spacing: Spacing.spacing12) {
                    passwordRuleRow(title: "8자 이상", isSatisfied: viewModel.hasMinLength)
                    passwordRuleRow(title: "영문과 숫자 포함", isSatisfied: viewModel.hasLetterAndDigit)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func passwordRuleRow(title: String, isSatisfied: Bool) -> some View {
        HStack(spacing: Spacing.spacing4) {
            Image(isSatisfied ? .checkIconBlue : .checkIcon)
                .resizable()
                .scaledToFit()
                .frame(width: 20, height: 20)

            Text(LocalizedStringKey(title))
                .typography(Typography.bodySmMedium)
                .foregroundStyle(isSatisfied ? Colors.textBrand : Colors.textTertiary)
        }
    }

    private var passwordConfirmationField: some View {
        VStack(alignment: .leading, spacing: Spacing.spacing8) {
            Text("새 비밀번호 확인")
                .typography(Typography.bodySmSemibold)
                .foregroundStyle(Colors.textSecondary)

            HStack(spacing: Spacing.spacing8) {
                Group {
                    if viewModel.isPasswordConfirmationVisible {
                        TextField("", text: $viewModel.passwordConfirmation)
                    } else {
                        SecureField("", text: $viewModel.passwordConfirmation)
                    }
                }
                .typography(Typography.bodyMdRegular)
                .foregroundStyle(Colors.textPrimary)
                .textContentType(.newPassword)
                .focused($focusedField, equals: .confirmation)
                .submitLabel(.done)
                .onSubmit {
                    focusedField = nil
                    confirmTapped()
                }
                // .clarityMask() // TEMP: Clarity 법무 검토 전까지 비활성화

                Button(action: { viewModel.isPasswordConfirmationVisible.toggle() }) {
                    Image(viewModel.isPasswordConfirmationVisible ? .eyeIcon : .eyeOffIcon)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, Spacing.spacing16)
            .frame(height: 56)
            .overlay(
                RoundedRectangle(cornerRadius: Radius.lg)
                    .stroke(
                        fieldBorderColor(isFocused: focusedField == .confirmation, isInvalid: viewModel.isPasswordMismatched),
                        lineWidth: fieldBorderWidth(isFocused: focusedField == .confirmation, isInvalid: viewModel.isPasswordMismatched)
                    )
            )

            if viewModel.isPasswordMismatched {
                errorFooter("비밀번호가 일치하지 않아요")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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

    private var bottomCTA: some View {
        VStack(spacing: 0) {
            LinearGradient(
                colors: [Colors.backgroundDefault.opacity(0), Colors.backgroundDefault],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: Spacing.spacing40)

            Button(action: confirmTapped) {
                Text("변경하기")
                    .typography(Typography.bodyLgSemibold)
                    .foregroundStyle(viewModel.isFormValid ? Colors.textOnFill : Colors.textQuaternary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .background(viewModel.isFormValid ? Colors.fillBrand : Colors.fillNeutralWeak)
                    .clipShape(RoundedRectangle(cornerRadius: Radius.lg))
            }
            .buttonStyle(.plain)
            .disabled(!viewModel.isFormValid)
            .padding(.horizontal, Spacing.spacing20)
            .background(Colors.backgroundDefault)
        }
        .opacity(isBottomCTAVisible ? 1 : 0)
        .offset(y: isBottomCTAVisible ? 0 : 32)
    }

    private func confirmTapped() {
        Task { await viewModel.submitTapped() }
    }
}

#Preview {
    NavigationStack {
        ChangePasswordView()
    }
}
