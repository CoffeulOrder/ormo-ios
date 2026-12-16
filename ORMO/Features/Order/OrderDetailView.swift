// import Clarity // TEMP: Clarity 법무 검토 전까지 비활성화
import SwiftUI

struct OrderDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(HomeRouter.self) private var router
    @State private var viewModel: OrderDetailViewModel

    // 팝업이 트리에 있는지(isDialogPresented)와 보이는 정도(scale·opacity)를 분리한다.
    // .transition()에 애니메이션을 붙이는 방식은 이 화면에서 실제로 재생되지 않았다(그냥 틱 하고
    // 나타남/사라짐). scaleEffect·opacity를 직접 들고 withAnimation으로 바꾸는 가장 기본적인 방식이
    // 확실히 동작한다. Figma 원본 수치(0.94→1, 212:5205)는 변화 폭이 6%뿐이라 오버슈트를 그대로
    // 구현해도 눈에 띄지 않아서, 통통 튀는 느낌이 보이도록 폭을 키우고 spring으로 바꿨다.
    @State private var isDialogPresented = false
    @State private var dialogScale: CGFloat = 0.7
    @State private var dialogOpacity: Double = 0
    @State private var dimOpacity: Double = 0
    @State private var dialogCloseTask: Task<Void, Never>?

    @State private var toast: ToastContent?
    @State private var toastTask: Task<Void, Never>?

    private static let dimAnimation = Animation.easeOut(duration: 0.2)
    private static let dialogOpenAnimation = Animation.spring(response: 0.32, dampingFraction: 0.62)
    private static let dialogCloseAnimation = Animation.easeOut(duration: 0.15)
    private static let dialogCloseDuration = 0.15

    private struct StepInfo {
        let label: String
        let time: Date?
        let color: Color
    }

    private struct ToastContent: Equatable {
        let message: String
        let tone: Snackbar.Tone
    }

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ko_KR")
        formatter.dateFormat = "yy.MM.dd (E) HH:mm"
        return formatter
    }()

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    let cart: CartStore

    init(orderId: Int, cart: CartStore) {
        _viewModel = State(initialValue: OrderDetailViewModel(orderId: orderId))
        self.cart = cart
    }

    // 특정 상태를 고정해서 보여준다. 주문 내역(완료·취소된 지난 주문)에서 상세로 들어갈 때처럼,
    // 실시간 진행 상태를 처음부터 다시 재생하면 안 되는 곳에서 쓴다.
    init(order: Order, cart: CartStore) {
        _viewModel = State(initialValue: OrderDetailViewModel(order: order))
        self.cart = cart
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            VStack(spacing: 0) {
                topNavigationBar
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        statusHeader
                        calloutSection
                        if showsOrderSteps {
                            orderStepsSection
                        }
                        thickDivider
                        orderItemsSection
                        thickDivider
                        paymentInfoSection
                    }
                    .padding(.bottom, Spacing.spacing8)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

            if let toast {
                Snackbar(message: toast.message, tone: toast.tone)
                    .padding(.bottom, Spacing.spacing16)
                    .transition(.opacity.animation(.easeOut(duration: 0.2)))
            }

        }
        .safeAreaInset(edge: .bottom) {
            bottomCTA
        }
        // safeAreaInset(bottomCTA)보다 나중에 적용해야 팝업이 CTA 위에, 딤도 CTA까지 덮으며 뜬다.
        // ZStack 안에 넣으면 safeAreaInset이 그 바깥에 별도로 합성돼 팝업이 CTA 아래에 깔렸다.
        .overlay {
            if isDialogPresented {
                ZStack {
                    Colors.backgroundDim
                        .ignoresSafeArea()
                        .opacity(dimOpacity)

                    AlertDialog(
                        title: "주문을 취소할까요?",
                        message: "결제 금액 전액을 환불해 드려요",
                        secondaryTitle: "닫기",
                        primaryTitle: "취소하기",
                        tone: .critical,
                        secondaryAction: { closeCancelDialog() },
                        primaryAction: confirmCancelTapped
                    )
                    .scaleEffect(dialogScale)
                    .opacity(dialogOpacity)
                    .compositingGroup()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(Colors.backgroundDefault.ignoresSafeArea())
        .ignoresSafeArea(.keyboard)
        .toolbar(.hidden, for: .navigationBar)
        .sensoryFeedback(trigger: toast) { _, newValue in
            switch newValue?.tone {
            case .positive: .success
            case .critical: .warning
            case nil: nil
            }
        }
        .task { await viewModel.start() }
    }

    private var topNavigationBar: some View {
        ZStack {
            Text("주문 상세")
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

    private var statusHeader: some View {
        VStack(alignment: .leading, spacing: Spacing.spacing12) {
            Text(LocalizedStringKey(statusTitle))
                .typography(Typography.displayXsSemibold)
                .foregroundStyle(Colors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                // 픽업 번호가 문장 안에 섞여 있어 문장 전체를 가린다.
                // .clarityMask() // TEMP: Clarity 법무 검토 전까지 비활성화

            Text("\(viewModel.order.storeName) ∙ \(Self.dateFormatter.string(from: viewModel.order.paidAt))")
                .typography(Typography.bodyMdRegular)
                .foregroundStyle(Colors.textSecondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Spacing.spacing20)
        .padding(.vertical, Spacing.spacing24)
    }

    private var showsOrderSteps: Bool {
        switch viewModel.order.status {
        case .userCancelled, .automaticallyCancelled, .pendingPayment, .expired, .unknown: false
        default: true
        }
    }

    @ViewBuilder
    private var calloutSection: some View {
        switch viewModel.order.status {
        case .userCancelled, .automaticallyCancelled, .cancelled:
            switch viewModel.order.refundStatus {
            case "SUCCEEDED": calloutView("결제한 수단으로 금액을 돌려드렸어요")
            case "FAILED": calloutView("환불 내역을 아직 확인할 수 없어요. 주문 상세에서 다시 확인해주세요")
            default: calloutView("환불 진행 상황을 주문 상세에서 확인해주세요")
            }
        case .refunded, .partiallyRefunded:
            calloutView("결제한 수단으로 금액을 돌려드렸어요. 카드사에 따라 3~5일 걸려요")
        case .unclaimed:
            calloutView("환불이 필요하면 매장에 문의해주세요")
        default:
            EmptyView()
        }
    }

    private func calloutView(_ text: String) -> some View {
        HStack(alignment: .top, spacing: Spacing.spacing8) {
            Image(.calloutInfoIcon)
                .resizable()
                .scaledToFit()
                .frame(width: 20, height: 20)
            Text(LocalizedStringKey(text))
                .typography(Typography.bodySmRegular)
                .foregroundStyle(Colors.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, Spacing.spacing16)
        .padding(.vertical, Spacing.spacing12)
        .background(Colors.fillNeutralWeak)
        .clipShape(RoundedRectangle(cornerRadius: Radius.lg))
        .padding(.horizontal, Spacing.spacing20)
        .padding(.bottom, Spacing.spacing20)
    }

    private var orderStepsSection: some View {
        VStack(spacing: Spacing.spacing8) {
            HStack(spacing: Spacing.spacing4) {
                // barFillFractions도 steps와 같은 이유로 한 번만 읽어서 넘긴다.
                ForEach(Array(barFillFractions.enumerated()), id: \.offset) { index, fraction in
                    barSegment(index: index, count: barFillFractions.count, fraction: fraction)
                }
            }

            HStack(spacing: Spacing.spacing4) {
                // steps는 상태에 따라 길이가 바뀌는 computed property라, .indices와 구독 두 번 호출하면
                // 애니메이션 전환 중 다른 상태값으로 평가돼 범위를 벗어날 수 있다. 한 번만 읽어서 쓴다.
                ForEach(Array(steps.enumerated()), id: \.offset) { _, step in
                    VStack(spacing: 0) {
                        Text(LocalizedStringKey(step.label))
                            .typography(Typography.bodySmMedium)
                            .foregroundStyle(step.color)
                        if let time = step.time {
                            Text(Self.timeFormatter.string(from: time))
                                .typography(Typography.bodyXsMedium)
                                .foregroundStyle(Colors.textTertiary)
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(.horizontal, Spacing.spacing20)
        .padding(.bottom, Spacing.spacing24)
    }

    // 막대 사이는 4px씩 떨어져 있어서, 전체 묶음의 바깥쪽 끝(첫 막대 왼쪽·마지막 막대 오른쪽)만
    // 둥글고 나머지는 각진 모서리다. Figma 원본 반지름 4px(막대 높이 8px의 절반, 토큰 없음).
    private func barShape(index: Int, count: Int) -> UnevenRoundedRectangle {
        let radius: CGFloat = 4
        if index == 0 {
            return UnevenRoundedRectangle(topLeadingRadius: radius, bottomLeadingRadius: radius, bottomTrailingRadius: 0, topTrailingRadius: 0)
        } else if index == count - 1 {
            return UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: 0, bottomTrailingRadius: radius, topTrailingRadius: radius)
        } else {
            return UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: 0, bottomTrailingRadius: 0, topTrailingRadius: 0)
        }
    }

    // 상태가 바뀔 때 색이 순간적으로 탁 바뀌지 않고, 칸이 왼쪽부터 부드럽게 차오르게 한다.
    private func barSegment(index: Int, count: Int, fraction: CGFloat) -> some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Rectangle().fill(barTrackColor(index: index))
                Rectangle()
                    .fill(barActiveColor(index: index))
                    .frame(width: geometry.size.width * fraction)
                    .animation(.easeInOut(duration: 0.6), value: fraction)
            }
        }
        .frame(height: 8)
        .clipShape(barShape(index: index, count: count))
    }

    private func barActiveColor(index: Int) -> Color {
        viewModel.order.status == .cancelled && index == 0 ? Colors.fillDanger : Colors.fillBrand
    }

    // 미수령은 마지막 칸이 "아직 안 참" 파란색이 아니라 "다시는 안 참"이라는 뜻으로 회색이다.
    private func barTrackColor(index: Int) -> Color {
        viewModel.order.status == .unclaimed && index == 3 ? Colors.fillNeutralWeak : Colors.fillBrandWeak
    }

    private var barFillFractions: [CGFloat] {
        switch viewModel.order.status {
        case .confirming, .accepted: [1, 0, 0, 0]
        case .making: [1, 1, 0, 0]
        case .waitingPickup: [1, 1, 1, 0]
        case .pickedUp: [1, 1, 1, 1]
        case .cancelled: [1, 0, 0, 0]
        case .userCancelled, .automaticallyCancelled, .pendingPayment, .expired, .unknown: [0, 0, 0, 0]
        case .refunded, .partiallyRefunded: viewModel.order.refundedProgress.map { $0 ? 1 : 0 }
        case .unclaimed: [1, 1, 1, 0]
        }
    }

    private var steps: [StepInfo] {
        let order = viewModel.order
        switch order.status {
        case .confirming, .accepted:
            return [
                StepInfo(label: order.status == .accepted ? "주문 접수" : "주문 확인 중", time: order.confirmedAt, color: Colors.textBrand),
                StepInfo(label: "만드는 중", time: nil, color: Colors.textTertiary),
                StepInfo(label: "픽업 대기", time: nil, color: Colors.textTertiary),
                StepInfo(label: "픽업 완료", time: nil, color: Colors.textTertiary)
            ]
        case .making:
            return [
                StepInfo(label: "주문 확인 중", time: order.confirmedAt, color: Colors.textSecondary),
                StepInfo(label: "만드는 중", time: order.madeAt, color: Colors.textBrand),
                StepInfo(label: "픽업 대기", time: nil, color: Colors.textTertiary),
                StepInfo(label: "픽업 완료", time: nil, color: Colors.textTertiary)
            ]
        case .waitingPickup:
            return [
                StepInfo(label: "주문 확인 중", time: order.confirmedAt, color: Colors.textSecondary),
                StepInfo(label: "만드는 중", time: order.madeAt, color: Colors.textSecondary),
                StepInfo(label: "픽업 대기", time: order.waitingAt, color: Colors.textBrand),
                StepInfo(label: "픽업 완료", time: nil, color: Colors.textTertiary)
            ]
        case .pickedUp:
            return [
                StepInfo(label: "주문 확인 중", time: order.confirmedAt, color: Colors.textSecondary),
                StepInfo(label: "만드는 중", time: order.madeAt, color: Colors.textSecondary),
                StepInfo(label: "픽업 대기", time: order.waitingAt, color: Colors.textSecondary),
                StepInfo(label: "픽업 완료", time: order.pickedUpAt, color: Colors.textSecondary)
            ]
        case .cancelled:
            return [
                StepInfo(label: "주문 확인 중", time: order.confirmedAt, color: Colors.textTertiary),
                StepInfo(label: "만드는 중", time: nil, color: Colors.textTertiary),
                StepInfo(label: "픽업 대기", time: nil, color: Colors.textTertiary),
                StepInfo(label: "픽업 완료", time: nil, color: Colors.textTertiary)
            ]
        case .userCancelled, .automaticallyCancelled, .pendingPayment, .expired, .unknown:
            return []
        case .refunded, .partiallyRefunded:
            return [
                StepInfo(label: "주문 확인 중", time: order.confirmedAt, color: Colors.textSecondary),
                StepInfo(label: "만드는 중", time: order.madeAt, color: order.madeAt == nil ? Colors.textTertiary : Colors.textSecondary),
                StepInfo(label: "픽업 대기", time: order.waitingAt, color: order.waitingAt == nil ? Colors.textTertiary : Colors.textSecondary),
                StepInfo(label: "픽업 완료", time: order.pickedUpAt, color: order.pickedUpAt == nil ? Colors.textTertiary : Colors.textBrand)
            ]
        case .unclaimed:
            return [
                StepInfo(label: "주문 확인 중", time: order.confirmedAt, color: Colors.textSecondary),
                StepInfo(label: "만드는 중", time: order.madeAt, color: Colors.textSecondary),
                StepInfo(label: "픽업 대기", time: order.waitingAt, color: Colors.textSecondary),
                StepInfo(label: "미수령", time: order.unclaimedAt, color: Colors.textDanger)
            ]
        }
    }

    private var statusTitle: String {
        let number = viewModel.order.pickupNumber
        switch viewModel.order.status {
        case .confirming: return "\(number)번 주문을 확인하고 있어요"
        case .accepted: return "\(number)번 주문이 접수됐어요"
        case .pendingPayment: return "결제를 확인하고 있어요"
        case .expired: return "결제 시간이 지났어요"
        case .unknown: return "주문 상태를 확인하고 있어요"
        case .making: return "\(number)번 주문을 만들고 있어요"
        case .waitingPickup: return "\(number)번 주문을 픽업해주세요"
        case .pickedUp: return "\(number)번 주문을 픽업했어요"
        case .cancelled: return "매장 사정으로\n주문이 취소됐어요"
        case .userCancelled: return "주문을 취소했어요"
        case .automaticallyCancelled: return "수락 대기 시간이 지나 주문이 취소됐어요"
        case .refunded:
            return viewModel.order.refundedAmount.map { "\($0.formatted())원을 환불했어요" } ?? "환불이 완료됐어요"
        case .partiallyRefunded:
            return viewModel.order.refundedAmount.map { "\($0.formatted())원을 부분 환불했어요" } ?? "부분 환불이 완료됐어요"
        case .unclaimed: return "픽업 예정 시간이 지났어요"
        }
    }

    private var orderItemsSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("주문 내역")
                .typography(Typography.bodyLgSemibold)
                .foregroundStyle(Colors.textPrimary)
                .padding(.horizontal, Spacing.spacing20)
                .padding(.vertical, Spacing.spacing12)

            VStack(alignment: .leading, spacing: Spacing.spacing12) {
                ForEach(viewModel.order.items) { item in
                    VStack(alignment: .leading, spacing: Spacing.spacing8) {
                        HStack(spacing: Spacing.spacing4) {
                            Text(item.name)
                                .typography(Typography.bodyMdSemibold)
                                .foregroundStyle(Colors.textPrimary)
                            Text("\(item.quantity)개")
                                .typography(Typography.bodySmMedium)
                                .foregroundStyle(Colors.textSecondary)
                        }
                        Text(item.optionsSummary)
                            .typography(Typography.bodySmRegular)
                            .foregroundStyle(Colors.textSecondary)
                    }
                }
            }
            .padding(.horizontal, Spacing.spacing20)
            .padding(.vertical, Spacing.spacing8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.bottom, Spacing.spacing12)
    }

    private var paymentInfoSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("결제 정보")
                .typography(Typography.bodyLgSemibold)
                .foregroundStyle(Colors.textPrimary)
                .padding(.vertical, Spacing.spacing12)

            VStack(spacing: Spacing.spacing12) {
                paymentRow("주문 금액", "\(viewModel.order.subtotalPrice.formatted())원")
                paymentRow("결제 수단", viewModel.order.paymentMethod.displayName)
                paymentRow("결제 일시", Self.dateFormatter.string(from: viewModel.order.paidAt))
            }
            .padding(.top, Spacing.spacing4)
            .padding(.bottom, Spacing.spacing16)

            thinDivider

            HStack {
                Text("총 결제 금액")
                Spacer()
                Text("\(viewModel.order.subtotalPrice.formatted())원")
            }
            .typography(Typography.bodyLgBold)
            .foregroundStyle(Colors.textPrimary)
            .padding(.top, Spacing.spacing16)
        }
        .padding(.horizontal, Spacing.spacing20)
        .padding(.bottom, Spacing.spacing24)
    }

    private func paymentRow(_ label: String, _ value: String) -> some View {
        HStack {
            Text(LocalizedStringKey(label)).foregroundStyle(Colors.textTertiary)
            Spacer()
            Text(LocalizedStringKey(value)).foregroundStyle(Colors.textPrimary)
        }
        .typography(Typography.bodyMdRegular)
    }

    private var thinDivider: some View {
        Rectangle()
            .fill(Colors.borderDefault)
            .frame(height: 1)
            .frame(maxWidth: .infinity)
    }

    private var thickDivider: some View {
        Rectangle()
            .fill(Colors.backgroundLower)
            .frame(height: 12)
            .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private var bottomCTA: some View {
        VStack(spacing: 0) {
            LinearGradient(
                colors: [Colors.backgroundDefault.opacity(0), Colors.backgroundDefault],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: Spacing.spacing40)

            Group {
                switch viewModel.order.status {
                case .confirming where viewModel.order.canCancel:
                    actionButton("주문 취소하기", textColor: Colors.textDanger, background: Colors.fillDangerWeak, action: cancelOrderTapped)
                        .disabled(viewModel.isCancelling)
                case .confirming, .accepted, .making, .waitingPickup:
                    actionButton("주문 취소하기", textColor: Colors.textQuaternary, background: Colors.fillNeutralWeak, action: {})
                        .disabled(true)
                case .cancelled, .pendingPayment, .expired, .unknown:
                    actionButton("다른 메뉴 고르기", textColor: Colors.textOnFill, background: Colors.fillBrand, action: chooseOtherMenuTapped)
                case .pickedUp, .userCancelled, .automaticallyCancelled, .refunded, .partiallyRefunded, .unclaimed:
                    HStack(spacing: Spacing.spacing8) {
                        actionButton("재주문", textColor: Colors.textBrand, background: Colors.fillBrandWeak, action: reorderTapped)
                        actionButton("영수증 보기", textColor: Colors.textOnFill, background: Colors.fillBrand, action: viewReceiptTapped)
                            .frame(width: 200)
                    }
                }
            }
            .padding(.horizontal, Spacing.spacing20)
            .background(Colors.backgroundDefault)
        }
    }

    private func actionButton(_ title: String, textColor: Color, background: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(LocalizedStringKey(title))
                .typography(Typography.bodyLgSemibold)
                .foregroundStyle(textColor)
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .background(background)
                .clipShape(RoundedRectangle(cornerRadius: Radius.lg))
        }
        .buttonStyle(.plain)
    }

    private func cancelOrderTapped() {
        dialogCloseTask?.cancel()
        // 지난번 닫히다 만 값이 남아있을 수 있어, 보이기 전에 "숨은" 값으로 되돌려 놓고 그 다음 프레임에서
        // 목표값으로 애니메이션한다.
        dialogScale = 0.7
        dialogOpacity = 0
        dimOpacity = 0
        isDialogPresented = true
        withAnimation(Self.dimAnimation) {
            dimOpacity = 1
        }
        withAnimation(Self.dialogOpenAnimation) {
            dialogScale = 1
            dialogOpacity = 1
        }
    }

    // 닫는 애니메이션(0.15초)이 끝난 뒤에 뷰를 트리에서 빼고, 그 다음에야 onFinished를 실행한다.
    // 취소 성공 시 order.status 변경(진행바 섹션이 사라지는 구조 변경)이 팝업이 흐려지는 도중에
    // 겹치면, 흐릿하게 비치는 팝업 너머로 레이아웃이 재배치되는 게 보여서 줄이 생긴 것처럼 보였다.
    private func closeCancelDialog(then onFinished: (() -> Void)? = nil) {
        withAnimation(Self.dialogCloseAnimation) {
            dialogScale = 0.94
            dialogOpacity = 0
            dimOpacity = 0
        }
        dialogCloseTask?.cancel()
        dialogCloseTask = Task {
            try? await Task.sleep(for: .seconds(Self.dialogCloseDuration))
            guard !Task.isCancelled else { return }
            isDialogPresented = false
            onFinished?()
        }
    }

    // 팝업이 떠 있는 동안 매장이 먼저 주문을 수락했을 수 있어서, 실제 취소 전에 상태를 다시 확인한다.
    private func confirmCancelTapped() {
        closeCancelDialog {
            Task {
                switch await viewModel.cancelOrder() {
                case .succeeded:
                    showToast(message: "주문을 취소했어요", tone: .positive)
                case .unavailable:
                    showToast(message: "현재 상태에서는 주문을 취소할 수 없어요", tone: .critical)
                case .failed:
                    showToast(message: "주문을 취소하지 못했어요. 다시 시도해주세요", tone: .critical)
                }
            }
        }
    }

    private func showToast(message: String, tone: Snackbar.Tone) {
        toast = ToastContent(message: message, tone: tone)
        toastTask?.cancel()
        toastTask = Task {
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled else { return }
            toast = nil
        }
    }

    private func chooseOtherMenuTapped() {
        router.path = NavigationPath()
    }

    private func reorderTapped() {
        Task {
            guard let lineItems = await viewModel.reorderLineItems() else {
                showToast(message: "메뉴가 모두 품절이에요", tone: .critical)
                return
            }
            for lineItem in lineItems {
                cart.addSilently(lineItem)
            }
            router.path.append(HomeRoute.cart)
        }
    }

    private func viewReceiptTapped() {
        router.path.append(HomeRoute.receipt(orderId: viewModel.order.orderId))
    }
}

private func previewOrder(status: OrderStatus) -> Order {
    let now = Date()
    var order = Order.mock(orderId: 27, pickupNumber: 27, storeName: "범석관 카페")
    order.status = status
    switch status {
    case .confirming, .accepted, .pendingPayment, .expired, .unknown, .automaticallyCancelled:
        break
    case .making:
        order.madeAt = now
    case .waitingPickup:
        order.madeAt = now
        order.waitingAt = now
    case .cancelled:
        break
    case .pickedUp:
        order.madeAt = now
        order.waitingAt = now
        order.pickedUpAt = now
    case .userCancelled:
        order.userCancelledAt = now
    case .refunded, .partiallyRefunded:
        order.madeAt = now
        order.waitingAt = now
        order.pickedUpAt = now
        order.refundedAt = now
    case .unclaimed:
        order.madeAt = now
        order.waitingAt = now
        order.unclaimedAt = now
    }
    return order
}

#Preview("주문 확인 중") {
    NavigationStack {
        OrderDetailView(order: previewOrder(status: .confirming), cart: CartStore())
    }
    .environment(HomeRouter())
}

#Preview("만드는 중") {
    NavigationStack {
        OrderDetailView(order: previewOrder(status: .making), cart: CartStore())
    }
    .environment(HomeRouter())
}

#Preview("픽업 대기") {
    NavigationStack {
        OrderDetailView(order: previewOrder(status: .waitingPickup), cart: CartStore())
    }
    .environment(HomeRouter())
}

#Preview("매장 취소") {
    NavigationStack {
        OrderDetailView(order: previewOrder(status: .cancelled), cart: CartStore())
    }
    .environment(HomeRouter())
}

#Preview("픽업 완료") {
    NavigationStack {
        OrderDetailView(order: previewOrder(status: .pickedUp), cart: CartStore())
    }
    .environment(HomeRouter())
}

#Preview("주문 취소") {
    NavigationStack {
        OrderDetailView(order: previewOrder(status: .userCancelled), cart: CartStore())
    }
    .environment(HomeRouter())
}

#Preview("환불 완료") {
    NavigationStack {
        OrderDetailView(order: previewOrder(status: .refunded), cart: CartStore())
    }
    .environment(HomeRouter())
}

#Preview("미수령") {
    NavigationStack {
        OrderDetailView(order: previewOrder(status: .unclaimed), cart: CartStore())
    }
    .environment(HomeRouter())
}
