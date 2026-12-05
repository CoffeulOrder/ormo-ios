import SwiftUI

struct MenuOptionsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(HomeRouter.self) private var router
    @State private var viewModel: MenuOptionsViewModel
    @State private var isHeaderVisible = false
    @State private var isBottomCTAVisible = false

    let searchableMenuItems: [MenuItem]
    let onAddedToCart: () -> Void
    let onOrderNow: () -> Void

    init(
        storeId: String,
        item: MenuItem,
        cart: CartStore,
        searchableMenuItems: [MenuItem] = [],
        menuRepository: MenuRepository = AppContainer.shared.menuRepository,
        onAddedToCart: @escaping () -> Void,
        onOrderNow: @escaping () -> Void
    ) {
        _viewModel = State(initialValue: MenuOptionsViewModel(storeId: storeId, item: item, cart: cart, menuRepository: menuRepository))
        self.searchableMenuItems = searchableMenuItems
        self.onAddedToCart = onAddedToCart
        self.onOrderNow = onOrderNow
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            VStack(spacing: 0) {
                topNavigationBar
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 0) {
                            headerSection
                            thickDivider
                            ForEach(viewModel.optionGroups) { group in
                                optionGroupSection(group)
                                    .id(group.id)
                            }
                        }
                        .padding(.bottom, Spacing.spacing24)
                    }
                    .onChange(of: viewModel.scrollTrigger) {
                        guard let groupId = viewModel.scrollTargetGroupId else { return }
                        withAnimation(.easeOut(duration: 0.3)) {
                            proxy.scrollTo(groupId, anchor: .top)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

            if viewModel.isSnackbarVisible {
                // bottomCTA는 이제 safeAreaInset이라, 이 ZStack의 "맨 아래"가 이미 bottomCTA
                // 바로 위 지점이다 — 보기 좋은 간격만 띄우면 된다(기기별 실측 불필요).
                snackbar
                    .padding(.bottom, Spacing.spacing16)
                    .transition(.opacity)
            }
        }
        .safeAreaInset(edge: .bottom) {
            bottomCTA
        }
        .background(Colors.backgroundDefault.ignoresSafeArea())
        .ignoresSafeArea(.keyboard)
        .toolbar(.hidden, for: .navigationBar)
        .animation(.easeOut(duration: 0.2), value: viewModel.isSnackbarVisible)
        .sensoryFeedback(.impact(weight: .medium), trigger: viewModel.didAddToCart)
        .onAppear {
            withAnimation(.easeOut(duration: 0.35)) {
                isHeaderVisible = true
            }
            withAnimation(.easeOut(duration: 0.4).delay(0.12)) {
                isBottomCTAVisible = true
            }
        }
        .task {
            await viewModel.load()
        }
        .onChange(of: viewModel.didAddToCart) {
            if viewModel.didAddToCart {
                onAddedToCart()
            }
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

            HStack(spacing: 0) {
                Button(action: searchTapped) {
                    Image(.searchIcon)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 24, height: 24)
                        .frame(width: 40, height: 40)
                }
                .buttonStyle(.plain)

                Button(action: myPageTapped) {
                    Image(.userIcon)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 24, height: 24)
                        .frame(width: 40, height: 40)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, Spacing.spacing8)
        .frame(height: 56)
        .background(Colors.backgroundDefault)
    }

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: Spacing.spacing16) {
            Text(viewModel.item.name)
                .typography(Typography.bodyXlSemibold)
                .foregroundStyle(Colors.textPrimary)

            Text(viewModel.item.description)
                .typography(Typography.bodyMdMedium)
                .foregroundStyle(Colors.textSecondary)

            HStack(spacing: 10) {
                Text("\(viewModel.item.price.formatted())원")
                    .typography(Typography.bodyXlBold)
                    .foregroundStyle(Colors.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)

                quantityPicker
            }
        }
        .padding(.horizontal, Spacing.spacing20)
        .padding(.vertical, Spacing.spacing16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .opacity(isHeaderVisible ? 1 : 0)
        .offset(y: isHeaderVisible ? 0 : 10)
    }

    private var quantityPicker: some View {
        HStack(spacing: 0) {
            quantityButton(isPlus: false)

            Rectangle()
                .fill(Colors.fillNeutralWeak)
                .frame(width: 1, height: 16)

            Text("\(viewModel.quantity)")
                .typography(Typography.bodyMdMedium)
                .foregroundStyle(Colors.textStrong)
                .padding(.horizontal, Spacing.spacing8)
                .frame(minWidth: 36)

            Rectangle()
                .fill(Colors.fillNeutralWeak)
                .frame(width: 1, height: 16)

            quantityButton(isPlus: true)
        }
        .frame(height: 40)
        .overlay(
            RoundedRectangle(cornerRadius: Radius.md)
                .strokeBorder(Colors.borderDefault, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: Radius.md))
    }

    private func quantityButton(isPlus: Bool) -> some View {
        let enabled = isPlus ? viewModel.canIncreaseQuantity : viewModel.canDecreaseQuantity
        return Button(action: { isPlus ? viewModel.increaseQuantity() : viewModel.decreaseQuantity() }) {
            Image(isPlus ? .plusIcon : .minusIcon)
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .foregroundStyle(enabled ? Colors.textStrong : Colors.textQuaternary)
                .frame(width: 18, height: 18)
                .frame(width: 40, height: 40)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }

    private func optionGroupSection(_ group: MenuOptionGroup) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            groupHeaderRow(group)
            choicesStack(group)
        }
    }

    private func groupHeaderRow(_ group: MenuOptionGroup) -> some View {
        HStack(spacing: Spacing.spacing8) {
            Text(group.name)
                .typography(Typography.bodyLgSemibold)
                .foregroundStyle(Colors.textPrimary)
            badge(for: group)
        }
        .padding(.horizontal, Spacing.spacing20)
        .padding(.vertical, Spacing.spacing12)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // 배지는 필수/선택 두 가지뿐이다: 필수 = Critical·Weak, 선택 = Brand·Weak (스펙: 307:4978)
    private func badge(for group: MenuOptionGroup) -> some View {
        let background = group.isRequired ? Colors.fillDangerWeak : Colors.fillBrandWeak
        let foreground = group.isRequired ? Colors.textDanger : Colors.textBrand
        return Text(group.isRequired ? "필수" : "선택")
            .typography(Typography.bodyXsMedium)
            .foregroundStyle(foreground)
            .padding(.horizontal, Spacing.spacing8)
            .frame(height: 24)
            .background(background)
            .clipShape(Capsule())
    }

    private func choicesStack(_ group: MenuOptionGroup) -> some View {
        VStack(spacing: Spacing.spacing24) {
            ForEach(group.choices) { choice in
                choiceRow(choice, in: group)
            }
        }
        .padding(.horizontal, Spacing.spacing20)
        .padding(.vertical, Spacing.spacing12)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func choiceRow(_ choice: MenuOptionChoice, in group: MenuOptionGroup) -> some View {
        Button(action: { viewModel.choiceTapped(choice, in: group) }) {
            HStack(spacing: Spacing.spacing12) {
                selectionControl(choice, in: group)

                Text(choice.name)
                    .typography(Typography.bodyLgRegular)
                    .foregroundStyle(choice.isSoldOut ? Colors.textQuaternary : Colors.textPrimary)

                Spacer()

                Text(choice.isSoldOut ? "품절" : "+\(choice.priceDelta.formatted())원")
                    .typography(Typography.bodyMdRegular)
                    .foregroundStyle(Colors.textSecondary)
            }
        }
        .buttonStyle(.plain)
        .disabled(choice.isSoldOut)
    }

    @ViewBuilder
    private func selectionControl(_ choice: MenuOptionChoice, in group: MenuOptionGroup) -> some View {
        let isSelected = viewModel.isSelected(choice, in: group)
        switch group.selectionType {
        case .single:
            Radio(isSelected: isSelected, isEnabled: !choice.isSoldOut, size: 24)
        case .multiple:
            Checkbox(isSelected: isSelected, isEnabled: !choice.isSoldOut, size: 24)
        }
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

            HStack(spacing: Spacing.spacing8) {
                Button(action: orderNowTapped) {
                    Text("바로 주문")
                        .typography(Typography.bodyLgSemibold)
                        .foregroundStyle(Colors.textBrand)
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .background(Colors.fillBrandWeak)
                        .clipShape(RoundedRectangle(cornerRadius: Radius.lg))
                }
                .buttonStyle(.plain)

                Button(action: { viewModel.addToCart() }) {
                    Text("\(viewModel.totalPrice.formatted())원 담기")
                        .typography(Typography.bodyLgSemibold)
                        .foregroundStyle(Colors.textOnFill)
                        .frame(width: 200, height: 56)
                        .background(Colors.fillBrand)
                        .clipShape(RoundedRectangle(cornerRadius: Radius.lg))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, Spacing.spacing20)
            .background(Colors.backgroundDefault)
        }
        .opacity(isBottomCTAVisible ? 1 : 0)
        .offset(y: isBottomCTAVisible ? 0 : 32)
    }

    private var snackbar: some View {
        Text(LocalizedStringKey(viewModel.snackbarMessage))
            .typography(Typography.bodyMdSemibold)
            .foregroundStyle(Colors.textOnFill)
            .padding(.horizontal, Spacing.spacing20)
            .padding(.vertical, Spacing.spacing12)
            .background(Colors.fillNeutral)
            .clipShape(Capsule())
    }

    private func orderNowTapped() {
        guard viewModel.orderNow() else { return }
        onOrderNow()
    }

    private func searchTapped() {
        router.path.append(HomeRoute.search(storeId: viewModel.storeId, items: searchableMenuItems))
    }

    private func myPageTapped() {
        router.path.append(HomeRoute.myInfo)
    }
}

#Preview {
    MenuOptionsView(
        storeId: "beomseokgwan",
        item: MenuItem(id: "coffee-1", name: "아메리카노", price: 4000, description: "산미가 적고 고소한 원두로 내린 기본 커피예요. 진하게 마시려면 샷을 추가해 보세요.", badge: .popular, isSoldOut: false),
        cart: CartStore(),
        onAddedToCart: {},
        onOrderNow: {}
    )
    .environment(HomeRouter())
}
