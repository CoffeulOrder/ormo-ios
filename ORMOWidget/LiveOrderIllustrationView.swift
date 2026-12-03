import SwiftUI

// Figma "295:4851 Live Activity · Lock Screen"의 "Illust"(60×60) 실측 좌표를 그대로 옮겼다.
// 메인 앱(ORMO/DesignSystem/LiveOrderIllustrationView)은 Lottie로 애니메이션하지만, 이 타겟은
// 위젯이라 Lottie를 새로 추가하지 않고, 시스템이 스냅샷으로 주기적으로만 다시 그리는 Live
// Activity 특성상 정지 그림 한 장으로도 충분해서 절대좌표로 조립한 정지 일러스트로 옮겼다.
//
// diameter는 기본 60(Lock Screen 실측 그대로)이고, Dynamic Island처럼 더 작게 써야 할 땐 이
// 값을 바꿔 쓴다 — 바깥에서 .scaleEffect + .frame으로 눈속임하면 레이아웃 차지 크기는 그대로
// 60×60으로 보고돼서(스케일은 "그려지는 픽셀"만 줄이고 "차지하는 공간"은 안 줄인다), Dynamic
// Island의 좁은 compact 슬롯에서 그 여백이 옆 칸(진행률 링)을 밀어내거나 덮어버렸다(실기기
// 실측). 그래서 모든 좌표·크기를 diameter 비율로 직접 계산해 진짜 작은 레이아웃으로 그린다.
//
// — 그런데 바로 그 "Lock Screen(60pt) 좌표를 diameter/60으로 비율 축소" 방식이 Compact(26pt)
// 에서 실기기 버그의 원인이었다(아이콘이 알약 밖으로 삐져나옴 — 2026-12-02 실기기 확인).
// 디자이너가 Figma "1841:12005 Assets · 실시간 현황 v5 · 그림 조각"에서 Expanded(52)·
// Compact(26) 전용으로 칸 크기와 완전히 같은 투명 PNG를 다시 내보내줬다("번호 순서대로
// 겹치기만 하면 됨, offset 계산 없음"). 애니메이션을 안 쓰는 건 그대로라 조각을 또 겹칠
// 필요도 없이, Figma가 이미 합성해 둔 "_full" 한 장만 받아 리소스 스크립트로 조각들을
// 3x 해상도로 재조립해 Assets.xcassets에 넣었다(LiveOrderExpanded*/LiveOrderCompact*).
// 그래서 Expanded·Compact는 비율 계산이 아예 없고, Lock Screen(60)만 기존 조각 조립 방식이
// 남아있다(v5 에셋 시트에 60pt 버전이 없어서 그대로 둠).
struct LiveOrderIllustrationView: View {
    let phase: OrderActivityAttributes.ContentState.Phase
    var diameter: CGFloat = 60

    private var scale: CGFloat { diameter / 60 }

    // Figma "Coffee"(32c41.svg)의 방사형 그라데이션 색 그대로.
    private static let coffeeGradient = RadialGradient(
        colors: [
            Color(red: 0x7B / 255, green: 0x54 / 255, blue: 0x40 / 255),
            Color(red: 0x8F / 255, green: 0x66 / 255, blue: 0x4D / 255),
            Color(red: 0x9C / 255, green: 0x74 / 255, blue: 0x57 / 255),
            Color(red: 0xB8 / 255, green: 0x95 / 255, blue: 0x6F / 255),
            Color(red: 0xA9 / 255, green: 0x83 / 255, blue: 0x5F / 255),
        ],
        center: .center,
        startRadius: 0,
        endRadius: 15
    )

    var body: some View {
        Group {
            if let flattenedAssetName {
                Image(flattenedAssetName)
                    .resizable()
                    .scaledToFit()
                    .frame(width: diameter, height: diameter)
            } else {
                legacyLockScreenIllustration
            }
        }
        .accessibilityHidden(true)
    }

    // Expanded(52)·Compact(26)는 조각 좌표 계산이 필요 없는 v5 합성 에셋을 그대로 쓴다.
    // 픽업 완료는 v5 시안에도 없는 단계라(확인 중·만드는 중·픽업 대기 3개뿐), 기존과 같은
    // 이유로 픽업 대기와 같은 그림을 재사용한다.
    private var flattenedAssetName: String? {
        switch diameter {
        case 52: expandedAssetName
        case 26: compactAssetName
        default: nil
        }
    }

    private var expandedAssetName: String {
        switch phase {
        case .confirming: "LiveOrderExpandedOrder"
        case .making: "LiveOrderExpandedMaking"
        case .waitingPickup, .pickedUp: "LiveOrderExpandedReady"
        }
    }

    private var compactAssetName: String {
        switch phase {
        case .confirming: "LiveOrderCompactOrder"
        case .making: "LiveOrderCompactMaking"
        case .waitingPickup, .pickedUp: "LiveOrderCompactReady"
        }
    }

    // v5 에셋 시트에 없는 Lock Screen(60pt) 전용 — 기존 조각 조립 방식 그대로 유지.
    private var legacyLockScreenIllustration: some View {
        ZStack(alignment: .topLeading) {
            switch phase {
            case .confirming:
                printer
            case .making:
                cup(image: "LiveOrderCupEmpty", x: 6.61, y: 16.49, width: 46.875, height: 41.871)
                coffeeSurface
                item(image: "LiveOrderDrop", x: 22.58, y: 4.05, width: 9.74, height: 14.167)
            case .waitingPickup:
                cup(image: "LiveOrderCupFull", x: 6.56, y: 16.76, width: 46.875, height: 41.484)
                item(image: "LiveOrderSteam1", x: 21.24, y: 0.11, width: 9.893, height: 14.913)
                item(image: "LiveOrderSteam2", x: 27.59, y: 8.09, width: 8.564, height: 9.155)
            case .pickedUp:
                cup(image: "LiveOrderCupFull", x: 6.56, y: 16.76, width: 46.875, height: 41.484)
            }
        }
        .frame(width: diameter, height: diameter)
        .clipped()
    }

    private var printer: some View {
        Group {
            item(image: "LiveOrderPrinterBack", x: 11.24, y: 20.52, width: 41.292, height: 12.291)
            item(image: "LiveOrderPaper", x: 18.25, y: 6.18, width: 26.845, height: 25.444)
            item(image: "LiveOrderPrinterFront", x: 7.14, y: 28.06, width: 45.605, height: 30.188)
        }
    }

    // 컵 안쪽에 비친 커피 표면 — Figma 원본은 PNG 마스크 애니메이션이지만, 실제로는 타원
    // 하나(32c41.svg)를 커피색 그라데이션으로 채운 것뿐이라 네이티브 Shape로 그대로 옮겼다.
    private var coffeeSurface: some View {
        Ellipse()
            .fill(Self.coffeeGradient)
            .frame(width: 29.6173 * scale, height: 13.4807 * scale)
            .rotationEffect(.degrees(5.8))
            .frame(width: 31.967 * scale, height: 17.727 * scale)
            .offset(x: (6.61 + 3.62) * scale, y: (16.49 + 0.43) * scale)
    }

    private func cup(image: String, x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat) -> some View {
        item(image: image, x: x, y: y, width: width, height: height)
    }

    private func item(image: String, x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat) -> some View {
        Image(image)
            .resizable()
            .scaledToFit()
            .frame(width: width * scale, height: height * scale)
            .offset(x: x * scale, y: y * scale)
    }
}

#Preview {
    HStack(spacing: 16) {
        LiveOrderIllustrationView(phase: .confirming)
        LiveOrderIllustrationView(phase: .making)
        LiveOrderIllustrationView(phase: .waitingPickup)
        LiveOrderIllustrationView(phase: .pickedUp)
    }
    .padding()
    .background(Color.white)
}

#Preview("Compact (26pt)") {
    HStack(spacing: 16) {
        LiveOrderIllustrationView(phase: .confirming, diameter: 26)
        LiveOrderIllustrationView(phase: .making, diameter: 26)
        LiveOrderIllustrationView(phase: .waitingPickup, diameter: 26)
    }
    .padding()
    .background(Color.black)
}

#Preview("Expanded (52pt)") {
    HStack(spacing: 16) {
        LiveOrderIllustrationView(phase: .confirming, diameter: 52)
        LiveOrderIllustrationView(phase: .making, diameter: 52)
        LiveOrderIllustrationView(phase: .waitingPickup, diameter: 52)
    }
    .padding()
    .background(Color.black)
}
