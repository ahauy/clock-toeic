import AVFoundation
import SwiftUI

extension AlarmTone {
    var title: String {
        switch self {
        case .system: "Mặc định của iPhone"
        case .dawn: "Bình minh"
        case .bells: "Tiếng chuông"
        case .pulse: "Nhịp đập"
        }
    }
}

struct AlarmTonePicker: View {
    @Binding var selection: AlarmTone
    @Environment(\.scenePhase) private var scenePhase
    @State private var preview = TonePreview()

    var body: some View {
        List {
            Section {
                ForEach(AlarmTone.allCases, id: \.self) { tone in
                    HStack {
                        Button {
                            preview.stop()
                            selection = tone
                        } label: {
                            HStack {
                                Image(systemName: "checkmark")
                                    .opacity(tone == selection ? 1 : 0)
                                    .accessibilityHidden(true)
                                Text(tone.title)
                            }
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .contentShape(.rect)
                        }
                        .accessibilityAddTraits(tone == selection ? .isSelected : [])
                        .accessibilityIdentifier("tone-\(tone.rawValue)")

                        if tone != .system {
                            let playing = preview.playing == tone
                            Button {
                                if playing { preview.stop() }
                                else { preview.play(tone) }
                            } label: {
                                Image(systemName: playing ? "stop.fill" : "play.fill")
                                    .frame(width: 44, height: 44)
                            }
                            .accessibilityLabel(playing ? "Dừng nghe thử" : "Nghe thử \(tone.title)")
                        }
                    }
                    .buttonStyle(.borderless)
                }
            } footer: {
                Text("Âm đã chọn dùng cho báo thức, nhắc lại và khi hết giờ làm bài.")
            }
            if let error = preview.error {
                Text(error)
            }
        }
        .navigationTitle("Nhạc chuông")
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear { preview.stop() }
        .onChange(of: scenePhase) { if scenePhase != .active { preview.stop() } }
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)) { _ in
            preview.stop()
        }
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.routeChangeNotification)) { note in
            if note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue {
                preview.stop()
            }
        }
    }
}

@MainActor @Observable
private final class TonePreview: NSObject, AVAudioPlayerDelegate {
    private var player: AVAudioPlayer?
    private(set) var playing: AlarmTone?
    private(set) var error: String?

    func play(_ tone: AlarmTone) {
        stop()
        do {
            guard let url = tone.audioURL else { throw CocoaError(.fileNoSuchFile) }
            let audio = try AVAudioPlayer(contentsOf: url)
            audio.delegate = self
            player = audio
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: .mixWithOthers)
            try session.setActive(true)
            guard audio.play() else { throw CocoaError(.fileReadUnknown) }
            playing = tone
        } catch {
            stop()
            self.error = "Không nghe thử được. Hãy thử lại hoặc chọn âm khác."
        }
    }

    func stop() {
        error = nil
        guard let player else { return }
        player.stop()
        self.player = nil
        playing = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        let id = ObjectIdentifier(player)
        Task { @MainActor [weak self] in
            guard let self, let active = self.player, ObjectIdentifier(active) == id else { return }
            self.stop()
        }
    }
}
