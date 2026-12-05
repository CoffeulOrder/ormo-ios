import SwiftUI

struct CartView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(HomeRouter.self) private var router
    @State private var viewModel: CartViewModel
    @State private var dimOpacity: Double = 0
    @State private var dialogScale: CGFloat = 0.94
    @State private var dialogOpacity: Double = 0

    let onOrderUnavailable: () -> Void

    init(cart: CartStore, store: Store?, onOrderUnavailable: @escaping () -> Void = {}) {
        _viewModel = State(initialValue: CartViewModel(cart: cart, store: store))
        self.onOrderUnavailable = onOrderUnavailable
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            Group {
                if viewModel.cart.isEmpty {
                    emptyStateContent
                } else {
                    orderFormContent
                }
            }

            // 장바구니 마지막 메뉴를 지우면 orderFormContent가 emptyStateContent로 바뀌므로,
            // 스낵바는 그 안이 아니라 여기(항상 떠 있는 레벨)에 둬야 빈 상태에서도 계속 보인다.
            if let message = viewModel.cart.removedItemMessage {
                // bottomCTA는 이제 이 ZStack의 safeAreaInset이라, 이 ZStack의 "맨 아래"가 이미
                // bottomCTA 바로 위 지점이다 — 보기 좋은 간격만 띄우면 된다(기기별 실측 불필요).
                // bottomCTA를 장바구니가 비어도 계속 같은 높이로 reserve해 둬야(아래 참고) 이
                // 기준점이 흔들리지 않는다.
                removalSnackbar(message)
                    .padding(.bottom, Spacing.spacing20)
                    .transition(.opacity)
            }
        }
        .safeAreaInset(edge: .bottom) {
            // 장바구니가 비어도 bottomCTA를 계속 같은 높이로 깔아 둔다(보이지 않고 누를 수만
            // 없게) — 그래야 마지막 메뉴를 지워 장바구니가 비는 순간에도 safeAreaInset 높이가
            // 그대로 유지돼, 위 스낵바가 CTA 있을 때와 같은 자리에 뜬다. 조건부로 안 보여주면
            // safeAreaInset 자체가 사라지면서 ZStack의 "맨 아래" 기준점이 아래로 내려가 버린다.
            bottomCTA
                .opacity(viewModel.cart.isEmpty ? 0 : 1)
                .allowsHitTesting(!viewModel.cart.isEmpty)
        }
        // safeAreaInset(bottomCTA)보다 나중에 적용해야 팝업이 CTA 위에, 딤도 CTA까지 덮으며 뜬다.
        // ZStack 안에 넣으면 safeAreaInset이 그 바깥에 별도로 합성돼 팝업이 CTA 아래에 깔렸다.
        .overlay {
            if let alert = viewModel.orderUnavailableAlert {
                ZStack {
                    Colors.backgroundDim
                        .ignoresSafeArea()
                        .opacity(dimOpacity)

                    AlertDialog(
                        title: alert.title,
                        message: alert.message,
                        primaryTitle: "확인",
                        primaryAction: {
                            viewModel.orderUnavailableAlert = nil
                            onOrderUnavailable()
                        }
                    )
                    .scaleEffect(dialogScale)
                    .opacity(dialogOpacity)
                    .compositingGroup()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .animation(.easeOut(duration: 0.2), value: viewModel.cart.removedItemMessage)
        .background(Colors.backgroundDefault.ignoresSafeArea())
        .ignoresSafeArea(.keyboard)
        .toolbar(.hidden, for: .navigationBar)
        .onChange(of: viewModel.orderUnavailableAlert) {
            if viewModel.orderUnavailableAlert != nil {
                // Figma smart-animate 타이밍: Dim 0~10%(200ms), Dialog 2.5~15%(지연 50ms, scale 250ms·opacity 200ms)
                withAnimation(.easeOut(duration: 0.2)) {
                    dimOpacity = 1
                }
                withAnimation(.timingCurve(0.45, 1.45, 0.8, 1, duration: 0.25).delay(0.05)) {
                    dialogScale = 1
                }
                withAnimation(.easeOut(duration: 0.2).delay(0.05)) {
                    dialogOpacity = 1
                }
            } else {
                withAnimation(.easeOut(duration: 0.2)) {
                    dimOpacity = 0
                    dialogScale = 0.94
                    dialogOpacity = 0
                }
            }
        }
        .onChange(of: viewModel.didStartPayment) {
            guard viewModel.didStartPayment, let createdOrder = viewModel.createdOrder else { return }
            viewModel.didStartPayment = false
            // 서버가 이미 심사용 테스트 주문(APP_REVIEW)으로 접수를 끝낸 경우. PortOne SDK나
            // 실 PG 외부 앱을 열지 않고 바로 결제 확인 화면으로 보낸다(실제 결제 승인 요청도 안 함).
            if createdOrder.isAppReviewOrder {
                router.path.append(
                    HomeRoute.paymentProcessing(
                        attemptId: UUID(),
                        orderId: createdOrder.orderId,
                        paymentId: createdOrder.paymentId,
                        paymentMethod: viewModel.paymentMethod,
                        totalPrice: viewModel.checkoutTotalPrice,
                        storeName: viewModel.store?.name ?? "",
                        isAppReviewOrder: true
                    )
                )
            } else if AppConfig.useMock {
                // Mock은 진짜 PortOne 결제창이 필요 없어 바로 결제 확인 화면으로 간다. 실서버는
                // 먼저 결제창(PaymentCheckoutView)을 띄워 실제 결제를 끝내야 한다.
                router.path.append(
                    HomeRoute.paymentProcessing(
                        attemptId: UUID(),
                        orderId: createdOrder.orderId,
                        paymentId: createdOrder.paymentId,
                        paymentMethod: viewModel.paymentMethod,
                        totalPrice: viewModel.checkoutTotalPrice,
                        storeName: viewModel.store?.name ?? ""
                    )
                )
            } else {
                router.path.append(
                    HomeRoute.paymentCheckout(
                        attemptId: UUID(),
                        checkout: createdOrder,
                        paymentMethod: viewModel.paymentMethod,
                        totalPrice: viewModel.checkoutTotalPrice,
                        storeName: viewModel.store?.name ?? ""
                    )
                )
            }
        }
    }

    private var emptyStateContent: some View {
        VStack(spacing: 0) {
            topNavigationBar
            ResultView(
                icon: .cartIcon,
                title: "장바구니가 비어 있어요",
                message: nil,
                buttonTitle: "메뉴 보기",
                action: { dismiss() }
            )
            .padding(.top, 129)
            Spacer()
        }
    }

    private var orderFormContent: some View {
        VStack(spacing: 0) {
            topNavigationBar
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    pickupSection
                    thickDivider
                    orderMenuSection
                    thickDivider
                    paymentSection
                }
                .padding(.bottom, Spacing.spacing24)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var topNavigationBar: some View {
        ZStack {
            Text("장바구니")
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

    private var pickupSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                Text("수령 방법")
                    .typography(Typography.bodyLgSemibold)
                    .foregroundStyle(Colors.textPrimary)
                    .padding(.vertical, Spacing.spacing12)

                VStack(alignment: .leading, spacing: Spacing.spacing8) {
                    Text(viewModel.store?.name ?? "")
                        .typography(Typography.bodyMdSemibold)
                        .foregroundStyle(Colors.textPrimary)
                    if let address = viewModel.store?.address {
                        Text(address)
                            .typography(Typography.bodySmRegular)
                            .foregroundStyle(Colors.textSecondary)
                    }
                }
            }
            .padding(.horizontal, Spacing.spacing20)
            .padding(.bottom, Spacing.spacing20)

            thinDivider

            VStack(alignment: .leading, spacing: Spacing.spacing12) {
                pickupRow("매장 섭취", method: .dineIn)
                pickupRow("테이크아웃", method: .takeout)
            }
            .padding(Spacing.spacing20)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func pickupRow(_ title: String, method: PickupMethod) -> some View {
        Button(action: { viewModel.pickupMethod = method }) {
            HStack(spacing: Spacing.spacing12) {
                Radio(isSelected: viewModel.pickupMethod == method, size: 20)
                Text(LocalizedStringKey(title))
                    .typography(Typography.bodyMdRegular)
                    .foregroundStyle(Colors.textPrimary)
                Spacer()
            }
        }
        .buttonStyle(.plain)
    }

    private var orderMenuSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("주문 메뉴")
                .typography(Typography.bodyLgSemibold)
                .foregroundStyle(Colors.textPrimary)
                .padding(.horizontal, Spacing.spacing20)
                .padding(.vertical, Spacing.spacing12)

            ForEach(viewModel.cart.items) { item in
                lineItemRow(item)
            }
        }
        .padding(.bottom, Spacing.spacing12)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func lineItemRow(_ item: CartLineItem) -> some View {
        VStack(alignment: .leading, spacing: Spacing.spacing4) {
            HStack(spacing: Spacing.spacing8) {
                Text(item.menuItemName)
                    .typography(Typography.bodyMdSemibold)
                    .foregroundStyle(item.isSoldOut ? Colors.textQuaternary : Colors.textPrimary)

                if item.isSoldOut {
                    Text("품절")
                        .typography(Typography.bodyXsMedium)
                        .foregroundStyle(Colors.textSecondary)
                        .padding(.horizontal, Spacing.spacing8)
                        .frame(height: 24)
                        .background(Colors.fillNeutralWeak)
                        .clipShape(Capsule())
                }
            }

            Text(item.optionsSummary)
                .typography(Typography.bodySmMedium)
                .foregroundStyle(item.isSoldOut ? Colors.textQuaternary : Colors.textSecondary)

            HStack(spacing: 10) {
                Text("\(item.totalPrice.formatted())원")
                    .typography(Typography.bodyMdSemibold)
                    .foregroundStyle(item.isSoldOut ? Colors.textQuaternary : Colors.textPrimary)
                    .strikethrough(item.isSoldOut)
                    .frame(maxWidth: .infinity, alignment: .leading)

                cartQuantityPicker(item)
            }
        }
        .padding(.horizontal, Spacing.spacing20)
        .padding(.vertical, Spacing.spacing8)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func cartQuantityPicker(_ item: CartLineItem) -> some View {
        let canIncrease = item.quantity < CartStore.maxQuantityPerLine && !item.isSoldOut

        return HStack(spacing: 0) {
            Button(action: { decreaseOrRemove(item) }) {
                Group {
                    if item.quantity > 1 {
                        Image(.minusIcon)
                            .renderingMode(.template)
                            .resizable()
                            .scaledToFit()
                            .foregroundStyle(Colors.textStrong)
                            .frame(width: 16, height: 16)
                    } else {
                        Image(.trashIcon)
                            .renderingMode(.template)
                            .resizable()
                            .scaledToFit()
                            .foregroundStyle(Colors.textStrong)
                            .frame(width: 16, height: 16)
                    }
                }
                .frame(width: 36, height: 36)
            }
            .buttonStyle(.plain)

            Rectangle()
                .fill(Colors.fillNeutralWeak)
                .frame(width: 1, height: 16)

            Text("\(item.quantity)")
                .typography(Typography.bodyMdMedium)
                .foregroundStyle(item.isSoldOut ? Colors.textQuaternary : Colors.textStrong)
                .padding(.horizontal, Spacing.spacing8)
                .frame(minWidth: 36)

            Rectangle()
                .fill(Colors.fillNeutralWeak)
                .frame(width: 1, height: 16)

            Button(action: { viewModel.cart.increaseQuantity(item.id) }) {
                Image(.plusIcon)
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(canIncrease ? Colors.textStrong : Colors.textQuaternary)
                    .frame(width: 16, height: 16)
                    .frame(width: 36, height: 36)
            }
            .buttonStyle(.plain)
            .disabled(!canIncrease)
        }
        .frame(height: 40)
        .overlay(
            RoundedRectangle(cornerRadius: Radius.md)
                .strokeBorder(Colors.borderDefault, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: Radius.md))
    }

    private func decreaseOrRemove(_ item: CartLineItem) {
        if item.quantity > 1 {
            viewModel.cart.decreaseQuantity(item.id)
        } else {
            viewModel.cart.remove(item.id)
        }
    }

    private var paymentSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("결제수단")
                .typography(Typography.bodyLgSemibold)
                .foregroundStyle(Colors.textPrimary)
                .padding(.horizontal, Spacing.spacing20)
                .padding(.top, Spacing.spacing12)

            VStack(alignment: .leading, spacing: Spacing.spacing16) {
                paymentRow("신용·체크카드", method: .card)
                paymentRow("네이버페이", method: .naverPay)
                paymentRow("카카오페이", method: .kakaoPay)
            }
            .padding(Spacing.spacing20)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func paymentRow(_ title: String, method: PaymentMethod) -> some View {
        Button(action: { viewModel.paymentMethod = method }) {
            HStack(spacing: Spacing.spacing12) {
                Radio(isSelected: viewModel.paymentMethod == method, size: 20)
                Text(LocalizedStringKey(title))
                    .typography(Typography.bodyMdRegular)
                    .foregroundStyle(Colors.textPrimary)
                Spacer()
            }
        }
        .buttonStyle(.plain)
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

    private var bottomCTA: some View {
        VStack(spacing: 0) {
            LinearGradient(
                colors: [Colors.backgroundDefault.opacity(0), Colors.backgroundDefault],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: Spacing.spacing40)

            VStack(spacing: 0) {
                Button(action: { viewModel.hasAgreedToNoCancellation.toggle() }) {
                    HStack(spacing: Spacing.spacing12) {
                        Checkbox(isSelected: viewModel.hasAgreedToNoCancellation)
                        Text("매장이 주문을 받은 뒤에는 취소할 수 없어요")
                            .typography(Typography.bodyMdRegular)
                            .foregroundStyle(Colors.textPrimary)
                        Spacer()
                    }
                }
                .buttonStyle(.plain)
                .padding(.horizontal, Spacing.spacing20)
                .padding(.top, Spacing.spacing12)
                .padding(.bottom, Spacing.spacing16)

                Button(action: { viewModel.checkoutTapped() }) {
                    Text("\(viewModel.checkoutTotalPrice.formatted())원 결제하기")
                        .typography(Typography.bodyLgSemibold)
                        .foregroundStyle(viewModel.isCheckoutEnabled ? Colors.textOnFill : Colors.textQuaternary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .background(viewModel.isCheckoutEnabled ? Colors.fillBrand : Colors.fillNeutralWeak)
                        .clipShape(RoundedRectangle(cornerRadius: Radius.lg))
                }
                .buttonStyle(.plain)
                .disabled(!viewModel.isCheckoutEnabled)
                .padding(.horizontal, Spacing.spacing20)

                Button(action: { dismiss() }) {
                    Text("메뉴 추가하기")
                        .typography(Typography.bodyMdSemibold)
                        .foregroundStyle(Colors.textTertiary)
                        .frame(height: 40)
                }
                .buttonStyle(.plain)
                .padding(.top, Spacing.spacing4)
            }
            .background(Colors.backgroundDefault)
        }
    }

    private func removalSnackbar(_ message: String) -> some View {
        HStack(spacing: Spacing.spacing12) {
            Text(LocalizedStringKey(message))
                .typography(Typography.bodyMdSemibold)
                .foregroundStyle(Colors.textOnFill)

            Button(action: { viewModel.cart.undoRemove() }) {
                Text("되돌리기")
                    .typography(Typography.bodySmSemibold)
                    .foregroundStyle(Colors.textOnFill)
                    .padding(.horizontal, Spacing.spacing12)
                    .padding(.vertical, Spacing.spacing4)
                    .background(Colors.textOnFill.opacity(0.19))
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(.leading, Spacing.spacing20)
        .padding(.trailing, Spacing.spacing12)
        .padding(.vertical, Spacing.spacing12)
        .background(Colors.fillNeutral)
        .clipShape(Capsule())
    }
}

#Preview {
    let cart = CartStore()
    cart.addSilently(
        CartLineItem(id: "1", menuItemId: "coffee-1", menuItemName: "아메리카노", quantity: 1, unitPrice: 4000, optionsSummary: "ICE | 오리지널 원두")
    )
    cart.addSilently(
        CartLineItem(id: "2", menuItemId: "coffee-1", menuItemName: "아메리카노", quantity: 3, unitPrice: 4000, optionsSummary: "ICE | 오리지널 원두")
    )
    return CartView(
        cart: cart,
        store: Store(
            id: "beomseokgwan",
            name: "을지대학교 범석관 카페",
            status: .open,
            address: "경기도 성남시 수정구 상성대로 567번길 1층 일부호(양지동)",
            distanceText: "910m",
            walkTimeText: "14분",
            location: "범석관 1층 로비",
            operatingHours: OperatingHours(weekdays: "08:30~18:00", saturday: "10:00~15:00", sundayAndHoliday: "쉬어요"),
            notice: nil,
            sellerInfo: SellerInfo(businessName: "", representative: "", registrationNumber: "", address: "", phoneNumber: "", mailOrderNumber: "")
        )
    )
    .environment(HomeRouter())
}
