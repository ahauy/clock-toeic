import CoreGraphics
import Foundation
import Testing
@testable import ClockTOEIC

struct TimeInkTests {
    @Test func validTimeOnly() {
        #expect(TimeInk.components([0,6,3,0]) == DateComponents(hour: 6, minute: 30))
        #expect(TimeInk.components([2,3,5,9]) != nil)
        #expect(TimeInk.components([0,0,0,0]) != nil)
        #expect(TimeInk.components([2,4,0,0]) == nil)
        #expect(TimeInk.components([0,6,6,0]) == nil)
        #expect(TimeInk.components([nil,6,3,0]) == nil)
        #expect(TimeInk.digit([]) == nil)
        #expect(TimeInk.digit([[CGPoint.zero, CGPoint(x: 3, y: 4)]]) == nil)
    }

    @Test func handwrittenNumbers() {
        let shapes = [
            [[(25,0),(45,10),(50,55),(39,90),(15,90),(0,63),(2,14),(24,0)]],
            [[(19,10),(21,89)]],
            [[(0,16),(17,1),(44,4),(51,22),(1,89),(55,90)]],
            [[(0,4),(26,0),(45,14),(37,35),(16,43),(43,52),(48,78),(27,93),(0,86)]],
            [[(39,0),(0,61),(51,60)],[(40,1),(39,88)]],
            [[(50,0),(2,2),(0,40),(30,37),(50,53),(46,81),(23,92),(0,85)]],
            [[(45,0),(13,19),(0,63),(10,88),(39,90),(50,69),(41,51),(14,47),(0,62)]],
            [[(2,1),(50,0),(18,93)]],
            [[(24,43),(0,20),(13,0),(39,2),(48,20),(24,43),(0,67),(7,88),(38,90),(51,67),(25,43)]],
            [[(50,22),(43,2),(18,0),(0,20),(5,41),(26,46),(50,31),(48,90)]]
        ]
        for (digit, shape) in shapes.enumerated() {
            let strokes = shape.map { line in line.map { CGPoint(x: CGFloat($0.0 + 9), y: CGFloat($0.1 + 12)) } }
            #expect(TimeInk.digit(strokes) == digit)
        }
    }
}
