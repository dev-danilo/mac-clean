import AppKit

enum SoundEffect {
    case click
    case completion

    private var name: NSSound.Name {
        switch self {
        case .click: "Tink"
        case .completion: "Glass"
        }
    }

    func play() {
        guard UserDefaults.standard.bool(forKey: PreferenceKey.soundsEnabled) else { return }
        NSSound(named: name)?.play()
    }
}
