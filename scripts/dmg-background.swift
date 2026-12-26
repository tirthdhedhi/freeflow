import AppKit
import Foundation

let output = CommandLine.arguments[1]
let logoPath = CommandLine.arguments[2]
let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 720, pixelsHigh: 440, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
bitmap.size = NSSize(width: 720, height: 440)
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)!
NSGradient(starting: NSColor(calibratedRed: 0.18, green: 0.20, blue: 0.28, alpha: 1), ending: NSColor(calibratedRed: 0.09, green: 0.10, blue: 0.15, alpha: 1))!.draw(in: NSRect(x: 0, y: 0, width: 720, height: 440), angle: -65)
func text(_ value: String, y: CGFloat, size: CGFloat, color: NSColor, weight: NSFont.Weight = .regular) {
    let paragraph = NSMutableParagraphStyle(); paragraph.alignment = .center
    (value as NSString).draw(in: NSRect(x: 30, y: y, width: 660, height: 30), withAttributes: [.font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: color, .paragraphStyle: paragraph])
}
NSImage(contentsOfFile: logoPath)?.draw(in: NSRect(x: 338, y: 358, width: 44, height: 44))
text("Submix", y: 318, size: 26, color: .white, weight: .semibold)
text("Drag Submix to Applications", y: 282, size: 14, color: NSColor(calibratedWhite: 0.8, alpha: 1))
// Light recessed areas keep Finder's native icon labels legible in either appearance.
for x: CGFloat in [105, 455] {
    NSColor(calibratedRed: 0.84, green: 0.87, blue: 0.96, alpha: 1).setFill()
    NSBezierPath(roundedRect: NSRect(x: x, y: 128, width: 160, height: 155), xRadius: 20, yRadius: 20).fill()
}
let arrow = NSBezierPath(); arrow.move(to: NSPoint(x: 323, y: 220)); arrow.line(to: NSPoint(x: 397, y: 220)); arrow.move(to: NSPoint(x: 384, y: 231)); arrow.line(to: NSPoint(x: 397, y: 220)); arrow.line(to: NSPoint(x: 384, y: 209)); arrow.lineWidth = 2.5; arrow.lineCapStyle = .round
NSColor(calibratedRed: 0.54, green: 0.65, blue: 1, alpha: 1).setStroke(); arrow.stroke()
text("1  Drag to Applications     ·     2  Eject     ·     3  Open Submix", y: 95, size: 11, color: NSColor(calibratedWhite: 0.64, alpha: 1))
text("macOS 15+ · Apple Silicon · Public beta · Not notarized", y: 48, size: 10, color: NSColor(calibratedWhite: 0.64, alpha: 1))
text("First launch blocked? Privacy & Security → Open Anyway (only if you trust this download)", y: 22, size: 9, color: NSColor(calibratedWhite: 0.64, alpha: 1))
NSGraphicsContext.restoreGraphicsState()
try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: output))
