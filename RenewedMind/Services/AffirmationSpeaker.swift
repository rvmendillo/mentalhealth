import AVFoundation
import MediaPlayer
import RenewedMindKit

/// Reads an affirmation playlist aloud with the system voice. Keeps playing in the background
/// and responds to lock-screen and headphone controls.
@MainActor
final class AffirmationSpeaker: NSObject, ObservableObject {
    @Published private(set) var playlist: AffirmationPlaylist?
    @Published private(set) var index = 0
    @Published private(set) var isPlaying = false
    @Published var rate: Float = 0.45

    private let synthesizer = AVSpeechSynthesizer()
    private var currentUtterance: ObjectIdentifier?
    private var commandsRegistered = false

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    var currentItem: PlaylistItem? {
        guard let playlist, playlist.items.indices.contains(index) else { return nil }
        return playlist.items[index]
    }

    var progress: Double {
        guard let count = playlist?.items.count, count > 0 else { return 0 }
        return Double(index + 1) / Double(count)
    }

    func play(_ playlist: AffirmationPlaylist) {
        stopSpeaking()
        self.playlist = playlist
        index = 0
        startSession()
        speakCurrent()
    }

    func togglePause() {
        if isPlaying {
            pause()
        } else if synthesizer.isPaused {
            synthesizer.continueSpeaking()
            isPlaying = true
            updateNowPlaying()
        } else if playlist != nil {
            startSession()
            speakCurrent()
        }
    }

    func pause() {
        if synthesizer.isSpeaking { synthesizer.pauseSpeaking(at: .word) }
        isPlaying = false
        updateNowPlaying()
    }

    func next() { jump(to: index + 1) }

    func previous() { jump(to: index - 1) }

    func stop() {
        stopSpeaking()
        isPlaying = false
        playlist = nil
        index = 0
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func jump(to newIndex: Int) {
        guard let playlist, playlist.items.indices.contains(newIndex) else { return }
        stopSpeaking()
        index = newIndex
        speakCurrent()
    }

    private func stopSpeaking() {
        currentUtterance = nil
        if synthesizer.isSpeaking || synthesizer.isPaused { synthesizer.stopSpeaking(at: .immediate) }
    }

    private func speakCurrent() {
        guard let item = currentItem else { finish(); return }
        let utterance = AVSpeechUtterance(string: item.text)
        utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
        utterance.rate = rate
        utterance.pitchMultiplier = 0.95
        utterance.postUtteranceDelay = item.pauseAfter
        currentUtterance = ObjectIdentifier(utterance)
        isPlaying = true
        synthesizer.speak(utterance)
        updateNowPlaying()
    }

    fileprivate func utteranceFinished(_ finished: ObjectIdentifier) {
        guard finished == currentUtterance, isPlaying else { return }
        if let playlist, index + 1 < playlist.items.count {
            index += 1
            speakCurrent()
        } else {
            finish()
        }
    }

    private func finish() {
        isPlaying = false
        updateNowPlaying()
    }

    private func startSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio, options: [])
        try? session.setActive(true)
        registerRemoteCommands()
    }

    private func registerRemoteCommands() {
        guard !commandsRegistered else { return }
        commandsRegistered = true
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in if self?.isPlaying == false { self?.togglePause() } }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.pause() }
            return .success
        }
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.togglePause() }
            return .success
        }
        center.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.next() }
            return .success
        }
        center.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.previous() }
            return .success
        }
    }

    private func updateNowPlaying() {
        guard let playlist else { return }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = [
            MPMediaItemPropertyTitle: currentItem?.display ?? playlist.kind.title,
            MPMediaItemPropertyArtist: "Renewed Mind",
            MPMediaItemPropertyAlbumTitle: playlist.kind.title,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0,
        ]
    }
}

extension AffirmationSpeaker: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        Task { @MainActor in
            self.utteranceFinished(id)
        }
    }
}
