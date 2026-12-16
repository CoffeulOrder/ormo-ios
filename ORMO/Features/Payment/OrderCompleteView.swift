// import Clarity // TEMP: Clarity 법무 검토 전까지 비활성화
import SwiftUI
import Lottie
import UserNotifications

struct OrderCompleteView: View {
    @Environment(HomeRouter.self) private var router
    let orderId: Int
    let pickupNumber: Int
    let storeName: String
    let queueCount: Int
    // 앱 심사용 테스트 주문이면 청구가 없었다는 안내 행을 보여준다.
    var isAppReviewOrder: Bool = false

    static func paymentNotice(isAppReviewOrder: Bool) -> String? {
        isAppReviewOrder ? "테스트 결제 · 실제 청구 없음" : nil
    }

    @State private var appeared = false
    @State private var showNotificationSheet = false

    private let orderRepository: OrderRepository = AppContainer.shared.orderRepository

    private struct FadeUpMotion {
        var translateY: CGFloat
        var opacity: Double = 0
    }

    private static let easeOutCurve = UnitCurve.bezier(
        startControlPoint: UnitPoint(x: 0, y: 0),
        endControlPoint: UnitPoint(x: 0.58, y: 1)
    )

    var body: some View {
        ZStack {
            GeometryReader { proxy in
                // Figma 캔버스가 375pt 기준이라, 너비 비율로 두 여백(X 아이콘-컵 31 · 컵-픽업번호 46)을
                // 같은 비율로 스케일한다. 화면 높이와 무관하게 폭에 맞춰 반응형으로 늘고 줄어든다.
                let scale = proxy.size.width / 375

                VStack(spacing: 0) {
                    topNavigationBar
                        .padding(.bottom, 31 * scale)

                    symbolView

                    pickupNumberLabel
                        .padding(.top, 46 * scale)

                    infoCard(scale: scale)
                        .padding(.top, Spacing.spacing16)

                    Spacer()

                    bottomCTA(scale: scale)
                }
                .frame(width: proxy.size.width, height: proxy.size.height, alignment: .top)
            }
            .ignoresSafeArea(.container, edges: .bottom)
            .background(Colors.backgroundDefault.ignoresSafeArea())

            if showNotificationSheet {
                NotificationPermissionSheet(onSkip: notificationSheetSkipTapped, onAllow: notificationSheetAllowTapped)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .sensoryFeedback(.success, trigger: appeared)
        .onAppear {
            appeared = true
            router.liveOrderRefreshTrigger += 1
            // 예전엔 OrderDetailViewModel.start()에서만 Live Activity를 시작해서, 이 화면에서
            // "주문 상태 보기"를 안 누르고 닫거나 추가 주문하면 Dynamic Island·알림센터에 아예
            // 안 떴다(실사용 확인). 주문이 이미 결제 완료된 시점이라 여기서 바로 시작한다 —
            // 나중에 주문 상세로 들어가도 OrderLiveActivityController.start가 이미 떠 있는
            // Activity는 다시 시작하지 않으니 중복 걱정은 없다.
            Task { await startLiveActivityIfNeeded() }
        }
    }

    private func startLiveActivityIfNeeded() async {
        guard let order = try? await orderRepository.fetchOrder(orderId: orderId) else { return }
        await OrderLiveActivityController.start(for: order, queueCount: queueCount)
    }

    private var topNavigationBar: some View {
        HStack(spacing: 0) {
            Spacer()

            Button(action: closeTapped) {
                Image(.closeIcon)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 24, height: 24)
                    .frame(width: 40, height: 40)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, Spacing.spacing8)
        .frame(height: 56)
    }

    // Lottie(ormo-cup-check-badge, 375×812 캔버스)에 "ORMO Symbol"이 Figma 시작 좌표(137,233)에서
    // 최종 좌표(137,117)로 보잉하듯 튀어 오르며 자리 잡는 모션이 통째로 들어있다. 박스는 최종 위치
    // 크기(100.54×128)만 잡고, 올라오는 동안 잠깐 아래로 넘치는 부분은 클립하지 않고 그대로 보여준다.
    private var symbolView: some View {
        Color.clear
            .frame(width: 100.54, height: 128)
            .overlay(alignment: .topLeading) {
                LottieView(animation: .named("ormo-cup-check-badge"))
                    .playbackMode(.playing(.toProgress(1, loopMode: .playOnce)))
                    .resizable()
                    .frame(width: 375, height: 812)
                    .offset(x: -137, y: -117)
                    .allowsHitTesting(false)
            }
    }

    private var pickupNumberLabel: some View {
        VStack(spacing: 0) {
            Text("픽업 번호")
                .typography(Typography.bodyXlRegular)
                .foregroundStyle(Colors.textTertiary)
            Text("\(pickupNumber)")
                .typography(Typography.display2xlSemibold)
                .foregroundStyle(Colors.textPrimary)
                // .clarityMask() // TEMP: Clarity 법무 검토 전까지 비활성화
        }
        .keyframeAnimator(initialValue: FadeUpMotion(translateY: 16), trigger: appeared) { content, motion in
            content
                .offset(y: motion.translateY)
                .opacity(motion.opacity)
        } keyframes: { _ in
            KeyframeTrack(\.translateY) {
                LinearKeyframe(16, duration: 0.6)
                LinearKeyframe(0, duration: 0.35, timingCurve: Self.easeOutCurve)
            }
            KeyframeTrack(\.opacity) {
                LinearKeyframe(0, duration: 0.6)
                LinearKeyframe(1, duration: 0.35, timingCurve: Self.easeOutCurve)
            }
        }
    }

    // Figma 원본 행간 10px(375pt 기준)을 화면 폭 비율로 스케일한다.
    private func infoCard(scale: CGFloat) -> some View {
        VStack(spacing: 10 * scale) {
            infoRow("매장", storeName)
            infoRow("내 앞 대기", "\(queueCount)건")
            infoRow("현재 상태", "매장에서 확인하고 있어요")
            if let notice = Self.paymentNotice(isAppReviewOrder: isAppReviewOrder) {
                infoRow("결제", notice)
            }
        }
        .padding(Spacing.spacing20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Colors.fillNeutralWeak)
        .clipShape(RoundedRectangle(cornerRadius: Radius.xl))
        .padding(.horizontal, Spacing.spacing20)
        .keyframeAnimator(initialValue: FadeUpMotion(translateY: 16), trigger: appeared) { content, motion in
            content
                .offset(y: motion.translateY)
                .opacity(motion.opacity)
        } keyframes: { _ in
            KeyframeTrack(\.translateY) {
                LinearKeyframe(16, duration: 0.72)
                LinearKeyframe(0, duration: 0.35, timingCurve: Self.easeOutCurve)
            }
            KeyframeTrack(\.opacity) {
                LinearKeyframe(0, duration: 0.72)
                LinearKeyframe(1, duration: 0.35, timingCurve: Self.easeOutCurve)
            }
        }
    }

    private func infoRow(_ label: String, _ value: String) -> some View {
        HStack(alignment: .top, spacing: Spacing.spacing16) {
            Text(LocalizedStringKey(label))
                .foregroundStyle(Colors.textTertiary)
                .fixedSize()
            Text(LocalizedStringKey(value))
                .foregroundStyle(Colors.textPrimary)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .typography(Typography.bodyMdRegular)
    }

    private func bottomCTA(scale: CGFloat) -> some View {
        VStack(spacing: 0) {
            LinearGradient(
                colors: [Colors.backgroundDefault.opacity(0), Colors.backgroundDefault],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: Spacing.spacing40)

            VStack(spacing: Spacing.spacing8) {
                Button(action: orderStatusTapped) {
                    Text("주문 상태 보기")
                        .typography(Typography.bodyLgSemibold)
                        .foregroundStyle(Colors.textOnFill)
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .background(Colors.fillBrand)
                        .clipShape(RoundedRectangle(cornerRadius: Radius.lg))
                }
                .buttonStyle(.plain)

                Button(action: addMoreOrderTapped) {
                    Text("추가 주문하기")
                        .typography(Typography.bodyLgSemibold)
                        .foregroundStyle(Colors.textBrand)
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .background(Colors.fillBrandWeak)
                        .clipShape(RoundedRectangle(cornerRadius: Radius.lg))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, Spacing.spacing20)
            .padding(.bottom, 32 * scale)
            .background(Colors.backgroundDefault)
        }
        .keyframeAnimator(initialValue: FadeUpMotion(translateY: 32), trigger: appeared) { content, motion in
            content
                .offset(y: motion.translateY)
                .opacity(motion.opacity)
        } keyframes: { _ in
            KeyframeTrack(\.translateY) {
                LinearKeyframe(32, duration: 0.85)
                LinearKeyframe(0, duration: 0.35, timingCurve: Self.easeOutCurve)
            }
            KeyframeTrack(\.opacity) {
                LinearKeyframe(0, duration: 0.85)
                LinearKeyframe(1, duration: 0.35, timingCurve: Self.easeOutCurve)
            }
        }
    }

    // Figma 4.5.1 알림 권한 시트 — 최초 1회만, 그리고 알림 권한이 이미 켜져 있지 않을 때만
    // 보여준다. 이미 떴던 적이 있거나(hasShownNotificationPromptBefore) 권한이 이미
    // authorized·provisional·ephemeral이면 바로 주문 상세로 넘어간다. "이미 켜져 있는지"는
    // 앱이 따로 저장한 값이 아니라 OS 실제 권한(UNUserNotificationCenter)을 그 자리에서 확인한다.
    private func orderStatusTapped() {
        guard !Self.hasShownNotificationPromptBefore else {
            router.path.append(HomeRoute.orderDetail(orderId: orderId))
            return
        }
        Task {
            let settings = await UNUserNotificationCenter.current().notificationSettings()
            let isAlreadyOn: Bool
            switch settings.authorizationStatus {
            case .authorized, .provisional, .ephemeral: isAlreadyOn = true
            case .notDetermined, .denied: isAlreadyOn = false
            @unknown default: isAlreadyOn = false
            }
            guard !isAlreadyOn else {
                Self.markNotificationPromptShown()
                router.path.append(HomeRoute.orderDetail(orderId: orderId))
                return
            }
            showNotificationSheet = true
        }
    }

    private func notificationSheetSkipTapped() {
        Self.markNotificationPromptShown()
        showNotificationSheet = false
        router.path.append(HomeRoute.orderDetail(orderId: orderId))
    }

    // OS 알림 권한 팝업을 띄운 뒤에는 허용·거부 결과와 무관하게 주문 상세로 넘어간다.
    private func notificationSheetAllowTapped() {
        Task {
            _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
            await OrderPushRegistration.shared.refreshRegistration()
            Self.markNotificationPromptShown()
            showNotificationSheet = false
            router.path.append(HomeRoute.orderDetail(orderId: orderId))
        }
    }

    private static let hasShownNotificationPromptKey = "orderComplete.hasShownNotificationPrompt"

    private static var hasShownNotificationPromptBefore: Bool {
        UserDefaults.standard.bool(forKey: hasShownNotificationPromptKey)
    }

    private static func markNotificationPromptShown() {
        UserDefaults.standard.set(true, forKey: hasShownNotificationPromptKey)
    }

    private func addMoreOrderTapped() {
        router.path = NavigationPath()
    }

    private func closeTapped() {
        router.path = NavigationPath()
    }
}

#Preview {
    OrderCompleteView(orderId: 1, pickupNumber: 27, storeName: "범석관 카페", queueCount: 3)
        .environment(HomeRouter())
}
