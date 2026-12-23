import AVFoundation
import SwiftUI
import UIKit

struct ChallengeScreen: View {
    let store: WakeStore
    let id: UUID

    @Environment(\.scenePhase) private var phase
    @State private var cancel = false
    @State private var feedback: Feedback?
    @State private var player: AVAudioPlayer?
    @State private var playing = false
    @State private var playbackError: String?

    fileprivate struct Feedback {
        let correct: Bool
        let prompt: String?
        let answerLetter: String
        let answerText: String
        let detail: String?
    }

    private static let letters = ["A", "B", "C", "D"]

    var body: some View {
        NavigationStack {
            if let item = store.lookup(id) {
                VStack(spacing: 0) {
                    if item.phase == .completed {
                        ChallengeResultView(
                            item: item,
                            done: true,
                            lastExplanation: feedback?.detail,
                            onPrimaryAction: { store.finish(id) }
                        )
                    } else if item.phase == .overtime {
                        ChallengeResultView(
                            item: item,
                            done: false,
                            lastExplanation: nil,
                            onPrimaryAction: {
                                Task { await store.extend(id) }
                            }
                        )
                    } else if let drawn = item.current {
                        ChallengeTopStatusStrip(item: item)

                        if let feedback {
                            ChallengeFeedbackView(feedback: feedback) {
                                self.feedback = nil
                            }
                        } else {
                            ScrollView {
                                VStack(alignment: .leading, spacing: 24) {
                                    ChallengeStimulusSection(
                                        drawn: drawn,
                                        store: store,
                                        playing: playing,
                                        playbackError: playbackError,
                                        onToggleAudio: { path in
                                            play(store.library.mediaURL(for: drawn, path: path))
                                        }
                                    )

                                    VStack(spacing: 0) {
                                        ForEach(Array(drawn.question.choices.enumerated()), id: \.offset) { index, text in
                                            let letter = index < Self.letters.count ? Self.letters[index] : "\(index + 1)"
                                            ChallengeChoiceButton(
                                                index: index,
                                                letter: letter,
                                                text: text
                                            ) {
                                                submitChoice(index, question: drawn.question, turn: item.turn)
                                            }
                                        }
                                    }
                                    .padding(.top, 4)
                                }
                                .padding(.horizontal, 22)
                                .padding(.top, 22)
                                .padding(.bottom, 40)
                            }
                            .id(item.turn)
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.white.ignoresSafeArea())
                .foregroundStyle(Color.black)
                .navigationTitle(store.demo?.id == id ? "Làm thử" : "Thử thách")
                .navigationBarTitleDisplayMode(.inline)
                .toolbarBackground(Color.white, for: .navigationBar)
                .toolbarBackground(.visible, for: .navigationBar)
                .toolbar {
                    if item.phase != .completed {
                        ToolbarItem(placement: .cancellationAction) {
                            Button {
                                cancel = true
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.body.weight(.semibold))
                                    .foregroundStyle(Color.black)
                                    .frame(width: 36, height: 36)
                            }
                            .accessibilityLabel("Thoát")
                            .accessibilityIdentifier("exitQuiz")
                        }
                    }
                }
                .confirmationDialog(
                    store.demo?.id == id ? "Dừng bài làm thử?" : "Hủy phiên và dừng các lượt nhắc?",
                    isPresented: $cancel,
                    titleVisibility: .visible
                ) {
                    Button("Hủy phiên") {
                        store.finish(id)
                    }
                    Button("Tiếp tục làm bài", role: .cancel) {}
                }
                .task(id: item.deadline) {
                    guard let end = item.deadline else { return }
                    while !Task.isCancelled && Date() < end {
                        do {
                            try await Task.sleep(for: .seconds(min(1, max(0, end.timeIntervalSinceNow))))
                        } catch {
                            return
                        }
                    }
                    if !Task.isCancelled {
                        store.expire(id)
                    }
                }
                .onChange(of: item.phase) {
                    if item.phase != .solving { pause() }
                    if item.phase == .overtime { feedback = nil }
                }
            }
        }
        .tint(Color.black)
        .preferredColorScheme(.light)
        .onChange(of: phase) {
            if phase != .active { pause() }
        }
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)) { _ in
            pause()
        }
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.routeChangeNotification)) { change in
            if change.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt
                == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue {
                pause()
            }
        }
        .onDisappear {
            pause()
            if player != nil {
                try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            }
        }
    }

    private func submitChoice(_ choiceIndex: Int, question: BankQuestion, turn: Int) {
        pause()
        playbackError = nil
        store.answer(choiceIndex, id: id, turn: turn)
        if store.lookup(id)?.turn == turn + 1 {
            let correctIdx = question.answer
            let letter = correctIdx < Self.letters.count ? Self.letters[correctIdx] : "\(correctIdx + 1)"
            let answerText = question.choices.indices.contains(correctIdx) ? question.choices[correctIdx] : letter
            feedback = Feedback(
                correct: choiceIndex == correctIdx,
                prompt: question.prompt,
                answerLetter: letter,
                answerText: answerText,
                detail: question.explanationVi
            )
        }
    }

    private func pause() {
        player?.pause()
        playing = false
    }

    private func play(_ url: URL) {
        if playing {
            pause()
            return
        }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .spokenAudio)
            try session.setActive(true)
            if player?.url != url {
                player = try AVAudioPlayer(contentsOf: url)
            }
            guard let player, player.play() else {
                throw CocoaError(.fileReadCorruptFile)
            }
            playing = true
            playbackError = nil
            Task { @MainActor in
                while self.player === player && player.isPlaying {
                    try? await Task.sleep(for: .milliseconds(200))
                }
                if self.player === player {
                    playing = false
                }
            }
        } catch {
            playbackError = "Không phát được \(url.lastPathComponent). " + error.localizedDescription
        }
    }
}

private struct ChallengeTopStatusStrip: View {
    let item: WakeSession

    var body: some View {
        HStack {
            Text("Đúng \(item.score)/\(item.count)")
                .accessibilityLabel("Đã đúng \(item.score) trên \(item.count) câu")
                .layoutPriority(1)
            Spacer()
            if let end = item.deadline {
                Text(timerInterval: min(Date(), end)...end, countsDown: true)
                    .multilineTextAlignment(.trailing)
                    .accessibilityLabel("Thời gian còn lại")
            }
        }
        .font(.headline.monospacedDigit())
        .padding(.horizontal, 22)
        .padding(.vertical, 12)
        .overlay(alignment: .bottom) {
            ProgressView(value: Double(item.score), total: Double(item.count))
                .tint(.black).accessibilityHidden(true)
        }
    }
}

private struct ChallengeStimulusSection: View {
    let drawn: DrawnQuestion
    let store: WakeStore
    let playing: Bool
    let playbackError: String?
    let onToggleAudio: (String) -> Void

    var body: some View {
        let group = drawn.group

        VStack(alignment: .leading, spacing: 20) {
            Text("Part \(group.part)")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)

            if let images = group.images, !images.isEmpty {
                ForEach(images, id: \.self) { path in
                    if let image = UIImage(contentsOfFile: store.library.mediaURL(for: drawn, path: path).path) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: .infinity)
                            .clipShape(.rect(cornerRadius: 14))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14)
                                    .strokeBorder(Color.black.opacity(0.12), lineWidth: 1)
                            )
                            .accessibilityLabel("Hình minh họa câu hỏi")
                    } else {
                        MonochromeInlineNotice(text: "Không đọc được ảnh \(path)")
                    }
                }
            }

            if let path = group.audio {
                VStack(alignment: .leading, spacing: 10) {
                    Button {
                        onToggleAudio(path)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: playing ? "pause.fill" : "play.fill")
                                .font(.body.weight(.bold))
                            Text(playing ? "Tạm dừng âm thanh" : "Nghe câu hỏi")
                                .font(.body.weight(.semibold))
                            Spacer()
                            Image(systemName: "waveform")
                                .font(.body)
                                .opacity(playing ? 1.0 : 0.45)
                        }
                        .padding(.horizontal, 18)
                        .frame(maxWidth: .infinity, minHeight: 54)
                        .foregroundStyle(playing ? Color.black : Color.white)
                        .background(
                            RoundedRectangle(cornerRadius: 14)
                                .fill(playing ? Color(white: 0.94) : Color.black)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14)
                                .strokeBorder(Color.black, lineWidth: playing ? 1.5 : 0)
                        )
                    }
                    .buttonStyle(.plain)

                    if let playbackError {
                        MonochromeInlineNotice(text: playbackError)
                    }
                }
            }

            if let passages = group.passages, !passages.isEmpty {
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(Array(passages.enumerated()), id: \.offset) { _, passage in
                        Text(passage)
                            .font(.title3).lineSpacing(6)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Divider()
                    }
                }
            }

            if let prompt = drawn.question.prompt {
                Text(prompt)
                    .font(.title2.weight(.semibold))
                    .lineSpacing(6)
                    .foregroundStyle(Color.black)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

private struct ChallengeChoiceButton: View {
    let index: Int
    let letter: String
    let text: String
    let action: () -> Void

    var body: some View {
        Divider()
        Button(action: action) {
            HStack(alignment: .firstTextBaseline, spacing: 18) {
                Text(letter)
                    .font(.title3.bold())
                    .frame(minWidth: 26)
                if text != letter {
                    Text(text)
                        .font(.title3)
                        .lineSpacing(4)
                        .multilineTextAlignment(.leading)
                }
            }
            .padding(.vertical, 14)
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("choice\(index)")
    }
}

private struct ChallengeFeedbackView: View {
    let feedback: ChallengeScreen.Feedback
    let onContinue: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Label(feedback.correct ? "Đúng" : "Chưa đúng · Sẽ hỏi lại",
                      systemImage: feedback.correct ? "checkmark" : "arrow.uturn.backward")
                    .font(.headline)
                if let prompt = feedback.prompt {
                    Text(prompt).font(.title3).lineSpacing(4)
                }
                Divider()
                VStack(alignment: .leading, spacing: 6) {
                    Text("Đáp án đúng").font(.subheadline).foregroundStyle(.secondary)
                    Text(feedback.answerText == feedback.answerLetter
                         ? feedback.answerLetter
                         : "\(feedback.answerLetter). \(feedback.answerText)")
                        .font(.title2.bold())
                }
                if let detail = feedback.detail {
                    Text(detail).font(.title3).lineSpacing(5)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(22)
        }
        .safeAreaInset(edge: .bottom) {
            QuizAction(title: "Tiếp tục", action: onContinue)
                .accessibilityIdentifier("continueQuiz")
        }
    }
}

private struct ChallengeResultView: View {
    let item: WakeSession
    let done: Bool
    let lastExplanation: String?
    let onPrimaryAction: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text(done ? "Hoàn thành" : "Đã hết giờ")
                    .font(.largeTitle.bold())
                Text(done ? "Đúng \(item.count)/\(item.count) câu" : "Còn \(item.count - item.score) câu. Tiến độ của bạn đã được giữ lại.")
                    .font(.title2).monospacedDigit()
                if done, let lastExplanation {
                    Divider()
                    Text("Giải thích câu cuối").font(.headline)
                    Text(lastExplanation).font(.title3).lineSpacing(5)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(22)
        }
        .safeAreaInset(edge: .bottom) {
            QuizAction(title: done ? "Xong" : "Thêm \(item.seconds) giây", action: onPrimaryAction)
        }
    }
}

private struct QuizAction: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 54)
                .background(.black, in: .capsule)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 22)
        .padding(.vertical, 12)
        .background(.white)
    }
}

private struct MonochromeInlineNotice: View {
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.circle")
                .font(.body.weight(.semibold))
                .foregroundStyle(Color.black)
                .accessibilityHidden(true)
            Text(text)
                .font(.subheadline)
                .foregroundStyle(Color.black)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(white: 0.94))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(Color.black.opacity(0.25), lineWidth: 1)
        )
    }
}
