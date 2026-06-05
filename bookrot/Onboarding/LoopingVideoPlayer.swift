import SwiftUI
import AVFoundation
import UIKit

/// A silent, auto-playing, seamlessly looping video for onboarding heroes.
/// No transport controls; resumes when the app returns to the foreground and
/// pauses when removed from the hierarchy.
struct LoopingVideoPlayer: UIViewRepresentable {
    let resourceName: String
    var resourceExtension: String = "mp4"
    var videoGravity: AVLayerVideoGravity = .resizeAspectFill

    func makeUIView(context: Context) -> LoopingPlayerUIView {
        LoopingPlayerUIView(resourceName: resourceName,
                            resourceExtension: resourceExtension,
                            gravity: videoGravity)
    }

    func updateUIView(_ uiView: LoopingPlayerUIView, context: Context) {}

    static func dismantleUIView(_ uiView: LoopingPlayerUIView, coordinator: ()) {
        uiView.stop()
    }
}

final class LoopingPlayerUIView: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }
    private var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }

    private var player: AVQueuePlayer?
    private var looper: AVPlayerLooper?

    init(resourceName: String, resourceExtension: String, gravity: AVLayerVideoGravity) {
        super.init(frame: .zero)
        backgroundColor = .clear

        guard let url = Bundle.main.url(forResource: resourceName, withExtension: resourceExtension) else {
            return
        }
        let item = AVPlayerItem(url: url)
        let queue = AVQueuePlayer(playerItem: item)
        queue.isMuted = true
        queue.preventsDisplaySleepDuringVideoPlayback = false

        looper = AVPlayerLooper(player: queue, templateItem: item)
        playerLayer.player = queue
        playerLayer.videoGravity = gravity
        player = queue
        queue.play()

        NotificationCenter.default.addObserver(
            self, selector: #selector(resume),
            name: UIApplication.didBecomeActiveNotification, object: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    @objc private func resume() { player?.play() }

    func stop() {
        player?.pause()
        NotificationCenter.default.removeObserver(self)
    }
}
