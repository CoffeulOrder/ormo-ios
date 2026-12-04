import SwiftUI
import UIKit

// Lottie(lottie-ios)가 이 아이콘들에서만 레이어 경계에 원인 모를 미세한 틈("갈라짐")을
// 보여서(직접 PIL 합성·실제 Python lottie+cairo 렌더러로는 재현이 안 됨 — lottie-iOS 자체의
// 서브픽셀 합성 문제로 추정) 2026-12-04에 프레임 시퀀스 방식으로 바꿨다. 매 프레임이 미리
// 납작하게 렌더링된 PNG 한 장이라 레이어 합성 버그 자체가 날 수 없다 — 가장 단순하고 확실한
// 방법. 원본 Lottie json(ormo-icon-*)의 2초 애니메이션을 40프레임(20fps, 평균 샘플링)으로
// 미리 렌더링해 `Resources/LiveOrderFrames/`에 넣어뒀다("<prefix>_00.png" ~ "_39.png").
//
// 벽시계 절대 시각 기준으로 진행률을 계산해서 반복 재생한다(메모리 카운터가 아니라서 화면이
// 꺼졌다 켜져도 그 사이 지난 시간만큼 자연스럽게 이어진다).
struct FrameSequenceIconView: View {
    let framePrefix: String

    private static let frameCount = 40
    private static let cycleDuration: TimeInterval = 2.0

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if reduceMotion {
                frameImage(index: Self.frameCount - 1)
            } else {
                TimelineView(.animation(minimumInterval: Self.cycleDuration / Double(Self.frameCount), paused: false)) { timeline in
                    frameImage(index: Self.currentIndex(at: timeline.date))
                }
            }
        }
    }

    private func frameImage(index: Int) -> some View {
        Image(uiImage: Self.cachedImage(framePrefix: framePrefix, index: index))
            .resizable()
    }

    private static func currentIndex(at date: Date) -> Int {
        let elapsed = date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: cycleDuration)
        return min(frameCount - 1, Int(elapsed / cycleDuration * Double(frameCount)))
    }

    private static var cache: [String: UIImage] = [:]

    private static func cachedImage(framePrefix: String, index: Int) -> UIImage {
        let key = "\(framePrefix)_\(String(format: "%02d", index))"
        if let cached = cache[key] {
            return cached
        }
        guard let url = Bundle.main.url(forResource: key, withExtension: "png"),
              let image = UIImage(contentsOfFile: url.path) else {
            return UIImage()
        }
        cache[key] = image
        return image
    }
}
