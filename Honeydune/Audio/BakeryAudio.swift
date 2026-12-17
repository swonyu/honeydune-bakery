import AVFAudio
import Foundation

@MainActor
final class BakeryAudio {
    nonisolated enum Score: String, CaseIterable, Sendable {
        case morning = "honey-morning"
        case evening = "honey-evening"
        case market = "rush-market"
        case lanterns = "rush-lanterns"
    }

    nonisolated enum Cue: String, CaseIterable, Sendable {
        case tap, bake, perfect, ready, serve, buy, reward, visit, flip, crown
        case dash = "whisk", pickup, caught = "catch", chop, sizzle
        case order = "print", hurry, end, chain, trio

        var file: String {
            switch self {
            case .tap, .bake, .perfect, .ready, .serve, .buy, .reward, .visit, .flip, .crown:
                return "honey-" + rawValue
            default: return "rush-" + rawValue
            }
        }

        fileprivate var volume: Float {
            switch self {
            case .tap: 0.32
            case .flip: 0.38
            case .visit, .ready: 0.46
            case .bake, .serve, .buy: 0.53
            case .perfect, .reward, .crown: 0.59
            case .dash, .chop, .order: 0.32
            case .pickup, .caught, .sizzle: 0.51
            case .end, .chain, .trio, .hurry: 0.55
            }
        }

        fileprivate var polyphony: Int {
            switch self {
            case .tap, .serve: 3
            case .bake, .perfect, .ready, .buy, .visit, .flip: 2
            case .reward, .crown, .end, .trio, .hurry: 1
            case .dash, .chop, .order, .pickup, .caught, .sizzle, .chain: 2
            }
        }
    }

    private let desk = BakerySoundDesk()

    func configure(music: Bool, effects: Bool, active: Bool, theme: BakeryAudio.Score) {
        desk.configure(music: music, effects: effects, active: active, theme: theme)
    }

    func play(_ cue: Cue) {
        desk.play(cue)
    }

    deinit {
        desk.shutdown()
    }
}

// Queue confinement keeps file opening, AVAudioPlayer preparation and audio session
// changes off the UI thread. Each request from the main actor arrives in order.
private nonisolated final class BakerySoundDesk: @unchecked Sendable {
    private typealias Cue = BakeryAudio.Cue
    private typealias Score = BakeryAudio.Score
    private let queue = DispatchQueue(label: "honeydune.bakery.audio", qos: .userInitiated)
    private let audioSession = AVAudioSession.sharedInstance()
    private var observers: [NSObjectProtocol] = []
    private var isActive = false
    private var musicEnabled = false
    private var effectsEnabled = false
    private var theme = Score.morning
    private var interrupted = false
    private var pausedBySystem = false
    private var sessionActive = false
    private var players: [Cue: [AVAudioPlayer]] = [:]
    private var missingCues: Set<Cue> = []
    private var score: AVAudioPlayer?
    private var currentTheme: Score?
    private var fadingScore: AVAudioPlayer?
    private var trackOffsets: [Score: TimeInterval] = [:]
    private let musicVolume: Float = 0.59

    init() {
        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: AVAudioSession.interruptionNotification,
                                            object: audioSession, queue: nil) { [weak self] note in
            guard let raw = (note.userInfo?[AVAudioSessionInterruptionTypeKey] as? NSNumber)?.uintValue,
                  let type = AVAudioSession.InterruptionType(rawValue: raw) else { return }
            let flags = (note.userInfo?[AVAudioSessionInterruptionOptionKey] as? NSNumber)?.uintValue ?? 0
            let resume = AVAudioSession.InterruptionOptions(rawValue: flags).contains(.shouldResume)
            self?.enqueueInterruption(began: type == .began, resume: resume)
        })
        observers.append(center.addObserver(forName: AVAudioSession.routeChangeNotification,
                                            object: audioSession, queue: nil) { [weak self] note in
            let raw = (note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? NSNumber)?.uintValue
            if raw == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue {
                self?.enqueueRoutePause()
            }
        })
        observers.append(center.addObserver(forName: AVAudioSession.mediaServicesWereResetNotification,
                                            object: audioSession, queue: nil) { [weak self] _ in
            self?.enqueueReset()
        })
    }

    func configure(music: Bool, effects: Bool, active: Bool, theme: BakeryAudio.Score) {
        queue.async { [self] in
            let userReenabled = (!musicEnabled && music) || (!effectsEnabled && effects)
            let returningToForeground = !isActive && active
            if returningToForeground {
                // A suspended app may miss the ending interruption notification.
                interrupted = false
            }
            if returningToForeground || userReenabled { pausedBySystem = false }
            let newlyEnabledEffects = effects && active && (!effectsEnabled || !isActive)
            musicEnabled = music
            effectsEnabled = effects
            isActive = active
            self.theme = theme
            if !effects { stopCues() }
            reconcile(warmEffects: newlyEnabledEffects)
        }
    }

    func play(_ cue: BakeryAudio.Cue) {
        queue.async { [self] in
            guard isActive, effectsEnabled, !interrupted, !pausedBySystem else { return }
            if !sessionActive { reconcile(warmEffects: true) }
            guard sessionActive else { return }
            prepare(cue)
            guard var pool = players[cue], !pool.isEmpty else { return }
            let oldest = pool.firstIndex(where: { !$0.isPlaying }) ?? 0
            let voice = pool.remove(at: oldest)
            pool.append(voice)
            players[cue] = pool
            if voice.isPlaying { voice.stop() }
            voice.currentTime = 0
            voice.play()
        }
    }

    func shutdown() {
        queue.async { [self] in
            observers.forEach(NotificationCenter.default.removeObserver)
            observers.removeAll()
            isActive = false
            suspend()
        }
    }

    private func enqueueInterruption(began: Bool, resume: Bool) {
        queue.async { [self] in
            interrupted = began
            if began {
                pauseScore()
                stopCues()
                // iOS deactivates the session before announcing the interruption.
                sessionActive = false
            } else {
                if !resume { pausedBySystem = true }
                reconcile(warmEffects: true)
            }
        }
    }

    private func enqueueRoutePause() {
        queue.async { [self] in
            pausedBySystem = true
            suspend()
        }
    }

    private func enqueueReset() {
        queue.async { [self] in
            if let score, let currentTheme { trackOffsets[currentTheme] = score.currentTime }
            score = nil
            fadingScore = nil
            currentTheme = nil
            players.removeAll()
            missingCues.removeAll()
            interrupted = false
            sessionActive = false
            reconcile(warmEffects: true)
        }
    }

    private func reconcile(warmEffects: Bool) {
        guard isActive, !interrupted, !pausedBySystem, musicEnabled || effectsEnabled else {
            suspend()
            return
        }
        if !sessionActive {
            do {
                // Ambient follows Silent Mode, supports other apps' music and yields on lock.
                try audioSession.setCategory(.ambient, mode: .default)
                try audioSession.setActive(true)
                sessionActive = true
            } catch { return }
        }
        if musicEnabled {
            updateScore()
        } else {
            pauseScore()
        }
        if effectsEnabled && warmEffects { warmNextCue(index: 0) }
    }

    // Queue one preparation at a time so taps and lifecycle requests can get through.
    private func warmNextCue(index: Int) {
        let cues = Cue.allCases
        guard index < cues.count else { return }
        queue.async { [weak self] in
            guard let self, self.sessionActive, self.effectsEnabled, self.isActive else { return }
            self.prepare(cues[index])
            self.warmNextCue(index: index + 1)
        }
    }

    private func prepare(_ cue: Cue) {
        guard players[cue] == nil, !missingCues.contains(cue) else { return }
        guard let url = Bundle.main.url(forResource: cue.file, withExtension: "caf") else {
            missingCues.insert(cue)
            return
        }
        var pool: [AVAudioPlayer] = []
        for _ in 0..<cue.polyphony {
            guard let player = try? AVAudioPlayer(contentsOf: url), player.prepareToPlay() else { break }
            player.volume = cue.volume
            pool.append(player)
        }
        if !pool.isEmpty { players[cue] = pool }
    }

    private func updateScore() {
        if let score, currentTheme == theme {
            if !score.isPlaying {
                score.volume = 0
                if score.play() { score.setVolume(musicVolume, fadeDuration: 0.42) }
            }
            return
        }
        let name = theme.rawValue
        guard let url = Bundle.main.url(forResource: name, withExtension: "m4a"),
              let next = try? AVAudioPlayer(contentsOf: url), next.prepareToPlay() else {
            pauseScore()
            return
        }
        next.numberOfLoops = -1
        next.currentTime = trackOffsets[theme] ?? 0
        next.volume = 0
        guard next.play() else { pauseScore(); return }
        fadingScore?.stop()
        fadingScore = nil
        if let previous = score, let previousTheme = currentTheme {
            trackOffsets[previousTheme] = previous.currentTime
            if previous.isPlaying {
                fadingScore = previous
                previous.setVolume(0, fadeDuration: 0.47)
                queue.asyncAfter(deadline: .now() + 0.50) { [weak self, weak previous] in
                    guard let self, let previous, self.fadingScore === previous else { return }
                    previous.stop()
                    self.fadingScore = nil
                }
            }
        }
        score = next
        currentTheme = theme
        next.setVolume(musicVolume, fadeDuration: 0.54)
    }

    private func pauseScore() {
        score?.pause()
        fadingScore?.stop()
        fadingScore = nil
    }

    private func stopCues() {
        for pool in players.values {
            for voice in pool where voice.isPlaying {
                voice.stop()
                voice.currentTime = 0
            }
        }
    }

    private func suspend() {
        pauseScore()
        stopCues()
        if sessionActive {
            try? audioSession.setActive(false)
            sessionActive = false
        }
    }
}
