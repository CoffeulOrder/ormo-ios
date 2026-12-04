import AVFoundation
import SwiftUI

// 디자이너가 준 투명 배경 MOV(원본 ProRes4444를 AVAssetExportPresetHEVCHighestQualityWithAlpha로
// 변환해 `Resources/LiveOrderVideos/`에 넣어뒀다 — ffmpeg videotoolbox 인코딩은 AVFoundation이
// 디코딩을 거부해 화면에 아예 안 떴다)를 끊김 없이 계속 반복 재생한다. stage가 바뀌어 videoName이
// 달라지면 같은 UIView를 재사용하면서 플레이어만 새 영상으로 바꿔 끼운다.
struct LoopingAlphaVideoView: UIViewRepresentable {
    let videoName: String

    func makeUIView(context: Context) -> PlayerContainerView {
        let view = PlayerContainerView()
        view.configure(videoName: videoName)
        return view
    }

    func updateUIView(_ uiView: PlayerContainerView, context: Context) {
        uiView.configure(videoName: videoName)
    }

    final class PlayerContainerView: UIView {
        override static var layerClass: AnyClass { AVPlayerLayer.self }
        private var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
        private var looper: AVPlayerLooper?
        private var currentVideoName: String?

        override init(frame: CGRect) {
            super.init(frame: frame)
            isOpaque = false
            backgroundColor = .clear
            playerLayer.videoGravity = .resizeAspect
            playerLayer.backgroundColor = UIColor.clear.cgColor
        }

        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }

        // 항상 반복 재생만 한다 — 동작 줄이기 등 어떤 이유로도 멈추거나 마지막 프레임에
        // 정지해서는 안 된다는 요구사항이라, AVPlayerLooper 하나로 고정한다.
        func configure(videoName: String) {
            guard videoName != currentVideoName else { return }
            currentVideoName = videoName
            guard let url = Bundle.main.url(forResource: videoName, withExtension: "mov") else { return }

            let item = AVPlayerItem(asset: AVURLAsset(url: url))
            let player = AVQueuePlayer()
            player.isMuted = true
            playerLayer.player = player
            looper = AVPlayerLooper(player: player, templateItem: item)
            player.play()
        }
    }
}
