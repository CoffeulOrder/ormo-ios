import SwiftUI

// 2026-12-03: 디자이너가 Dynamic Island·Lock Screen용으로 상태별 완성 PNG 4장을 직접 줬다
// ("다이나믹 아일랜드 아이콘들은 모션이 없으니까") — 조각 조립·v5 합성 에셋·1회성 애니메이션을
// 전부 걷어내고 이 정지 이미지로 교체했다. 네 PNG 다 자체 해상도가 52pt 기준 @3x 이상이라
// Compact(26)·Expanded(52)·Lock Screen(52) 어디서나 같은 이미지 하나로 충분하다.
//
// 픽업 완료는 이번엔 전용 이미지가 따로 있다(예전엔 픽업 대기 그림을 재사용했었다).
struct LiveOrderIllustrationView: View {
    let phase: OrderActivityAttributes.ContentState.Phase
    let diameter: CGFloat

    var body: some View {
        Image(assetName)
            .resizable()
            .scaledToFit()
            .frame(width: diameter, height: diameter)
            .accessibilityHidden(true)
    }

    private var assetName: String {
        switch phase {
        case .confirming: "LiveOrderIconOrder"
        case .making: "LiveOrderIconMaking"
        case .waitingPickup: "LiveOrderIconReady"
        case .pickedUp: "LiveOrderIconPickedUp"
        }
    }
}

#Preview {
    HStack(spacing: 16) {
        LiveOrderIllustrationView(phase: .confirming, diameter: 52)
        LiveOrderIllustrationView(phase: .making, diameter: 52)
        LiveOrderIllustrationView(phase: .waitingPickup, diameter: 52)
        LiveOrderIllustrationView(phase: .pickedUp, diameter: 52)
    }
    .padding()
    .background(Color.white)
}

#Preview("Compact (26pt)") {
    HStack(spacing: 16) {
        LiveOrderIllustrationView(phase: .confirming, diameter: 26)
        LiveOrderIllustrationView(phase: .making, diameter: 26)
        LiveOrderIllustrationView(phase: .waitingPickup, diameter: 26)
        LiveOrderIllustrationView(phase: .pickedUp, diameter: 26)
    }
    .padding()
    .background(Color.black)
}
