import AVFoundation
import Combine

@MainActor
final class AmbientPlayer: ObservableObject {
    @Published var volume: Float = 0.3 {
        didSet { player?.volume = volume }
    }
    @Published private(set) var isPlaying = false
    @Published private(set) var error: String?
    private var player: AVAudioPlayer?

    func play() {
        guard !isPlaying else { return }
        stop()
        error = nil
        do {
            guard let url = Bundle.main.url(forResource: "rain", withExtension: "caf", subdirectory: "Sounds") else {
                throw CocoaError(.fileNoSuchFile)
            }
            let next = try AVAudioPlayer(contentsOf: url)
            next.numberOfLoops = -1
            next.volume = volume
            guard next.play() else { throw CocoaError(.fileReadUnknown) }
            player = next
            isPlaying = true
        } catch {
            self.error = "声音暂不可用"
        }
    }

    func stop() {
        player?.stop()
        player = nil
        isPlaying = false
    }
}
