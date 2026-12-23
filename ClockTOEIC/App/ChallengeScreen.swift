import SwiftUI
import AVFoundation

struct ChallengeScreen: View {
    let store: WakeStore
    let id: UUID
    @Environment(\.scenePhase) private var phase
    @State private var cancel = false
    @State private var feedback: Feedback?
    @State private var player: AVAudioPlayer?
    @State private var playing = false
    @State private var playbackError: String?

    private struct Feedback {
        let correct: Bool
        let answer: String
        let detail: String?
    }

    var body: some View {
        NavigationStack {
            if let item = store.lookup(id) {
                VStack(spacing: 0) {
                    if item.phase == .completed {
                        result(item, done: true)
                    } else if item.phase == .overtime {
                        result(item, done: false)
                    } else if let question = item.current {
                        header(item)
                        if let feedback {
                            review(feedback)
                        } else {
                            ScrollView {
                                VStack(alignment: .leading, spacing: 16) {
                                    stimulus(question)
                                    ForEach(question.question.choices.indices, id: \.self) { i in
                                        choice(i, question: question.question, turn: item.turn)
                                    }
                                }
                                .padding(20)
                            }.id(item.turn)
                        }
                    }
                }
                .background(Color(uiColor: .systemGroupedBackground))
                .navigationTitle(store.demo?.id == id ? "Làm thử" : "Thử thách")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    if item.phase != .completed {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Thoát", systemImage: "xmark") { cancel = true }
                                .accessibilityIdentifier("exitQuiz")
                        }
                    }
                }
                .confirmationDialog("Hủy phiên và dừng các lượt nhắc?", isPresented: $cancel, titleVisibility: .visible) {
                    Button("Hủy phiên", role: .destructive) { store.finish(id) }
                }
                .task(id: item.deadline) {
                    guard let end = item.deadline else { return }
                    while !Task.isCancelled && Date() < end {
                        do { try await Task.sleep(for: .seconds(min(1, max(0, end.timeIntervalSinceNow)))) }
                        catch { return }
                    }
                    if !Task.isCancelled { store.expire(id) }
                }
                .onChange(of: item.phase) {
                    if item.phase != .solving { pause() }
                    if item.phase == .overtime { feedback = nil }
                }
            }
        }
        .onChange(of: phase) { if phase != .active { pause() } }
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)) { _ in pause() }
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.routeChangeNotification)) { change in
            if change.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue { pause() }
        }
        .onDisappear {
            pause()
            if player != nil { try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) }
        }
    }

    private func header(_ item: WakeSession) -> some View {
        VStack(spacing: 14) {
            HStack {
                Text("Đã đúng \(item.score)/\(item.count)").font(.headline)
                Spacer()
                if let end = item.deadline {
                    Text(timerInterval: min(Date(), end)...end, countsDown: true)
                        .monospacedDigit().font(.headline)
                        .frame(width: 100, alignment: .trailing).multilineTextAlignment(.trailing)
                }
            }
            ProgressView(value: Double(item.score), total: Double(item.count))
        }.padding(20)
    }

    @ViewBuilder private func stimulus(_ drawn: DrawnQuestion) -> some View {
        let group = drawn.group
        Text("PART \(group.part)").font(.caption.bold()).tracking(1.5).foregroundStyle(.tint)
        ForEach(group.images ?? [], id: \.self) { path in
            if let image = UIImage(contentsOfFile: store.library.mediaURL(for: drawn, path: path).path) {
                Image(uiImage: image).resizable().scaledToFit().accessibilityLabel("Hình minh họa câu hỏi")
            } else { Text("Không đọc được ảnh \(path)").foregroundStyle(.red) }
        }
        if let path = group.audio {
            Button(playing ? "Tạm dừng" : "Nghe câu hỏi", systemImage: playing ? "pause.fill" : "play.fill") {
                play(store.library.mediaURL(for: drawn, path: path))
            }.buttonStyle(.bordered)
            if let playbackError { Text(playbackError).foregroundStyle(.red) }
        }
        ForEach(Array((group.passages ?? []).enumerated()), id: \.offset) { _, text in
            Text(text).lineSpacing(5).padding().background(.background, in: .rect(cornerRadius: 18))
        }
        if let prompt = drawn.question.prompt { Text(prompt).font(.title3.weight(.semibold)).lineSpacing(5) }
    }

    private func choice(_ i: Int, question: BankQuestion, turn: Int) -> some View {
        let letter = ["A","B","C","D"][i]
        return Button {
            pause()
            playbackError = nil
            store.answer(i, id: id, turn: turn)
            if store.lookup(id)?.turn == turn + 1 {
                feedback = Feedback(correct: i == question.answer, answer: question.choices[question.answer],
                                    detail: question.explanationVi)
            }
        } label: {
            HStack(spacing: 14) {
                Text(letter).font(.headline).foregroundStyle(.tint)
                    .frame(width: 36, height: 36).background(.teal.opacity(0.12), in: .circle)
                if question.choices[i] != letter {
                    Text(question.choices[i]).font(.body.weight(.medium)).multilineTextAlignment(.leading)
                }
                Spacer()
            }.padding(14).frame(maxWidth: .infinity)
                .background(.background, in: .rect(cornerRadius: 18))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("choice\(i)")
    }

    private func review(_ result: Feedback) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Label(result.correct ? "Chính xác" : "Thử lại ở cuối bài", systemImage: result.correct ? "checkmark.circle.fill" : "arrow.clockwise.circle.fill")
                    .font(.title2.bold()).foregroundStyle(result.correct ? Color.brand : .orange)
                Text(result.answer).font(.title.bold())
                if let detail = result.detail { Text(detail).lineSpacing(5) }
                Button("Tiếp tục") { feedback = nil }
                    .buttonStyle(.borderedProminent).controlSize(.large).accessibilityIdentifier("continueQuiz")
            }.frame(maxWidth: .infinity, alignment: .leading).padding(24)
        }
    }

    private func result(_ item: WakeSession, done: Bool) -> some View {
        ScrollView {
            VStack(spacing: 22) {
                Image(systemName: done ? "sun.max.fill" : "timer")
                    .font(.system(size: 62)).foregroundStyle(.orange).padding(.top, 50)
                Text(done ? "Hoàn thành!" : "Đã hết giờ").font(.largeTitle.bold())
                Text("Đã đúng \(item.score)/\(item.count) câu").font(.title3)
                if done, let feedback, let detail = feedback.detail { Text(detail) }
                Button(done ? "Xong" : "Thêm \(item.seconds) giây") {
                    if done { store.finish(id) }
                    else { Task { await store.extend(id) } }
                }.buttonStyle(.borderedProminent).controlSize(.large)
            }.frame(maxWidth: .infinity).padding(20)
        }
    }

    private func pause() {
        player?.pause()
        playing = false
    }

    private func play(_ url: URL) {
        if playing { pause(); return }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .spokenAudio)
            try session.setActive(true)
            if player?.url != url { player = try AVAudioPlayer(contentsOf: url) }
            guard let player, player.play() else { throw CocoaError(.fileReadCorruptFile) }
            playing = true
            playbackError = nil
            Task { @MainActor in
                while self.player === player && player.isPlaying {
                    try? await Task.sleep(for: .milliseconds(200))
                }
                if self.player === player { playing = false }
            }
        } catch { playbackError = "Không phát được \(url.lastPathComponent). " + error.localizedDescription }
    }
}
