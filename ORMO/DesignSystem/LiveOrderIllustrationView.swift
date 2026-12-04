import SwiftUI

// 실시간 주문 현황 일러스트. 디자인 상자는 72×72지만, 커피 방울·김이 상자 위로 살짝
// 넘치도록 그려져 있어 뷰 자체는 사방 12pt 더 큰 96×96으로 받아 가운데 맞춘다.
//
// 2026-12-04: Lottie에서 프레임 시퀀스(FrameSequenceIconView)로 교체했다 — Lottie가 이
// 아이콘들에서 원인 모를 레이어 경계 틈("갈라짐")을 보였는데, 직접 합성·실제 Python
// lottie+cairo 렌더러로는 재현이 안 돼서 lottie-iOS 자체의 문제로 보고 포기했다. 동작
// 줄이기 켜짐 처리(마지막 프레임에 정지)도 FrameSequenceIconView가 알아서 한다.
struct LiveOrderIllustrationView: View {
    let stage: OrderStage

    private var framePrefix: String {
        switch stage {
        case .confirming: "receipt"
        case .making: "coffeeFill"
        case .readyForPickup: "coffeeSplash"
        }
    }

    var body: some View {
        FrameSequenceIconView(framePrefix: framePrefix)
            .scaledToFit()
            .frame(width: 96, height: 96)
            // 꾸밈 요소라 스크린 리더에서는 숨긴다 — 상태는 옆 글자가 이미 알려준다.
            .accessibilityHidden(true)
    }
}

#Preview {
    HStack(spacing: Spacing.spacing24) {
        LiveOrderIllustrationView(stage: .confirming)
        LiveOrderIllustrationView(stage: .making)
        LiveOrderIllustrationView(stage: .readyForPickup)
    }
    .padding()
}
