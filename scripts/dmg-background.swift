import AppKit
import Foundation

let output = CommandLine.arguments[1]
let logoPath = CommandLine.arguments[2]
let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1440, pixelsHigh: 880, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
bitmap.size = NSSize(width: 720, height: 440)
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)!
NSGradient(starting: NSColor(calibratedRed: 0.18, green: 0.20, blue: 0.28, alpha: 1), ending: NSColor(calibratedRed: 0.09, green: 0.10, blue: 0.15, alpha: 1))!.draw(in: NSRect(x: 0, y: 0, width: 720, height: 440), angle: -65)
func text(_ value: String, y: CGFloat, size: CGFloat, color: NSColor, weight: NSFont.Weight = .regular) {
    let paragraph = NSMutableParagraphStyle(); paragraph.alignment = .center
    (value as NSString).draw(in: NSRect(x: 30, y: y, width: 660, height: 30), withAttributes: [.font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: color, .paragraphStyle: paragraph])
}
NSImage(contentsOfFile: logoPath)?.draw(in: NSRect(x: 328, y: 344, width: 64, height: 64))
text("Submix", y: 305, size: 26, color: .white, weight: .semibold)
text("Drag Submix to Applications", y: 271, size: 14, color: NSColor(calibratedWhite: 0.8, alpha: 1))
let arrow = NSBezierPath(); arrow.move(to: NSPoint(x: 323, y: 200)); arrow.line(to: NSPoint(x: 397, y: 200)); arrow.move(to: NSPoint(x: 384, y: 211)); arrow.line(to: NSPoint(x: 397, y: 200)); arrow.line(to: NSPoint(x: 384, y: 189)); arrow.lineWidth = 2.5; arrow.lineCapStyle = .round
NSColor(calibratedRed: 0.54, green: 0.65, blue: 1, alpha: 1).setStroke(); arrow.stroke()
text("macOS 15+ · Apple Silicon", y: 71, size: 11, color: NSColor(calibratedWhite: 0.64, alpha: 1))
text("Public beta · Not notarized · See Install.txt for first-launch instructions", y: 20, size: 10, color: NSColor(calibratedWhite: 0.64, alpha: 1))
NSGraphicsContext.restoreGraphicsState()
try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: output))
