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

    private var readout: String {
        let values = digits.enumerated().map { i, digit in
            digit.map(String.init) ?? (cells[i].isEmpty ? "–" : "?")
        }
        return values[0] + values[1] + ":" + values[2] + values[3]
    }

    private var hint: String {
        if let i = cells.indices.first(where: { !cells[$0].isEmpty && digits[$0] == nil }) {
            return "Chưa đọc được ô thứ \(i + 1). Hãy viết lại."
        }
        if digits.allSatisfy({ $0 != nil }) {
            return result == nil ? "Giờ phải từ 00:00 đến 23:59." : "Kiểm tra giờ trước khi dùng."
        }
        return "Mỗi ô một số, theo giờ 24 giờ."
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Spacer(minLength: 0)
                Text(readout)
                    .font(.system(size: 78, weight: .medium, design: .rounded))
                    .monospacedDigit().lineLimit(1).minimumScaleFactor(0.45)
                    .foregroundStyle(cells.allSatisfy(\.isEmpty) ? .secondary : .primary)
                    .accessibilityIdentifier("recognizedTime")
                Text(hint)
                    .font(.callout).multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
                HStack(spacing: 8) {
                    ForEach(0..<4) { i in
                        if i == 2 {
                            Text(":").font(.title.bold()).padding(.bottom, 44).accessibilityHidden(true)
                        }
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
                            .accessibilityLabel("Xóa chữ số thứ \(i + 1)")
                            .disabled(cells[i].isEmpty)
                            .opacity(cells[i].isEmpty ? 0 : 1)
                        }
                    }
                }
                Button {
                    guard let result else { return }
                    time = result
                    dismiss()
                } label: {
                    Text("Dùng giờ này").font(.headline).frame(maxWidth: .infinity, minHeight: 54)
                        .foregroundStyle(.black).background(.white, in: .capsule)
                }
                .disabled(result == nil).opacity(result == nil ? 0.4 : 1)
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
                    .disabled(cells.allSatisfy(\.isEmpty))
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
