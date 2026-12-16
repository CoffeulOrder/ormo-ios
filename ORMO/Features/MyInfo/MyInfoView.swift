// import Clarity // TEMP: Clarity 법무 검토 전까지 비활성화
import SwiftUI

struct MyInfoView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(HomeRouter.self) private var router
    @State private var viewModel = MyInfoViewModel()
    let onLogout: (String?) -> Void

    var body: some View {
        VStack(spacing: 0) {
            topNavigationBar
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.spacing8) {
                    profileCard
                    listItem("주문 내역", action: orderHistoryTapped)
                    listItem("비밀번호 바꾸기", action: changePasswordTapped)
                    listItem("권한 설정", verticalPadding: Spacing.spacing16, action: notificationSettingsTapped)
                    listItem("언어 설정", verticalPadding: Spacing.spacing16, action: languageSettingsTapped)
                    listItem("약관 및 정책", action: termsTapped)
                    listItem("로그아웃", action: logoutTapped)
                    listItem("탈퇴하기", textColor: Colors.textQuaternary, action: withdrawTapped)
                    businessInfoFooter
                }
            }
        }
        .background(Colors.backgroundDefault.ignoresSafeArea())
        // 내 정보 화면은 전체를 가린다(명세서 "5.1.1 내 정보 → 화면 전체").
        // .clarityMask() // TEMP: Clarity 법무 검토 전까지 비활성화
        .toolbar(.hidden, for: .navigationBar)
        .task {
            await viewModel.loadProfileIfNeeded()
            await viewModel.refreshOngoingOrderCount()
        }
        .alertDialogOverlay(isPresented: $viewModel.isLogoutDialogVisible) {
            AlertDialog(
                title: "로그아웃할까요?",
                message: "학교 이메일로 다시 로그인해주세요",
                secondaryTitle: "취소",
                primaryTitle: "로그아웃",
                secondaryAction: { viewModel.isLogoutDialogVisible = false },
                primaryAction: {
                    viewModel.isLogoutDialogVisible = false
                    Task {
                        await viewModel.logout()
                        onLogout(nil)
                    }
                }
            )
        }
        .alertDialogOverlay(isPresented: $viewModel.isWithdrawBlockedDialogVisible) {
            AlertDialog(
                title: "진행 중인 주문이 \(viewModel.ongoingOrderCount)건 있어요",
                message: "주문이 끝난 뒤에 탈퇴할 수 있어요",
                secondaryTitle: "닫기",
                primaryTitle: "주문 보기",
                secondaryAction: { viewModel.isWithdrawBlockedDialogVisible = false },
                primaryAction: {
                    viewModel.isWithdrawBlockedDialogVisible = false
                    router.path.append(HomeRoute.orderHistory)
                }
            )
        }
    }

    private var topNavigationBar: some View {
        ZStack {
            Text("내 정보")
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

    private var profileCard: some View {
        VStack(alignment: .leading, spacing: Spacing.spacing4) {
            Text(viewModel.profile?.name ?? "")
                .typography(Typography.bodyXlSemibold)
                .foregroundStyle(Colors.textPrimary)
            Text(viewModel.profile?.email ?? "")
                .typography(Typography.bodyMdRegular)
                .foregroundStyle(Colors.textSecondary)
            Text(viewModel.profile?.schoolName ?? "")
                .typography(Typography.bodySmRegular)
                .foregroundStyle(Colors.textTertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Spacing.spacing20)
        .background(Colors.fillNeutralWeak)
        .clipShape(RoundedRectangle(cornerRadius: Radius.xl))
        .padding(.horizontal, Spacing.spacing20)
        .padding(.top, Spacing.spacing8)
        .padding(.bottom, Spacing.spacing16)
    }

    private func listItem(
        _ title: String,
        textColor: Color = Colors.textPrimary,
        verticalPadding: CGFloat = Spacing.spacing12,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: Spacing.spacing12) {
                Text(LocalizedStringKey(title))
                    .typography(Typography.bodyMdMedium)
                    .foregroundStyle(textColor)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Image(.chevronRight)
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 20, height: 20)
                    .foregroundStyle(Colors.iconTertiary)
            }
            .padding(.horizontal, Spacing.spacing20)
            .padding(.vertical, verticalPadding)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // 사업자 정보 고지 — 전자상거래법상 쇼핑몰 화면에 상시 표기해야 하는 운영사(ORSO) 정보.
    private var businessInfoFooter: some View {
        VStack(alignment: .leading, spacing: Spacing.spacing12) {
            Image(.ormoLogo)
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(height: 24)
                .foregroundStyle(Colors.textTertiary.opacity(0.6))
                .padding(.bottom, Spacing.spacing12)

            VStack(alignment: .leading, spacing: Spacing.spacing4) {
                businessInfoRow("ORSO")
                businessInfoRow("사업자등록번호 423-13-02948 · 통신판매업 신고번호 제2026-서울마포-3093호")
                businessInfoRow("대표 고성민 · 대표번호 010-3065-0553")
                businessInfoRow("서울특별시 마포구 독막로 221-35(신수동)")
            }

            Text("© 2026 ORSO All rights reserved.")
                .typography(Typography.bodyXsMedium)
                .foregroundStyle(Colors.textQuaternary.opacity(0.6))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Spacing.spacing20)
        .padding(.top, Spacing.spacing48)
        .padding(.bottom, Spacing.spacing40)
    }

    private func businessInfoRow(_ text: String) -> some View {
        Text(LocalizedStringKey(text))
            .typography(Typography.bodyXsMedium)
            .foregroundStyle(Colors.textQuaternary.opacity(0.6))
    }

    private func orderHistoryTapped() {
        router.path.append(HomeRoute.orderHistory)
    }

    private func changePasswordTapped() {
        router.path.append(HomeRoute.changePassword)
    }

    private func notificationSettingsTapped() {
        router.path.append(HomeRoute.notificationSettings)
    }

    private func languageSettingsTapped() {
        router.path.append(HomeRoute.languageSettings)
    }

    private func termsTapped() {
        router.path.append(HomeRoute.termsAndPolicy)
    }

    private func logoutTapped() {
        viewModel.isLogoutDialogVisible = true
    }

    private func withdrawTapped() {
        if viewModel.hasOngoingOrders {
            viewModel.isWithdrawBlockedDialogVisible = true
        } else {
            router.path.append(HomeRoute.withdraw)
        }
    }
}

#Preview {
    NavigationStack {
        MyInfoView(onLogout: { _ in })
    }
    .environment(HomeRouter())
}
