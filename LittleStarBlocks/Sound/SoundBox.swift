import AVFoundation

@MainActor
final class SoundBox {
    enum Effect: String, CaseIterable {
        case lift
        case back
        case tick
        case cheer
        case bark
        case drive
        case roar
        case dance
        case quack
        case sway
        case fly
        case wave
    }

    static let melody = Array("CCGGAAGFFEEDDCGGFFEEDGGFFEEDCCGGAAGFFEEDDC").map { "note-\($0)" }

    private var players: [String: [AVAudioPlayer]] = [:]
    private(set) var played: [String] = []
    private var step = 0
    private let isSilent: Bool

    #if PROBE
        var volume: Float = 1 { didSet { for player in players.values.joined() { player.volume = volume } } }
    #endif

    init(isSilent: Bool = false) {
        self.isSilent = isSilent
        try? AVAudioSession.sharedInstance().setCategory(.playback, options: .mixWithOthers)
        for name in Set(Self.melody) { load(name, copies: 3) }
        for effect in Effect.allCases { load(effect.rawValue, copies: effect == .tick || effect == .lift ? 2 : 1) }
    }

    private func load(_ name: String, copies: Int) {
        guard let url = Bundle.main.url(forResource: name, withExtension: "m4a", subdirectory: "Sounds") else { return }
        players[name] = (0..<copies).compactMap { _ in
            let player = try? AVAudioPlayer(contentsOf: url)
            player?.prepareToPlay()
            return player
        }
    }

    func playNextNote() {
        play(Self.melody[step])
        step = (step + 1) % Self.melody.count
    }

    func play(_ effect: Effect) { play(effect.rawValue) }

    private func play(_ name: String) {
        played.append(name)
        if played.count > 100 { played.removeFirst(50) }
        guard !isSilent, let choices = players[name], let first = choices.first else { return }
        let player = choices.first { !$0.isPlaying } ?? first
        player.currentTime = 0
        player.play()
    }

    func stop() { for player in players.values.joined() { player.stop() } }
}
