// Draws the 1024×1024 app icon in code (floorball above a stick on a blue court).
// Usage: swift scripts/generate-app-icon.swift FlorbalOrganizer/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png
import AppKit

let output = CommandLine.arguments.dropFirst().first ?? "AppIcon.png"
let size = 1024
let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
guard let ctx = CGContext(
    data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
    space: colorSpace, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
) else { fatalError("context") }

func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor {
    CGColor(colorSpace: colorSpace, components: [r / 255, g / 255, b / 255, a])!
}

// Background: diagonal blue gradient.
let gradient = CGGradient(colorsSpace: colorSpace, colors: [rgb(38, 120, 230), rgb(12, 52, 140)] as CFArray, locations: [0, 1])!
ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: 1024), end: CGPoint(x: 1024, y: 0), options: [])

// Court lines: centre circle.
ctx.setStrokeColor(rgb(255, 255, 255, 0.18))
ctx.setLineWidth(18)
ctx.strokeEllipse(in: CGRect(x: 262, y: 262, width: 500, height: 500))

// Stick shaft (dark) with yellow grip, going up-right from the blade.
ctx.setLineCap(.round)
ctx.setStrokeColor(rgb(30, 30, 34))
ctx.setLineWidth(46)
ctx.move(to: CGPoint(x: 640, y: 300))
ctx.addLine(to: CGPoint(x: 860, y: 860))
ctx.strokePath()
ctx.setStrokeColor(rgb(245, 197, 24))
ctx.setLineWidth(52)
ctx.move(to: CGPoint(x: 800, y: 707))
ctx.addLine(to: CGPoint(x: 860, y: 860))
ctx.strokePath()

// Blade.
let blade = CGPath(roundedRect: CGRect(x: 250, y: 250, width: 430, height: 84), cornerWidth: 42, cornerHeight: 42, transform: nil)
ctx.addPath(blade)
ctx.setFillColor(rgb(242, 90, 52))
ctx.fillPath()
ctx.addPath(blade)
ctx.setStrokeColor(rgb(255, 255, 255))
ctx.setLineWidth(10)
ctx.strokePath()

// Floorball with holes.
let ballCenter = CGPoint(x: 430, y: 610)
let radius: CGFloat = 165
ctx.setFillColor(rgb(255, 255, 255))
ctx.fillEllipse(in: CGRect(x: ballCenter.x - radius, y: ballCenter.y - radius, width: radius * 2, height: radius * 2))
ctx.setFillColor(rgb(176, 184, 196))
let holeRadius: CGFloat = 26
var holes = [ballCenter]
for index in 0..<6 {
    let angle = CGFloat(index) / 6 * .pi * 2 + .pi / 6
    holes.append(CGPoint(x: ballCenter.x + cos(angle) * 95, y: ballCenter.y + sin(angle) * 95))
}
for hole in holes {
    ctx.fillEllipse(in: CGRect(x: hole.x - holeRadius, y: hole.y - holeRadius, width: holeRadius * 2, height: holeRadius * 2))
}

guard let image = ctx.makeImage(),
      let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else { fatalError("png") }
try data.write(to: URL(fileURLWithPath: output))
print("Wrote \(output)")
