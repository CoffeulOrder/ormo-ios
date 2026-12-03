//
//  ORMOWidgetLiveActivity.swift
//  ORMOWidget
//
//  Figma "4.5.2 잠금 화면 · 실시간 현황"(295:4851) 4개 상태(주문 확인 중·만드는 중·픽업 대기·
//  픽업 완료)는 그대로 두고, Dynamic Island는 "Live Activity v3 · Dynamic Island"(1683:147365)
//  리디자인을 반영했다. v3는 로고·상태 라벨 헤더를 없애고 대신 숫자를 감싼 진행률 링(Compact
//  Leading·Minimal)으로 단계를 보여준다 — 그래서 카메라 옆 .leading/.trailing 헤더 region도
//  통째로 뺐다. 색은 메인 앱 DesignSystem을 가져올 수 없어(다른 타겟) 직접 값으로 적었다.
//  픽업 완료 단계는 v3 Dynamic Island 시안에 없다(실제로도 픽업 즉시 Activity가 끝나 보일 일이
//  거의 없다) — 그래도 switch는 다뤄야 해서 픽업 대기와 같은 "꽉 찬 링"으로 둔다.
//

import ActivityKit
import WidgetKit
import SwiftUI

struct ORMOWidgetLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: OrderActivityAttributes.self) { context in
            OrderActivityCardView(attributes: context.attributes, state: context.state)
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.bottom) {
                    OrderActivityDynamicIslandExpandedView(attributes: context.attributes, state: context.state)
                }
            } compactLeading: {
                // Figma 94:638 "Leading" 컨테이너 실측: 높이가 26이 아니라 36.67이고, 그 안에
                // 26×26 Ring이 위아래 5.335pt씩 여백을 두고 가운데 정렬돼 있다. 그래서 Figma와
                // 동일하게 36.67pt 높이 컨테이너로 직접 감싸 가운데 정렬을 강제한다(디버깅 중
                // 20×20으로 줄여봤었는데, 진짜 원인은 아래 compactTrailing 쪽이었다 — 26으로
                // 되돌림).
                OrderProgressRingView(
                    phase: context.state.phase,
                    pickupNumber: context.attributes.pickupNumber,
                    diameter: 26,
                    numberFontSize: 11
                )
                .frame(height: 36.67)
            } compactTrailing: {
                // 아이콘이 알약 아래로 삐져나오던 실기기 버그(2026-12-02)의 진짜 원인은 여기였다:
                // LiveOrderIllustrationView가 Lock Screen(60pt) 좌표를 diameter/60 비율로 축소해
                // 쓰다 보니 26pt에서 오차가 쌓였다. 디자이너가 v5에서 Compact(26) 전용 합성 에셋
                // (LiveOrderCompact*)을 새로 내보내줘서, 이제 비율 계산 자체가 없어 오차가 안
                // 생긴다 — 그래서 바로 전에 임시로 넣었던 .offset(y: -4) 보정도 더는 필요 없다.
                LiveOrderIllustrationView(phase: context.state.phase, diameter: 26)
                    .frame(height: 36.67)
            } minimal: {
                OrderProgressRingView(
                    phase: context.state.phase,
                    pickupNumber: context.attributes.pickupNumber,
                    diameter: 28,
                    numberFontSize: 12
                )
            }
        }
    }
}

// Figma 1683:147365의 "Ring"(Track + Arc + Cap Start/End)을 그대로 옮긴 진행률 링. Figma는 호의
// 둥근 끝을 "Cap Start/End" 원을 따로 그려서 흉내 냈지만, SwiftUI는 StrokeStyle(lineCap: .round)
// 하나로 정확히 같은 모양이 나와 따로 그릴 필요가 없다. 실제 SVG 경로 좌표로 각도를 역산해보면
// 확인 중=120°(1/3), 만드는 중=240°(2/3), 픽업 대기=360°(꽉 참) — 정확히 "3단계 중 n단계 완료"
// 비율이라서, OrderActivityCardView.stepIndex(for:)가 주는 0~2 값을 그대로 (n+1)/3로 쓴다.
// 링 두께 비율(지름의 10.625%)은 Compact(26pt)·Minimal(28pt) 두 트랙 SVG 모두 동일했다.
//
// Circle().stroke(lineWidth:)는 원의 "경로"를 기준으로 선을 가운데 걸쳐 그려서, 선 두께의 절반
// 만큼 지정한 frame 바깥으로 삐져나간다(Figma의 Track SVG는 바깥 테두리가 정확히 지름과 같아서
// 이렇게 삐져나가면 안 된다). 그래서 반지름을 선 두께의 절반만큼 미리 inset한 원에 그린다 —
// 그러면 선의 바깥쪽 끝이 정확히 diameter 경계에 맞아떨어진다.
struct OrderProgressRingView: View {
    let phase: OrderActivityAttributes.ContentState.Phase
    let pickupNumber: Int
    let diameter: CGFloat
    let numberFontSize: CGFloat

    private var progress: CGFloat {
        CGFloat(OrderActivityCardView.stepIndex(for: phase) + 1) / 3
    }

    private var strokeWidth: CGFloat { diameter * 0.10625 }
    private var ringCircle: some Shape { Circle().inset(by: strokeWidth / 2) }

    var body: some View {
        Text("\(pickupNumber)")
            .font(.system(size: numberFontSize, weight: .semibold))
            .foregroundStyle(OrderActivityDynamicIslandExpandedView.textBrand)
            .frame(width: diameter, height: diameter)
            .background {
                ZStack {
                    ringCircle
                        .stroke(OrderActivityDynamicIslandExpandedView.neutralWeak, lineWidth: strokeWidth)
                    ringCircle
                        .trim(from: 0, to: progress)
                        .stroke(OrderActivityCardView.brand, style: StrokeStyle(lineWidth: strokeWidth, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                }
            }
            .frame(width: diameter, height: diameter)
            .clipped()
    }
}

// Figma "Live Activity · Lock Screen"(295:4851) 실측: 번호를 담는 별도 사각 타일이 없다 —
// 제목 글자 맨 앞 "27번"이 brand 색으로 끼어들고, 오른쪽에 본문 Live Order Bar와 같은 일러스트
// (주문 확인 중=프린터, 만드는 중=컵+커피 표면+물방울, 픽업 대기·완료=컵)가 들어간다.
struct OrderActivityCardView: View {
    let attributes: OrderActivityAttributes
    let state: OrderActivityAttributes.ContentState

    static let brand = Color(red: 0x29 / 255, green: 0x8d / 255, blue: 0xff / 255)
    private static let neutralWeak = Color.black.opacity(0.05)
    // "27번" 숫자는 밝은 배경(잠금 화면 카드)·어두운 배경(Dynamic Island) 어느 쪽에서도 Figma
    // 원본이 똑같이 이 brand 색 그대로를 쓴다(대비를 위해 밝게 바꾸지 않는다).
    static let textBrand = Color(red: 0x00 / 255, green: 0x6b / 255, blue: 0xdf / 255)
    private static let textPrimary = Color.black.opacity(0.8)
    private static let textSecondary = Color.black.opacity(0.7)
    private static let textTertiary = Color.black.opacity(0.58)

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            row
            stepsBar
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(backgroundColor)
    }

    private var header: some View {
        HStack {
            Image(state.phase == .waitingPickup ? "OrmoLogoOnDark" : "OrmoLogo")
                .resizable()
                .scaledToFit()
                .frame(width: 37, height: 16)
            Spacer()
            Text(headerLabel)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(headerLabelColor)
        }
    }

    // VStack에 패딩만 주고 일러스트를 .overlay(.trailing)로 겹치던 이전 방식은, 제목·설명 글자
    // 상자의 실제 높이(긴 매장명이 한 줄 안에 다 안 들어가거나 기기별 글자 크기 설정에 따라
    // 달라짐)를 기준으로 가운데를 잡다 보니 실측 기기에서 일러스트가 아래로 처져 보였다
    // (실측 확인). HStack(alignment: .center)로 바꾸면 높이가 얼마든 둘이 항상 같은 줄 가운데에
    // 나란히 놓인다. 제목·설명도 한 줄로 고정해서 상자 높이가 기기마다 달라지지 않게 한다.
    private var row: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                titleText
                    .lineLimit(1)
                Text(subtitle)
                    .font(.system(size: 14, weight: subtitleWeight))
                    .foregroundStyle(subtitleColor)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            LiveOrderIllustrationView(phase: state.phase)
        }
    }

    private var titleText: Text {
        switch state.phase {
        case .confirming, .making:
            Text("\(attributes.pickupNumber)번")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Self.textBrand)
                + Text(" \(Self.title(for: state.phase))")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Self.textPrimary)
        case .waitingPickup:
            Text("\(attributes.pickupNumber)번 \(Self.title(for: state.phase))")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(.white)
        case .pickedUp:
            Text("\(attributes.pickupNumber)번 \(Self.title(for: state.phase))")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(Self.textPrimary)
        }
    }

    private var stepsBar: some View {
        VStack(spacing: 8) {
            HStack(spacing: 4) {
                segment(stepIndex: 0, corners: .leading)
                segment(stepIndex: 1, corners: .none)
                segment(stepIndex: 2, corners: .trailing)
            }
            .frame(height: 8)
            HStack(spacing: 8) {
                stepLabel("주문 확인", stepIndex: 0)
                stepLabel("만드는 중", stepIndex: 1)
                stepLabel("픽업 대기", stepIndex: 2)
            }
        }
    }

    private enum SegmentCorners { case leading, trailing, none }

    private func segment(stepIndex: Int, corners: SegmentCorners) -> some View {
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: corners == .leading ? 999 : 0,
            bottomLeadingRadius: corners == .leading ? 999 : 0,
            bottomTrailingRadius: corners == .trailing ? 999 : 0,
            topTrailingRadius: corners == .trailing ? 999 : 0
        )
        return shape
            .fill(segmentColor(stepIndex))
            .frame(maxWidth: .infinity)
    }

    private func stepLabel(_ text: String, stepIndex: Int) -> some View {
        let isActive = stepIndex == OrderActivityCardView.stepIndex(for: state.phase)
        return Text(text)
            .font(.system(size: 12, weight: isActive ? .semibold : .medium))
            .foregroundStyle(labelColor(isActive: isActive))
            .frame(maxWidth: .infinity)
    }

    // Phase의 rawValue는 서버/직렬화용 문자열이라 단계 바의 "몇 번째 칸"에는 못 쓴다.
    static func stepIndex(for phase: OrderActivityAttributes.ContentState.Phase) -> Int {
        switch phase {
        case .confirming: 0
        case .making: 1
        case .waitingPickup, .pickedUp: 2
        }
    }

    static func title(for phase: OrderActivityAttributes.ContentState.Phase) -> String {
        switch phase {
        case .confirming: "주문 확인 중이에요"
        case .making: "음료를 만들고 있어요"
        case .waitingPickup: "음료가 준비되었어요"
        case .pickedUp: "음료를 받았어요"
        }
    }

    static func subtitle(attributes: OrderActivityAttributes, state: OrderActivityAttributes.ContentState) -> String {
        switch state.phase {
        case .confirming, .making:
            if let queueCount = state.queueCount {
                "\(attributes.storeName) · 내 앞에 \(queueCount)건"
            } else {
                attributes.storeName
            }
        case .waitingPickup:
            if let deadline = state.pickupDeadline {
                "\(timeFormatter.string(from: deadline))까지 받아 주세요"
            } else {
                "매장에서 받아 주세요"
            }
        case .pickedUp:
            "\(attributes.storeName) · 맛있게 드세요"
        }
    }

    private var subtitleWeight: Font.Weight {
        switch state.phase {
        case .confirming, .making: .regular
        case .waitingPickup, .pickedUp: .medium
        }
    }

    var subtitle: String { Self.subtitle(attributes: attributes, state: state) }

    private var headerLabel: String {
        switch state.phase {
        case .confirming: "주문 확인 중"
        case .making: "만드는 중"
        case .waitingPickup: "픽업 대기"
        case .pickedUp: "픽업 완료"
        }
    }

    private var backgroundColor: Color { state.phase == .waitingPickup ? Self.brand : .white }

    private var headerLabelColor: Color {
        switch state.phase {
        case .waitingPickup: .white
        case .pickedUp: Self.textTertiary
        default: Self.textBrand
        }
    }

    private var subtitleColor: Color { state.phase == .waitingPickup ? .white.opacity(0.85) : Self.textSecondary }

    func segmentColor(_ index: Int) -> Color {
        switch state.phase {
        case .confirming: index == 0 ? Self.brand : Self.neutralWeak
        case .making: index <= 1 ? Self.brand : Self.neutralWeak
        case .waitingPickup: .white
        case .pickedUp: Self.textTertiary
        }
    }

    func labelColor(isActive: Bool) -> Color {
        switch state.phase {
        case .waitingPickup: .white.opacity(isActive ? 1 : 0.7)
        case .pickedUp: Self.textTertiary
        default: isActive ? Self.textBrand : Self.textTertiary
        }
    }
}

// Figma "Live Activity v3 · Dynamic Island"(1683:147365) 개발 주석: "Expanded 안쪽은 Live
// Activity · Lock Screen 컴포넌트를 그대로 넣고 색만 다크로 덮어써요." 아일랜드는 상태와 무관하게
// 항상 검정이라(잠금 화면의 "픽업 대기 = 브랜드 색 꽉 채움" 같은 반전 배경은 여기 없다), 레이아웃은
// 잠금 화면과 같고 글자·막대 색만 이 파일의 다크 팔레트 토큰(Semantic/Text·Fill 다크 값)으로
// 바꾼다. v3에서 로고·상태 라벨 헤더가 통째로 빠져서 더는 쓰지 않는다.
struct OrderActivityDynamicIslandExpandedView: View {
    let attributes: OrderActivityAttributes
    let state: OrderActivityAttributes.ContentState

    // Figma "Semantic/Text/Brand" 다크 값. Lock Screen의 OrderActivityCardView.textBrand(밝은
    // 배경용, #006bdf)와 달리 검정 배경에서만 쓰는 더 밝은 블루라 값이 다르다.
    static let textBrand = Color(red: 0x37 / 255, green: 0x9d / 255, blue: 0xfe / 255)
    private static let textPrimary = Color(red: 0xe4 / 255, green: 0xe4 / 255, blue: 0xe5 / 255)
    private static let textSecondary = Color(red: 253 / 255, green: 253 / 255, blue: 255 / 255).opacity(0.75)
    private static let textTertiary = Color(red: 248 / 255, green: 248 / 255, blue: 255 / 255).opacity(0.6)
    // "Semantic/Fill/Neutral Weak" 다크 값 — 비활성 단계 바 칸·진행률 링 트랙에 같이 쓴다.
    static let neutralWeak = Color(red: 217 / 255, green: 217 / 255, blue: 255 / 255).opacity(0.109804)

    // row-stepsBar 간격은 Figma 문서상 gap-12가 아니라 6을 써야 한다 — get_metadata로 받은
    // 절대좌표로 확인해보면, Figma의 "Row" 프레임 자체는 글자 높이(48)만큼만 차지하고 일러스트
    // (60)는 그 박스 밖으로(절대좌표 top=-6) 위아래 6px씩 넘쳐 그려진다. 반면 우리 HStack은
    // 일러스트가 제일 큰 자식이라 row 자체가 그 60을 그대로 차지해서 겹침이 없다. 거기다
    // 컵 그림은 일러스트 60×60 박스 안에서도 아래쪽에 1.64px 여백을 두고 떠 있다. 그래서
    // "컵 그림 아래쪽 ~ 단계 바"가 정확히 7.64px가 되려면, 우리 쪽 간격은 6(= 7.64 − 1.64)이어야
    // Figma가 가리키는 "컵과 바 사이 7.64px"와 실제로 같아진다(12를 그대로 쓰면 13.64가 된다).
    //
    // 맨 위 pt 18은 Figma 컨테이너 자체 값 그대로 — 예전엔 로고·라벨 헤더가 이 자리를 차지해서
    // 따로 필요 없었지만, v3는 헤더가 없어져서 카메라 바로 아래 숨 쉴 공간을 직접 줘야 한다.
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            row
            stepsBar
        }
        .padding(.horizontal, 20)
        .padding(.top, 18)
        .padding(.bottom, 20)
    }

    // Lock Screen과 같은 이유로 overlay(.trailing) 대신 HStack으로 바꿨다 — 실측 기기에서
    // 일러스트가 아래로 처져 보이던 문제(글자 상자 높이 기준으로 가운데를 잡던 탓)를 없앤다.
    // 일러스트는 Figma 기준 52×52라 diameter를 직접 넘긴다(바깥에서 scaleEffect로 눈속임하면
    // 레이아웃 차지 크기가 60×60으로 그대로 보고돼 옆 콘텐츠를 밀어낸다 — OrderProgressRingView
    // 주석 참고).
    private var row: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                titleText
                    .lineLimit(1)
                Text(subtitle)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Self.textSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            LiveOrderIllustrationView(phase: state.phase, diameter: 52)
        }
    }

    private var titleText: Text {
        Text("\(attributes.pickupNumber)번")
            .font(.system(size: 18, weight: .semibold))
            .foregroundStyle(Self.textBrand)
            + Text(" \(OrderActivityCardView.title(for: state.phase))")
            .font(.system(size: 18, weight: .semibold))
            .foregroundStyle(Self.textPrimary)
    }

    private var stepsBar: some View {
        VStack(spacing: 8) {
            HStack(spacing: 4) {
                segment(stepIndex: 0, corners: .leading)
                segment(stepIndex: 1, corners: .none)
                segment(stepIndex: 2, corners: .trailing)
            }
            .frame(height: 8)
            HStack(spacing: 8) {
                stepLabel("주문 확인", stepIndex: 0)
                stepLabel("만드는 중", stepIndex: 1)
                stepLabel("픽업 대기", stepIndex: 2)
            }
        }
    }

    private enum SegmentCorners { case leading, trailing, none }

    private func segment(stepIndex: Int, corners: SegmentCorners) -> some View {
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: corners == .leading ? 999 : 0,
            bottomLeadingRadius: corners == .leading ? 999 : 0,
            bottomTrailingRadius: corners == .trailing ? 999 : 0,
            topTrailingRadius: corners == .trailing ? 999 : 0
        )
        return shape
            .fill(segmentColor(stepIndex))
            .frame(maxWidth: .infinity)
    }

    private func stepLabel(_ text: String, stepIndex: Int) -> some View {
        let isActive = stepIndex == OrderActivityCardView.stepIndex(for: state.phase)
        return Text(text)
            .font(.system(size: 12, weight: isActive ? .semibold : .medium))
            .foregroundStyle(isActive ? Self.textBrand : Self.textTertiary)
            .frame(maxWidth: .infinity)
    }

    private var subtitle: String { OrderActivityCardView.subtitle(attributes: attributes, state: state) }

    // 픽업 완료는 v3 Dynamic Island 시안에 없는 단계라, stepIndex가 픽업 대기와 같은 값(2)을 주는
    // 걸 그대로 받아들여 "꽉 찬 바"로 둔다(픽업 대기와 구분 못 하지만, 거의 보일 일이 없는 상태다).
    private func segmentColor(_ index: Int) -> Color {
        index <= OrderActivityCardView.stepIndex(for: state.phase) ? OrderActivityCardView.brand : Self.neutralWeak
    }
}

extension OrderActivityAttributes {
    fileprivate static var preview: OrderActivityAttributes {
        OrderActivityAttributes(pickupNumber: 27, storeName: "범석관 카페")
    }
}

extension OrderActivityAttributes.ContentState {
    fileprivate static var confirming: OrderActivityAttributes.ContentState {
        .init(phase: .confirming, queueCount: 3, pickupDeadline: nil)
    }

    fileprivate static var making: OrderActivityAttributes.ContentState {
        .init(phase: .making, queueCount: 2, pickupDeadline: nil)
    }

    fileprivate static var waitingPickup: OrderActivityAttributes.ContentState {
        .init(phase: .waitingPickup, queueCount: nil, pickupDeadline: Calendar.current.date(byAdding: .minute, value: 20, to: .now))
    }

    fileprivate static var pickedUp: OrderActivityAttributes.ContentState {
        .init(phase: .pickedUp, queueCount: nil, pickupDeadline: nil)
    }
}

#Preview("Notification", as: .content, using: OrderActivityAttributes.preview) {
    ORMOWidgetLiveActivity()
} contentStates: {
    OrderActivityAttributes.ContentState.confirming
    OrderActivityAttributes.ContentState.making
    OrderActivityAttributes.ContentState.waitingPickup
    OrderActivityAttributes.ContentState.pickedUp
}

#Preview("Dynamic Island Expanded", as: .dynamicIsland(.expanded), using: OrderActivityAttributes.preview) {
    ORMOWidgetLiveActivity()
} contentStates: {
    OrderActivityAttributes.ContentState.confirming
    OrderActivityAttributes.ContentState.making
    OrderActivityAttributes.ContentState.waitingPickup
    OrderActivityAttributes.ContentState.pickedUp
}

#Preview("Dynamic Island Compact", as: .dynamicIsland(.compact), using: OrderActivityAttributes.preview) {
    ORMOWidgetLiveActivity()
} contentStates: {
    OrderActivityAttributes.ContentState.making
}

#Preview("Dynamic Island Minimal", as: .dynamicIsland(.minimal), using: OrderActivityAttributes.preview) {
    ORMOWidgetLiveActivity()
} contentStates: {
    OrderActivityAttributes.ContentState.making
}
