import SwiftUI

struct WriteTime: View {
    @Binding var time: Date
    @Environment(\.dismiss) private var dismiss
    @State private var cells = Array(repeating: [TimeInk.Stroke](), count: 4)
    @State private var digits = [Int?](repeating: nil, count: 4)
    private var result: Date? {
        guard let value = TimeInk.components(digits), let h = value.hour, let m = value.minute else { return nil }
        return Calendar.current.date(bySettingHour: h, minute: m, second: 0, of: .now)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 22) {
                Spacer(minLength: 0)
                Text("Viết mỗi ô một chữ số theo giờ 24 giờ.")
                    .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                HStack(spacing: 6) {
                    ForEach(0..<4) { i in
                        if i == 2 { Text(":").font(.largeTitle.bold()).padding(.bottom, 44) }
                        VStack(spacing: 0) {
                            DigitPad(strokes: $cells[i], digit: $digits[i])
                                .accessibilityElement(children: .ignore)
                                .accessibilityLabel("Ô viết thứ \(i + 1)")
                                .accessibilityValue(digits[i].map(String.init) ?? "Chưa nhận diện")
                                .accessibilityIdentifier("digit\(i)")
                            Button {
                                cells[i] = []
                                digits[i] = nil
                            } label: {
                                Image(systemName: "eraser").frame(maxWidth: .infinity, minHeight: 44)
                            }
                            .disabled(cells[i].isEmpty)
                            .accessibilityLabel("Xóa chữ số thứ \(i + 1)")
                        }
                    }
                }
                if let result {
                    Text(result.clockDigits)
                        .font(.system(size: 54, weight: .medium, design: .rounded)).monospacedDigit()
                        .accessibilityIdentifier("recognizedTime")
                } else {
                    Text(digits.allSatisfy { $0 != nil } ? "Giờ không hợp lệ. Hãy viết từ 00:00 đến 23:59." :
                            "Ví dụ  0 6 : 3 0").foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Button {
                    if let result { time = result; dismiss() }
                } label: {
                    Text("Dùng giờ này").font(.headline).frame(maxWidth: .infinity, minHeight: 54)
                        .foregroundStyle(.black).background(.white, in: .capsule)
                }.disabled(result == nil).opacity(result == nil ? 0.35 : 1)
            }
            .padding(20)
            .navigationTitle("Viết giờ").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Hủy") { dismiss() } }
                ToolbarItem(placement: .primaryAction) {
                    Button("Xóa hết") {
                        cells = Array(repeating: [], count: 4)
                        digits = Array(repeating: nil, count: 4)
                    }
                }
            }
        }
    }
}

extension Date {
    var clockDigits: String {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: self)
        return String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
    }
}

private struct DigitPad: View {
    @Binding var strokes: [TimeInk.Stroke]
    @Binding var digit: Int?
    @State private var current: TimeInk.Stroke = []

    var body: some View {
        Canvas { context, size in
            for stroke in strokes + [current] where !stroke.isEmpty {
                var path = Path()
                path.addLines(stroke)
                context.stroke(path, with: .color(.white), style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
            }
        }
        .frame(minHeight: 70, maxHeight: 132)
        .background(.white.opacity(0.09), in: .rect(cornerRadius: 16))
        .clipShape(.rect(cornerRadius: 16))
        .overlay(alignment: .topTrailing) {
            if !strokes.isEmpty {
                Text(digit.map(String.init) ?? "?").font(.caption.bold()).padding(6)
            }
        }
        .contentShape(.rect)
        .gesture(DragGesture(minimumDistance: 0)
            .onChanged { value in
                if let last = current.last, hypot(last.x-value.location.x, last.y-value.location.y) < 1 { return }
                current.append(value.location)
            }
            .onEnded { value in
                current.append(value.location)
                strokes.append(current)
                current = []
                digit = TimeInk.digit(strokes)
            })
    }
}
