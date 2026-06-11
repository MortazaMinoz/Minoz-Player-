import SwiftUI
import AVKit
import AVFoundation

struct VideoPlayerView: View {
    let url: URL
    let title: String
    @Environment(\.dismiss) var dismiss
    @StateObject private var playerVM = PlayerViewModel()

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 0) {
                // Nav bar
                HStack {
                    Button(action: { dismiss() }) {
                        HStack(spacing: 4) {
                            Image(systemName: "chevron.left")
                            Text("رجوع")
                        }
                        .foregroundColor(.blue)
                        .font(.system(size: 14))
                    }
                    Spacer()
                    Text(title)
                        .foregroundColor(.white)
                        .font(.system(size: 12, weight: .medium))
                        .lineLimit(1)
                        .frame(maxWidth: 160)
                    Spacer()
                    Menu {
                        Button("سرعة 0.5×") { playerVM.setRate(0.5) }
                        Button("سرعة 1×")   { playerVM.setRate(1.0) }
                        Button("سرعة 1.5×") { playerVM.setRate(1.5) }
                        Button("سرعة 2×")   { playerVM.setRate(2.0) }
                    } label: {
                        Image(systemName: "ellipsis")
                            .foregroundColor(.blue)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(Color(white: 0.07))

                // Streaming badge
                HStack(spacing: 6) {
                    Image(systemName: "antenna.radiowaves.left.and.right")
                        .foregroundColor(.green)
                        .font(.system(size: 11))
                    Text("بث WebDAV")
                        .foregroundColor(.green)
                        .font(.system(size: 11))
                    Spacer()
                    Text("المخزن: \(playerVM.bufferPercent)%")
                        .foregroundColor(.gray)
                        .font(.system(size: 10))
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 4)
                .background(Color(red: 0.04, green: 0.1, blue: 0.04))

                // Video with pinch/pan
                ZoomableVideoView(player: playerVM.player)
                    .frame(height: 220)

                // Progress
                VStack(spacing: 4) {
                    Slider(value: $playerVM.progress, in: 0...1,
                           onEditingChanged: { editing in
                        if !editing { playerVM.seek(to: playerVM.progress) }
                    })
                    .accentColor(.white)
                    .padding(.horizontal, 4)

                    HStack {
                        Text(playerVM.currentTimeFormatted)
                        Spacer()
                        Text(playerVM.durationFormatted)
                    }
                    .font(.system(size: 11))
                    .foregroundColor(.gray)
                    .padding(.horizontal, 4)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color(white: 0.07))

                // Controls
                HStack {
                    Button(action: { playerVM.skipBackward() }) {
                        Image(systemName: "gobackward.15")
                            .font(.system(size: 20))
                            .foregroundColor(.white)
                    }
                    Spacer()
                    Button(action: { playerVM.skipBackward(seconds: 1) }) {
                        Image(systemName: "backward.fill")
                            .font(.system(size: 20))
                            .foregroundColor(.white)
                    }
                    Spacer()
                    Button(action: { playerVM.togglePlayPause() }) {
                        Image(systemName: playerVM.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 30))
                            .foregroundColor(.white)
                    }
                    Spacer()
                    Button(action: { playerVM.skipForward(seconds: 1) }) {
                        Image(systemName: "forward.fill")
                            .font(.system(size: 20))
                            .foregroundColor(.white)
                    }
                    Spacer()
                    Button(action: { playerVM.skipForward() }) {
                        Image(systemName: "goforward.15")
                            .font(.system(size: 20))
                            .foregroundColor(.white)
                    }
                }
                .padding(.horizontal, 28)
                .padding(.vertical, 12)
                .background(Color(white: 0.07))

                Spacer()
            }
        }
        .navigationBarHidden(true)
        .onAppear { playerVM.load(url: url) }
        .onDisappear { playerVM.player.pause() }
    }
}

// MARK: - Zoomable Video Container
struct ZoomableVideoView: UIViewRepresentable {
    let player: AVPlayer

    func makeUIView(context: Context) -> ZoomablePlayerUIView {
        ZoomablePlayerUIView(player: player)
    }

    func updateUIView(_ uiView: ZoomablePlayerUIView, context: Context) {
        uiView.updatePlayer(player)
    }
}

class ZoomablePlayerUIView: UIView {
    private var playerLayer: AVPlayerLayer!
    private var scale: CGFloat = 1.0
    private var translation: CGPoint = .zero
    private var lastScale: CGFloat = 1.0
    private var lastTranslation: CGPoint = .zero
    private var zoomLabel: UILabel!

    init(player: AVPlayer) {
        super.init(frame: .zero)
        backgroundColor = .black
        clipsToBounds = true
        setupPlayer(player)
        setupGestures()
        setupZoomLabel()
    }

    required init?(coder: NSCoder) { fatalError() }

    private func setupPlayer(_ player: AVPlayer) {
        playerLayer = AVPlayerLayer(player: player)
        playerLayer.videoGravity = .resizeAspect
        layer.addSublayer(playerLayer)
    }

    func updatePlayer(_ player: AVPlayer) {
        playerLayer.player = player
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        playerLayer.frame = bounds
        applyTransform()
    }

    private func setupZoomLabel() {
        zoomLabel = UILabel()
        zoomLabel.textColor = .white
        zoomLabel.font = .boldSystemFont(ofSize: 13)
        zoomLabel.backgroundColor = UIColor.black.withAlphaComponent(0.6)
        zoomLabel.layer.cornerRadius = 8
        zoomLabel.clipsToBounds = true
        zoomLabel.textAlignment = .center
        zoomLabel.alpha = 0
        addSubview(zoomLabel)
    }

    private func setupGestures() {
        let pinch = UIPinchGestureRecognizer(target: self, action: #selector(handlePinch))
        let pan   = UIPanGestureRecognizer(target: self, action: #selector(handlePan))
        pan.minimumNumberOfTouches = 1
        pan.maximumNumberOfTouches = 1
        pinch.delegate = self
        pan.delegate   = self
        addGestureRecognizer(pinch)
        addGestureRecognizer(pan)
    }

    @objc private func handlePinch(_ g: UIPinchGestureRecognizer) {
        switch g.state {
        case .began:
            lastScale = scale
        case .changed:
            scale = max(1.0, min(6.0, lastScale * g.scale))
            applyTransform()
            showZoomLabel()
        case .ended, .cancelled:
            if scale < 1.05 { resetToFit(animated: true) }
        default: break
        }
    }

    @objc private func handlePan(_ g: UIPanGestureRecognizer) {
        guard scale > 1.05 else { return }
        switch g.state {
        case .began:
            lastTranslation = translation
        case .changed:
            let delta = g.translation(in: self)
            let newX = lastTranslation.x + delta.x
            let newY = lastTranslation.y + delta.y
            let maxX = (bounds.width  * (scale - 1)) / 2
            let maxY = (bounds.height * (scale - 1)) / 2
            translation = CGPoint(
                x: max(-maxX, min(maxX, newX)),
                y: max(-maxY, min(maxY, newY))
            )
            applyTransform()
        default: break
        }
    }

    private func applyTransform() {
        let t = CGAffineTransform(scaleX: scale, y: scale)
            .translatedBy(x: translation.x / scale, y: translation.y / scale)
        playerLayer.setAffineTransform(t)
        let labelText = String(format: " %.1f× ", scale)
        zoomLabel.text = labelText
        zoomLabel.sizeToFit()
        zoomLabel.frame = CGRect(x: bounds.width - 60, y: 8, width: 52, height: 24)
    }

    private func resetToFit(animated: Bool) {
        let duration = animated ? 0.3 : 0.0
        UIView.animate(withDuration: duration) {
            self.scale = 1.0
            self.translation = .zero
            self.applyTransform()
        }
    }

    private func showZoomLabel() {
        UIView.animate(withDuration: 0.1) { self.zoomLabel.alpha = 1 }
        NSObject.cancelPreviousPerformRequests(withTarget: self, selector: #selector(hideZoomLabel), object: nil)
        perform(#selector(hideZoomLabel), with: nil, afterDelay: 1.5)
    }

    @objc private func hideZoomLabel() {
        UIView.animate(withDuration: 0.3) { self.zoomLabel.alpha = 0 }
    }
}

extension ZoomablePlayerUIView: UIGestureRecognizerDelegate {
    func gestureRecognizer(_ g: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
}

// MARK: - Player ViewModel
class PlayerViewModel: ObservableObject {
    let player = AVPlayer()
    @Published var isPlaying = false
    @Published var progress: Double = 0
    @Published var currentTimeFormatted = "00:00"
    @Published var durationFormatted    = "00:00"
    @Published var bufferPercent = 0
    private var timeObserver: Any?
    private var bufferObserver: NSKeyValueObservation?

    func load(url: URL) {
        let item = AVPlayerItem(url: url)
        player.replaceCurrentItem(with: item)
        player.play()
        isPlaying = true
        observeTime()
        observeBuffer(item: item)
    }

    func togglePlayPause() {
        if isPlaying { player.pause() } else { player.play() }
        isPlaying.toggle()
    }

    func setRate(_ rate: Float) { player.rate = rate }

    func skipForward(seconds: Double = 15) {
        let t = CMTimeGetSeconds(player.currentTime()) + seconds
        player.seek(to: CMTime(seconds: t, preferredTimescale: 600))
    }

    func skipBackward(seconds: Double = 15) {
        let t = max(0, CMTimeGetSeconds(player.currentTime()) - seconds)
        player.seek(to: CMTime(seconds: t, preferredTimescale: 600))
    }

    func seek(to fraction: Double) {
        guard let duration = player.currentItem?.duration else { return }
        let t = CMTimeGetSeconds(duration) * fraction
        player.seek(to: CMTime(seconds: t, preferredTimescale: 600))
    }

    private func observeTime() {
        timeObserver = player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.5, preferredTimescale: 600),
            queue: .main
        ) { [weak self] time in
            guard let self, let item = self.player.currentItem else { return }
            let current  = CMTimeGetSeconds(time)
            let duration = CMTimeGetSeconds(item.duration)
            if duration > 0 {
                self.progress = current / duration
                self.currentTimeFormatted = self.format(seconds: current)
                self.durationFormatted    = self.format(seconds: duration)
            }
        }
    }

    private func observeBuffer(item: AVPlayerItem) {
        bufferObserver = item.observe(\.loadedTimeRanges, options: [.new]) { [weak self] item, _ in
            guard let self else { return }
            let duration = CMTimeGetSeconds(item.duration)
            if duration > 0,
               let range = item.loadedTimeRanges.first {
                let loaded = CMTimeGetSeconds(range.timeRangeValue.duration)
                DispatchQueue.main.async {
                    self.bufferPercent = Int(min(100, (loaded / duration) * 100))
                }
            }
        }
    }

    private func format(seconds: Double) -> String {
        guard seconds.isFinite else { return "00:00" }
        let s = Int(seconds)
        let h = s / 3600, m = (s % 3600) / 60, sec = s % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, sec)
                     : String(format: "%02d:%02d", m, sec)
    }
}
