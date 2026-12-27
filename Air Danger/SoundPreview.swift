import AVFoundation

final class SoundPreview {
    private var player: AVAudioPlayer?
    private var completion: Task<Void, Never>?

    func play(_ file: String) {
        stop()
        guard let url = Bundle.main.url(forResource: file, withExtension: nil),
              let player = try? AVAudioPlayer(contentsOf: url) else { return }
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, options: [.duckOthers])
        try? session.setActive(true)
        self.player = player
        guard player.play() else {
            stop()
            return
        }
        completion = Task { [weak self] in
            try? await Task.sleep(for: .seconds(player.duration))
            guard !Task.isCancelled else { return }
            self?.stop()
        }
    }

    func stop() {
        completion?.cancel()
        completion = nil
        guard let player else { return }
        player.stop()
        self.player = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}
