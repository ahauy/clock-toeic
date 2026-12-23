import AVFoundation
import SwiftUI
import UIKit

/// Màn hình làm bài buổi sáng: nền trắng tinh, chữ đen lớn dịu mắt dễ tập trung,
/// cuộn chung toàn bộ ngữ liệu (ảnh/âm thanh/đoạn văn) và các phương án trên cùng một mặt trang.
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

                                    VStack(spacing: 12) {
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
                    "Hủy phiên và dừng các lượt nhắc?",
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

// MARK: - Minimal Monochrome Subviews

private struct ChallengeTopStatusStrip: View {
    let item: WakeSession

    private var ratio: CGFloat {
        guard item.count > 0 else { return 0 }
        return min(1, max(0, CGFloat(item.score) / CGFloat(item.count)))
    }

    var body: some View {
        VStack(spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(item.score)/\(item.count)")
                        .font(.title3.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(Color.black)
                    Text("đã đúng")
                        .font(.subheadline)
                        .foregroundStyle(Color.black.opacity(0.55))
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Đã đúng \(item.score) trên \(item.count) câu")

                Spacer()

                if let end = item.deadline {
                    Text(timerInterval: min(Date(), end)...end, countsDown: true)
                        .font(.title3.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(Color.black)
                        .multilineTextAlignment(.trailing)
                        .accessibilityLabel("Thời gian còn lại")
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 12)

            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Rectangle()
                        .fill(Color.black.opacity(0.08))
                    Rectangle()
                        .fill(Color.black)
                        .frame(width: proxy.size.width * ratio)
                }
            }
            .frame(height: 2)
            .accessibilityHidden(true)
        }
        .background(Color.white)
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
            Text("PART \(group.part)")
                .font(.caption.weight(.bold))
                .tracking(2.0)
                .foregroundStyle(Color.black.opacity(0.5))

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
                            .font(.title3)
                            .lineSpacing(7)
                            .foregroundStyle(Color.black)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(20)
                            .background(
                                RoundedRectangle(cornerRadius: 16)
                                    .fill(Color(white: 0.965))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 16)
                                    .strokeBorder(Color.black.opacity(0.08), lineWidth: 1)
                            )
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
        Button(action: action) {
            HStack(alignment: .center, spacing: 16) {
                Text(letter)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(Color.black)
                    .frame(width: 40, height: 40)
                    .background(
                        Circle()
                            .fill(Color(white: 0.93))
                    )

                if text != letter {
                    Text(text)
                        .font(.title3.weight(.medium))
                        .lineSpacing(4)
                        .foregroundStyle(Color.black)
                        .multilineTextAlignment(.leading)
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, minHeight: 64)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color.white)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .strokeBorder(Color.black.opacity(0.18), lineWidth: 1.25)
            )
            .contentShape(RoundedRectangle(cornerRadius: 16))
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
            VStack(alignment: .leading, spacing: 22) {
                HStack(spacing: 8) {
                    Image(systemName: feedback.correct ? "checkmark" : "arrow.uturn.down")
                        .font(.caption.weight(.bold))
                    Text(feedback.correct ? "CHÍNH XÁC" : "LẶP LẠI Ở CUỐI BÀI")
                        .font(.caption.weight(.bold))
                        .tracking(1.4)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .foregroundStyle(feedback.correct ? Color.white : Color.black)
                .background(
                    Capsule()
                        .fill(feedback.correct ? Color.black : Color.white)
                )
                .overlay(
                    Capsule()
                        .strokeBorder(Color.black, lineWidth: 1.25)
                )

                if let prompt = feedback.prompt {
                    Text(prompt)
                        .font(.body)
                        .lineSpacing(4)
                        .foregroundStyle(Color.black.opacity(0.58))
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Đáp án đúng")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.black.opacity(0.5))
                    Text(feedback.answerText == feedback.answerLetter
                         ? feedback.answerLetter
                         : "\(feedback.answerLetter). \(feedback.answerText)")
                        .font(.title.weight(.bold))
                        .foregroundStyle(Color.black)
                }

                if let detail = feedback.detail {
                    Text(detail)
                        .font(.title3)
                        .lineSpacing(6)
                        .foregroundStyle(Color.black.opacity(0.88))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(18)
                        .background(
                            RoundedRectangle(cornerRadius: 16)
                                .fill(Color(white: 0.965))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 16)
                                .strokeBorder(Color.black.opacity(0.08), lineWidth: 1)
                        )
                }

                Button(action: onContinue) {
                    Text("Tiếp tục")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(Color.white)
                        .frame(maxWidth: .infinity, minHeight: 56)
                        .background(
                            RoundedRectangle(cornerRadius: 16)
                                .fill(Color.black)
                        )
                }
                .buttonStyle(.plain)
                .padding(.top, 6)
                .accessibilityIdentifier("continueQuiz")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 24)
            .padding(.vertical, 28)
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
            VStack(alignment: .leading, spacing: 24) {
                Text(done ? "HOÀN TẤT NHIỆM VỤ" : "HẾT THỜI GIAN")
                    .font(.caption.weight(.bold))
                    .tracking(2.0)
                    .foregroundStyle(Color.black.opacity(0.5))
                    .padding(.top, 36)

                Text("\(item.score)/\(item.count)")
                    .font(.system(size: 64, weight: .bold, design: .default))
                    .monospacedDigit()
                    .foregroundStyle(Color.black)
                    .accessibilityLabel("Đã đúng \(item.score) trên \(item.count) câu")

                Text(done ? "Hoàn thành!" : "Đã hết giờ")
                    .font(.largeTitle.weight(.bold))
                    .foregroundStyle(Color.black)

                Text(
                    done
                        ? "Bạn đã trả lời đúng toàn bộ \(item.count) câu của phiên này."
                        : "Tiến độ \(item.score)/\(item.count) câu được giữ nguyên. Bấm bên dưới để cộng thêm thời gian và làm tiếp."
                )
                .font(.title3)
                .lineSpacing(5)
                .foregroundStyle(Color.black.opacity(0.68))

                if done, let lastExplanation {
                    Text(lastExplanation)
                        .font(.body)
                        .lineSpacing(5)
                        .foregroundStyle(Color.black.opacity(0.82))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(18)
                        .background(
                            RoundedRectangle(cornerRadius: 16)
                                .fill(Color(white: 0.965))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 16)
                                .strokeBorder(Color.black.opacity(0.08), lineWidth: 1)
                        )
                }

                Button(action: onPrimaryAction) {
                    Text(done ? "Xong" : "Thêm \(item.seconds) giây")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(Color.white)
                        .frame(maxWidth: .infinity, minHeight: 56)
                        .background(
                            RoundedRectangle(cornerRadius: 16)
                                .fill(Color.black)
                        )
                }
                .buttonStyle(.plain)
                .padding(.top, 8)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 24)
            .padding(.bottom, 36)
        }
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
