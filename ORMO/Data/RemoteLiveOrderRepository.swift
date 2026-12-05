import Foundation

// 홈 화면 상단 "진행 중인 주문" 구역. 1초마다 들여다보던 Mock과 달리 실서버는 폴링 간격을
// 넉넉히 둔다. 목록 API(필터=ACTIVE)는 대기 건수(aheadCount)를 안 줘서, 후보로 추린 주문마다
// 상세를 한 번씩 더 불러온다(최대 3건이라 부담은 적다).
struct RemoteLiveOrderRepository: LiveOrderRepository {
    private static let pollIntervalSeconds: UInt64 = 5
    private static let maxVisibleOrders = 3

    private struct OrderListItemData: Decodable {
        let orderId: Int
        let storeName: String
        let status: String
        let pickupNo: Int?
    }

    private struct OrderListData: Decodable {
        let content: [OrderListItemData]
    }

    private struct TimelineData: Decodable {
        let readyAt: String?
    }

    private struct OrderDetailData: Decodable {
        let aheadCount: Int?
        let pickupDeadline: String?
        let timeline: TimelineData
    }

    private static let pickupTimeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    func observeLiveOrders(storeName: String) -> AsyncStream<[LiveOrder]> {
        AsyncStream { continuation in
            let task = Task {
                var lastSignature = ""
                var previousStages: [Int: OrderStage] = [:]
                while !Task.isCancelled {
                    let liveOrders = (try? await Self.currentLiveOrders(storeName: storeName)) ?? []
                    // 이 폴링은 홈 화면이 떠 있는 한 어느 화면을 보고 있든(주문 상세를 안 열어도)
                    // 계속 돌아간다 — MockOrderProgressionScheduler와 같은 역할을, 실서버 주문에
                    // 대해서도 여기서 맡아 Live Activity 갱신·대체 알림이 화면 생명주기와 무관하게
                    // 계속 동작하게 한다.
                    await Self.syncOrderNotifications(current: liveOrders, previousStages: &previousStages)
                    let signature = liveOrders
                        .map { "\($0.orderId)-\($0.stage)-\($0.queueCount)-\($0.pickupDeadlineText)" }
                        .joined(separator: "|")
                    if signature != lastSignature {
                        continuation.yield(liveOrders)
                        lastSignature = signature
                    }
                    // 활성 주문이 없으면 더 폴링할 이유가 없어 여기서 멈춘다. 결제가 끝나 새
                    // 활성 주문이 생기면 HomeRouter.liveOrderRefreshTrigger로 다시 시작된다.
                    guard !liveOrders.isEmpty else { break }
                    try? await Task.sleep(for: .seconds(Self.pollIntervalSeconds))
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    // 직전 틱과 비교해 상태가 바뀐 주문만 골라, 바뀐 주문에 한해서만 전체 Order를 추가로 불러와
    // Live Activity를 갱신하고(픽업 대기로 바뀌면) 대체 알림을 보낸다. 직전 틱엔 있었는데 이번
    // 틱엔 없는 주문(픽업 완료·취소·환불 등 종료 상태)은 Live Activity를 끝낸다.
    private static func syncOrderNotifications(current: [LiveOrder], previousStages: inout [Int: OrderStage]) async {
        let orderRepository = RemoteOrderRepository()
        let currentIds = Set(current.map(\.orderId))

        for liveOrder in current {
            let previousStage = previousStages[liveOrder.orderId]
            previousStages[liveOrder.orderId] = liveOrder.stage
            guard previousStage != liveOrder.stage else { continue }
            guard let order = try? await orderRepository.fetchOrder(orderId: liveOrder.orderId) else { continue }

            if liveOrder.stage == .readyForPickup, previousStage != .readyForPickup {
                await OrderPushNotifier.scheduleIfNeeded(for: order)
            }
            await OrderLiveActivityController.update(for: order, queueCount: liveOrder.queueCount)
        }

        let endedIds = Set(previousStages.keys).subtracting(currentIds)
        for orderId in endedIds {
            previousStages[orderId] = nil
            guard let order = try? await orderRepository.fetchOrder(orderId: orderId) else { continue }
            await OrderPushNotifier.scheduleIfNeeded(for: order)
            await OrderLiveActivityController.end(for: order)
        }
    }

    private static func currentLiveOrders(storeName: String) async throws -> [LiveOrder] {
        let endpoint = Endpoint(
            method: .get,
            path: "/api/v1/orders",
            queryItems: [URLQueryItem(name: "filter", value: "ACTIVE"), URLQueryItem(name: "size", value: "50")]
        )
        let list: OrderListData = try await APIClient.shared.send(endpoint, decodingDataAs: OrderListData.self)
        let candidates = list.content.filter { $0.storeName == storeName }.prefix(maxVisibleOrders)

        return await withTaskGroup(of: LiveOrder?.self) { group in
            for item in candidates {
                group.addTask { await liveOrder(from: item) }
            }
            var results: [LiveOrder] = []
            for await result in group {
                if let result { results.append(result) }
            }
            return results
        }
    }

    private static func liveOrder(from item: OrderListItemData) async -> LiveOrder? {
        let stage: OrderStage
        switch item.status {
        case "REQUESTED", "ACCEPTED": stage = .confirming
        case "MAKING": stage = .making
        case "READY": stage = .readyForPickup
        default: return nil
        }

        let detailEndpoint = Endpoint(method: .get, path: "/api/v1/orders/\(item.orderId)")
        guard let detail = try? await APIClient.shared.send(detailEndpoint, decodingDataAs: OrderDetailData.self) else { return nil }

        var pickupDeadlineText = ""
        if stage == .readyForPickup,
           let deadline = Order.resolvePickupDeadline(
               serverDeadline: APIDateParsing.date(detail.pickupDeadline),
               readyAt: APIDateParsing.date(detail.timeline.readyAt)
           ) {
            pickupDeadlineText = "\(pickupTimeFormatter.string(from: deadline))까지 받아주세요"
        }

        return LiveOrder(
            orderId: item.orderId,
            pickupNumber: item.pickupNo ?? 0,
            storeName: item.storeName,
            stage: stage,
            queueCount: detail.aheadCount ?? 0,
            pickupDeadlineText: pickupDeadlineText
        )
    }
}
