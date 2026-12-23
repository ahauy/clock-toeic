import CoreGraphics
import Foundation

/// Compare ink in a single digit cell to normalized, direction-independent outlines.
enum TimeInk {
    typealias Stroke = [CGPoint]

    static func components(_ digits: [Int?]) -> DateComponents? {
        guard digits.count == 4, let a = digits[0], let b = digits[1],
              let c = digits[2], let d = digits[3],
              [a,b,c,d].allSatisfy({ (0...9).contains($0) }),
              a * 10 + b < 24, c < 6 else { return nil }
        return DateComponents(hour: a * 10 + b, minute: c * 10 + d)
    }

    // Each pair is an (x,y) vertex on a 10 × 10 grid. Spaces lift the pen.
    private static let outlines = [
        ["20709297794919070220", "509195895919050150", "309099090030"],
        ["5059", "055059", "045059 0999", "035059"],
        ["0220709294460999", "0320809395050999", "0220809256070999"],
        ["00905475969909", "0120709254967919", "01905494987919"],
        ["600595 7079", "000595 7079", "800696 8089"],
        ["9000046496981908", "90101464977919", "9000053595977909"],
        ["90200509799795642406", "702104177996742406", "9005097997943506"],
        ["009029", "009039 2585", "02009049"],
        ["54240220709274541909799754", "509275240719799774250150", "549120025497190754"],
        ["947414022090949749", "9425040220909979", "900005259599", "93051402209039"]
    ]

    private static let samples: [[Stroke]] = outlines.map { variants in
        variants.map { pattern in
            let strokes = pattern.split(separator: " ").map { part -> Stroke in
                let n = part.compactMap(\.wholeNumberValue)
                return stride(from: 0, to: n.count, by: 2).map { CGPoint(x: CGFloat(n[$0]), y: CGFloat(n[$0+1])) }
            }
            return normalize(strokes)
        }
    }

    private static func normalize(_ strokes: [Stroke]) -> Stroke {
        let bounds = strokes.joined().reduce(CGRect.null) { $0.union(CGRect(origin: $1, size: .zero)) }
        let width = max(bounds.width, bounds.height * 0.45, 1)
        let height = max(bounds.height, 1)
        var result = Stroke()
        for stroke in strokes {
            let points = stroke.map { CGPoint(x: ($0.x - bounds.midX) / width, y: ($0.y - bounds.midY) / height) }
            for (a,b) in zip(points, points.dropFirst()) {
                let dx = b.x - a.x, dy = b.y - a.y
                let steps = Int(ceil(hypot(dx, dy) * 16))
                for i in 0..<steps {
                    let t = CGFloat(i) / CGFloat(steps)
                    result.append(CGPoint(x: a.x + dx*t, y: a.y + dy*t))
                }
            }
            if let last = points.last { result.append(last) }
        }
        return result
    }

    private static func distance(_ points: Stroke, to other: Stroke) -> CGFloat {
        var sum: CGFloat = 0
        for p in points {
            var best: CGFloat = .infinity
            for q in other {
                let dx = p.x - q.x, dy = p.y - q.y
                best = min(best, dx*dx + dy*dy)
            }
            sum += best
        }
        return sum / CGFloat(points.count)
    }

    static func digit(_ strokes: [Stroke]) -> Int? {
        let bounds = strokes.joined().reduce(CGRect.null) { $0.union(CGRect(origin: $1, size: .zero)) }
        guard bounds.height >= 15, bounds.width < bounds.height * 1.7 else { return nil }
        if bounds.width < bounds.height * 0.18 { return 1 }
        let ink = normalize(strokes)
        let scores = samples.map { variants in
            variants.map { distance(ink, to: $0) + distance($0, to: ink) }.min() ?? .infinity
        }
        guard let best = scores.min(), best < 0.055 else { return nil }
        return scores.firstIndex(of: best)
    }
}
