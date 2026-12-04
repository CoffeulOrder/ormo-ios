import SwiftUI

// 실시간 주문 현황 일러스트. 디자인 상자는 72×72지만, 커피 방울·김이 상자 위로 살짝
// 넘치도록 그려져 있어 뷰 자체는 사방 12pt 더 큰 96×96으로 받아 가운데 맞춘다.
//
// 2026-12-05: 프레임 시퀀스(FrameSequenceIconView)에서 디자이너가 새로 준 투명 배경 MOV로
// 교체했다(LoopingAlphaVideoView). Lottie가 보였던 레이어 경계 틈 문제와 무관하게, 위젯이
// 아닌 메인 앱 안에서는 영상 재생이 자유로워 더 매끄러운 원본 그대로를 쓸 수 있다.
struct LiveOrderIllustrationView: View {
    let stage: OrderStage

    private var videoName: String {
        switch stage {
        case .confirming: "receipt"
        case .making: "coffeeFill"
        case .readyForPickup: "coffeeSplash"
        }
    }

    var body: some View {
        LoopingAlphaVideoView(videoName: videoName)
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
