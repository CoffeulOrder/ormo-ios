//
//  ORMOWidgetLiveActivity.swift
//  ORMOWidget
//
//  v3("Live Activity v3 · Lock Screen" 1683:147623 / "· Dynamic Island" 1683:147365)에서
//  로고·상태 라벨 헤더를 통째로 뺐었는데(Dynamic Island는 대신 숫자를 감싼 진행률 링(Compact
//  Leading·Minimal)으로 단계를 보여줬다), v5("Live Activity v5 · Dynamic Island" 1821:230056,
//  2026-12-04)에서 Expanded·Lock Screen 둘 다 헤더가 되돌아왔다(좌측 로고·우측 짧은 상태
//  라벨). Compact·Minimal은 그대로 링만 쓴다(헤더 region을 다시 넣은 게 아님). 색은 메인 앱
//  DesignSystem을 가져올 수 없어(다른 타겟) 직접 값으로 적었다.
//  픽업 완료 단계는 어느 시안에도 없다(실제로도 픽업 즉시 Activity가 끝나 보일 일이 거의
//  없다) — 그래도 switch는 다뤄야 해서 픽업 대기와 같은 모습으로 둔다.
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
                // Figma 1821:230056 실측: 로고·상태 라벨이 카메라(센서 하우징) 옆 맨 윗줄을
                // 포함해서 디자인돼 있다 — 전부 .bottom에만 넣으면(실기기 확인, 2026-12-04) 그
                // 줄까지 시스템이 카메라를 위해 비워두는 공간 아래로 통째로 밀려서 전체 내용이
                // 카메라 쪽으로 밀려 올라간 것처럼 보이는 문제가 생겼다. .leading·.trailing에
                // 나눠 넣어야 카메라 양옆 맨 위 줄에 자리 잡는다(Apple 표준 Dynamic Island
                // Expanded 레이아웃 — v3 이전 커밋(27cc428)에 있던 방식으로 되돌림).
                DynamicIslandExpandedRegion(.leading) {
                    // .leading/.trailing은 섬 전체의 둥근 양옆 모서리 바로 안쪽이라, 여백 없이
                    // 두면 모서리 곡선에 가려진다(실기기 확인, 2026-12-04) — 높이(위아래)가
                    // 아니라 좌우로 섬 중앙쪽을 향해 살짝 밀어 넣어야 한다.
                    Image("OrmoLogoOnDark")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 37, height: 16)
                        .padding(.leading, 9)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(OrderActivityDynamicIslandExpandedView.headerLabel(for: context.state.phase))
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(OrderActivityDynamicIslandExpandedView.textBrand)
                        .padding(.trailing, 9)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    OrderActivityDynamicIslandExpandedView(attributes: context.attributes, state: context.state)
                }
            } compactLeading: {
                // Figma 94:638 "Leading" 컨테이너 실측상으로는 26×26 Ring이 36.67pt 높이 안에
                // 가운데 정렬돼 있지만, 거기 맞춰 .frame(height: 36.67)을 강제했더니 다른 앱과
                // Dynamic Island를 나눠 쓰는 상태(실기기 확인, 2026-12-03)에서 시스템이 주는
                // compactLeading 세로 공간이 solo일 때보다 좁아져 링 위쪽이 경계에 끼여 보이는
                // 회귀가 생겼다. 원래(이 감싸기 넣기 전)도 시스템이 알아서 가운데 정렬해줬으니,
                // 높이를 강제하지 않고 그대로 둔다.
                OrderProgressRingView(
                    phase: context.state.phase,
                    pickupNumber: context.attributes.pickupNumber,
                    diameter: 26,
                    numberFontSize: 11
                )
            } compactTrailing: {
                // 디자이너가 상태별 완성 PNG를 직접 줘서(모션 없음) 정지 이미지로 교체했다 —
                // Lottie는 Live Activity에 렌더 루프가 없어 시도했다 되돌렸다. 자세한 내용은
                // LiveOrderIllustrationView 참고.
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

    // 2026-12-04: v3에서 뺐던 로고·상태 라벨 헤더가 v5에서 다시 생겼다 — Dynamic Island 쪽
    // Figma("1821:230056")에 정확한 수치가 있어 그대로 가져왔고(헤더 높이 20, 헤더-Row 간격
    // 10, 위아래 패딩 16), Lock Screen 전용 노드는 따로 안 주셔서 같은 구조를 그대로 대응시켰다
    // — 실기기로 꼭 확인 필요. row의 .center 정렬은 그대로 둠(Lock Screen 전용 수치 확인 전).
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 10) {
                header
                row
            }
            stepsBar
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 16)
        // Figma는 rounded-[48px](3rem)이지만, 잠금 화면 Live Activity는 시스템이 바깥 윤곽을
        // 자체 마스크로 이미 둥글려서 씌운다 — 거기에 우리가 48pt로 따로 더 깎으면 두 모서리
        // 반지름이 안 맞아 시스템 배경(검은색)이 틈새로 비쳐 보인다(실기기 확인, 2026-12-03).
        // 시스템 마스크의 정확한 반지름을 알 방법이 없어 직접 맞출 수 없으므로 원복한다 —
        // 기본 사각형 그대로 둬야 시스템 마스크 안쪽을 정확히 채운다.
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

    // Steps 라벨과 같은 문구(Dynamic Island 쪽 헤더와 동일). 픽업 완료는 v5 시안에 없는 단계라
    // 기존과 같은 이유로 픽업 대기와 같은 문구를 재사용한다.
    private var headerLabel: String {
        switch state.phase {
        case .confirming: "주문 확인"
        case .making: "만드는 중"
        case .waitingPickup, .pickedUp: "픽업 대기"
        }
    }

    private var headerLabelColor: Color {
        switch state.phase {
        case .waitingPickup: .white
        case .pickedUp: Self.textTertiary
        default: Self.textBrand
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
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(subtitleColor)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            // Figma 실측: Lock Screen 일러스트가 52×52로 줄어서 Expanded와 완전히 같은 크기·
            // 좌표가 됐다 — 조각 전용 60pt 에셋은 더 안 쓰이니 LiveOrderIllustrationView에서
            // 통째로 뺐다.
            LiveOrderIllustrationView(phase: state.phase, diameter: 52)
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

    var subtitle: String { Self.subtitle(attributes: attributes, state: state) }

    private var backgroundColor: Color { state.phase == .waitingPickup ? Self.brand : .white }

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

    // 로고·상태 라벨은 ORMOWidgetLiveActivity의 DynamicIslandExpandedRegion(.leading/.trailing)으로
    // 옮겨서 카메라 양옆 맨 윗줄에 자리 잡는다(이 뷰는 그 아래 .bottom 영역 내용만 그린다) —
    // 전부 여기 .bottom에 넣었다가 카메라 쪽으로 전체가 밀려 올라가 보이는 문제가 있었다
    // (실기기 확인, 2026-12-04). v3 이전 커밋(27cc428)에 있던 원래 구조로 되돌림.
    //
    // Figma "1821:230056 Live Activity v5 · Dynamic Island" 실측: Illust가 이제 52×52 칸
    // 안에서만 그려져(칸 잘림, 60pt 시절의 바깥 여백 없음) row-stepsBar 간격도 더는 6으로 보정할
    // 필요 없이 Figma 값(12) 그대로 쓴다. 위 패딩은 안 줌 — 헤더(.leading/.trailing)와 .bottom
    // 사이 간격은 시스템이 알아서 잡아준다(여기서 또 주면 이중 여백이 된다).
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            row
            stepsBar
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 16)
    }

    // Steps 라벨과 같은 문구를 그대로 쓴다(Figma 실측: 같은 텍스트). 픽업 완료는 v5 시안에도
    // 없는 단계라 기존과 같은 이유로 픽업 대기와 같은 문구를 재사용한다. ORMOWidgetLiveActivity의
    // DynamicIslandExpandedRegion(.trailing)에서 뷰 인스턴스 없이 호출해야 해서 static이다.
    static func headerLabel(for phase: OrderActivityAttributes.ContentState.Phase) -> String {
        switch phase {
        case .confirming: "주문 확인"
        case .making: "만드는 중"
        case .waitingPickup, .pickedUp: "픽업 대기"
        }
    }

    // Lock Screen과 같은 이유로 overlay(.trailing) 대신 HStack으로 바꿨다 — 실측 기기에서
    // 일러스트가 아래로 처져 보이던 문제(글자 상자 높이 기준으로 가운데를 잡던 탓)를 없앤다.
    // 정렬은 Figma 실측(Text 프레임이 Row 52pt 안에서 y=4~52, 즉 바닥에 딱 맞음)대로 .bottom —
    // 일러스트(52)가 글자 상자(48)보다 커서, 가운데가 아니라 바닥 기준으로 나란히 놓인다.
    // 일러스트는 Figma 기준 52×52라 diameter를 직접 넘긴다(바깥에서 scaleEffect로 눈속임하면
    // 레이아웃 차지 크기가 60×60으로 그대로 보고돼 옆 콘텐츠를 밀어낸다 — OrderProgressRingView
    // 주석 참고).
    private var row: some View {
        HStack(alignment: .bottom, spacing: 12) {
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
