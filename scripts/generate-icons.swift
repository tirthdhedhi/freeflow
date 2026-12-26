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
        let inset = s * 0.07
        let tile = NSRect(x: inset, y: inset, width: s - 2 * inset, height: s - 2 * inset)
        let shape = NSBezierPath(roundedRect: tile, xRadius: s * 0.19, yRadius: s * 0.19)
        NSGradient(starting: NSColor(calibratedRed: 0.21, green: 0.23, blue: 0.32, alpha: 1), ending: NSColor(calibratedRed: 0.10, green: 0.11, blue: 0.17, alpha: 1))!.draw(in: shape, angle: -70)
        let positions: [CGFloat] = [0.63, 0.38, 0.56]
        for lane in 0..<3 {
            let x = s * (0.30 + CGFloat(lane) * 0.20)
            let track = NSBezierPath()
            track.move(to: NSPoint(x: x, y: s * 0.26))
            track.line(to: NSPoint(x: x, y: s * 0.74))
            track.lineWidth = max(1, s * 0.035)
            track.lineCapStyle = .round
            NSColor(calibratedRed: 0.53, green: 0.58, blue: 0.75, alpha: 0.38).setStroke()
            track.stroke()
            let active = NSBezierPath()
            active.move(to: NSPoint(x: x, y: s * 0.26))
            active.line(to: NSPoint(x: x, y: s * positions[lane]))
            active.lineWidth = max(1, s * 0.035)
            active.lineCapStyle = .round
            NSColor(calibratedRed: 0.54, green: 0.65, blue: 1, alpha: 1).setStroke()
            active.stroke()
            NSColor(calibratedRed: 0.82, green: 0.87, blue: 1, alpha: 1).setFill()
            NSBezierPath(roundedRect: NSRect(x: x - s * 0.063, y: s * positions[lane] - s * 0.037, width: s * 0.126, height: s * 0.074), xRadius: s * 0.025, yRadius: s * 0.025).fill()
        }
        NSGraphicsContext.restoreGraphicsState()
        let filename = "icon_\(size)x\(size)@\(scale)x.png"
        try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: root).appendingPathComponent(filename))
        images.append(["idiom":"mac", "size":"\(size)x\(size)", "scale":"\(scale)x", "filename":filename])
    }
}
let document: [String: Any] = ["images":images, "info":["author":"Submix", "version":1]]
try JSONSerialization.data(withJSONObject: document, options: [.prettyPrinted, .sortedKeys]).write(to: URL(fileURLWithPath: root).appendingPathComponent("Contents.json"))
