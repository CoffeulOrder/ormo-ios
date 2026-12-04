import Foundation

// 재주문(OrderDetailViewModel·OrderHistoryViewModel 둘 다 씀) — 과거 주문엔 옵션 "이름 요약"
// (예: "M | ICE | 샷추가")만 있고 실제 옵션 항목 ID가 없다(서버의 주문 상세·내역 응답이 애초에
// 옵션 이름 문자열만 내려주고 ID는 안 내려줌 — RemoteOrderRepository.OrderItemData 참고).
// 주문 생성 API(POST /orders)는 optionItemIds만 보고 옵션을 반영하기 때문에, 그대로 두면
// 재주문 시 필수 옵션이 빠져 서버가 주문 생성을 거부한다.
//
// 지금 메뉴의 옵션 선택지 "이름"과 매칭해서 ID를 되살린다 — 그 사이 옵션 이름이 바뀌었거나
// 삭제됐으면 그 옵션만 못 되살리고 넘어간다(완전히 정확하진 않지만, 지금처럼 전부 안 담기는
// 것보단 훨씬 낫다). 근본적으로는 서버가 주문 상세·내역에 옵션 ID를 내려주는 게 맞다.
enum OrderReorderBuilder {
    // 서버가 옵션 이름을 합칠 때 쓰는 구분자와 같다(RemoteOrderRepository: $0.options.joined(separator: " | ")).
    private static let optionSeparator = " | "

    // 담긴 메뉴가 전부 품절이면 nil을 돌려준다.
    static func lineItems(for order: Order, menuRepository: MenuRepository) async -> [CartLineItem]? {
        guard let menu = try? await menuRepository.fetchStoreMenu(storeId: order.storeId) else {
            return order.items.map { orderItem in
                CartLineItem(
                    id: UUID().uuidString,
                    menuItemId: orderItem.name,
                    menuItemName: orderItem.name,
                    quantity: orderItem.quantity,
                    unitPrice: order.subtotalPrice / max(order.items.count, 1),
                    optionsSummary: orderItem.optionsSummary
                )
            }
        }

        let availableItems = menu.recentOrders + menu.categories.flatMap(\.items)
        // 같은 메뉴를 여러 줄 재주문하는 경우(예: 아메리카노 2건) 옵션 상세를 중복으로 불러오지 않는다.
        var detailCache: [String: MenuItemDetail] = [:]

        var lineItems: [CartLineItem] = []
        for orderItem in order.items {
            guard let match = availableItems.first(where: { $0.name == orderItem.name }), !match.isSoldOut else { continue }

            let optionItemIds = await resolvedOptionItemIds(
                summary: orderItem.optionsSummary,
                storeId: order.storeId,
                menuItemId: match.id,
                menuRepository: menuRepository,
                cache: &detailCache
            )

            lineItems.append(
                CartLineItem(
                    id: UUID().uuidString,
                    menuItemId: match.id,
                    menuItemName: match.name,
                    quantity: orderItem.quantity,
                    unitPrice: match.price,
                    optionsSummary: orderItem.optionsSummary,
                    optionItemIds: optionItemIds
                )
            )
        }
        return lineItems.isEmpty ? nil : lineItems
    }

    private static func resolvedOptionItemIds(
        summary: String,
        storeId: String,
        menuItemId: String,
        menuRepository: MenuRepository,
        cache: inout [String: MenuItemDetail]
    ) async -> [String] {
        let names = summary.components(separatedBy: optionSeparator)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        guard !names.isEmpty else { return [] }

        let detail: MenuItemDetail?
        if let cached = cache[menuItemId] {
            detail = cached
        } else {
            detail = try? await menuRepository.fetchItemDetail(storeId: storeId, itemId: menuItemId)
            if let detail {
                cache[menuItemId] = detail
            }
        }
        guard let detail else { return [] }

        let allChoices = detail.optionGroups.flatMap(\.choices)
        // 이름이 안 겹치는 걸 전제로 한다(이 앱 메뉴 구조상 한 아이템 안에서 옵션 이름이 겹치는
        // 경우는 없다) — 매칭 실패한 이름은 그냥 빠진다.
        return names.compactMap { name in
            allChoices.first(where: { $0.name == name })?.id
        }
    }
}
