import AppKit
import Foundation
let root = CommandLine.arguments[1]
var images: [[String: String]] = []
for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let pixels = size * scale
        let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)!
        let s = CGFloat(pixels)
        NSColor(calibratedRed: 0.035, green: 0.10, blue: 0.15, alpha: 1).setFill()
        NSBezierPath(roundedRect: NSRect(x: 0, y: 0, width: s, height: s), xRadius: s * 0.21, yRadius: s * 0.21).fill()
        for lane in 0..<3 {
            let path = NSBezierPath()
            let y = s * (0.28 + CGFloat(lane) * 0.22)
            path.move(to: NSPoint(x: s * 0.19, y: y))
            path.curve(to: NSPoint(x: s * 0.81, y: y), controlPoint1: NSPoint(x: s * 0.39, y: y + s * 0.23), controlPoint2: NSPoint(x: s * 0.61, y: y - s * 0.23))
            path.lineWidth = s * 0.055
            path.lineCapStyle = .round
            NSColor(calibratedRed: 0.15 + CGFloat(lane) * 0.18, green: 0.85, blue: 0.74, alpha: 1).setStroke()
            path.stroke()
        }
        NSGraphicsContext.restoreGraphicsState()
        let filename = "icon_\(size)x\(size)@\(scale)x.png"
        try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: root).appendingPathComponent(filename))
        images.append(["idiom":"mac", "size":"\(size)x\(size)", "scale":"\(scale)x", "filename":filename])
    }
}
let document: [String: Any] = ["images":images, "info":["author":"FreeFlow", "version":1]]
try JSONSerialization.data(withJSONObject: document, options: [.prettyPrinted, .sortedKeys]).write(to: URL(fileURLWithPath: root).appendingPathComponent("Contents.json"))
