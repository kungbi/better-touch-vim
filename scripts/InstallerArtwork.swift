// Finder supplies the two live icons and filenames. Coordinates are in points
// from the top left, aligned with InstallerLayout.py.
import AppKit
import ImageIO
import UniformTypeIdentifiers

let output = URL(fileURLWithPath: CommandLine.arguments[1])
let space = CGColorSpace(name: CGColorSpace.sRGB)!
// Finder may reopen a mounted disk in a larger browser window. Extend the
// artwork beyond the initial window without moving the fixed icon positions.
let layoutWidth: CGFloat = 620
let size = CGSize(width: 1440, height: 900)

func color(_ hex: Int, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat(hex >> 16) / 255, green: CGFloat(hex >> 8 & 255) / 255,
            blue: CGFloat(hex & 255) / 255, alpha: alpha)
}

func render(_ scale: Int) {
    let c = CGContext(data: nil, width: Int(size.width) * scale, height: Int(size.height) * scale,
                      bitsPerComponent: 8, bytesPerRow: 0, space: space,
                      bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    c.translateBy(x: 0, y: CGFloat(c.height))
    c.scaleBy(x: CGFloat(scale), y: -CGFloat(scale))
    c.setLineCap(.round)
    c.setLineJoin(.round)
    func gradient(_ colors: [NSColor]) -> CGGradient {
        CGGradient(colorsSpace: space, colors: colors.map { $0.cgColor } as CFArray, locations: nil)!
    }
    func glow(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat, _ tint: Int, _ strength: CGFloat) {
        let center = CGPoint(x: x, y: y)
        let light = gradient([color(tint, strength), color(tint, strength * 0.43), color(tint, 0)])
        c.drawRadialGradient(light, startCenter: center, startRadius: 0,
                             endCenter: center, endRadius: radius, options: [])
    }
    func stroke(_ points: [CGPoint], _ width: CGFloat, _ tint: NSColor) {
        c.setStrokeColor(tint.cgColor)
        c.setLineWidth(width)
        c.addLines(between: points)
        c.strokePath()
    }

    let base = gradient([color(0x191926), color(0x10101a), color(0x19162e)])
    c.drawLinearGradient(base, start: .zero, end: CGPoint(x: 0, y: 400), options: .drawsAfterEndLocation)
    glow(158, 180, 138, 0x9363ff, 0.45)
    glow(462, 180, 135, 0x438fff, 0.29)
    glow(310, -70, 210, 0x9570ee, 0.19)
    for x in stride(from: 10, through: 910, by: 15) {
        for y in stride(from: 10, through: 490, by: 15) {
            let edge = max(0, 1 - abs(CGFloat(abs(x - 310)) / 300 - 1))
            let fade = min(1, CGFloat(490 - y) / 100)
            c.setFillColor(color(0xe4dfff, 0.2 * edge * edge * fade).cgColor)
            c.fillEllipse(in: CGRect(x: CGFloat(x) - 0.75, y: CGFloat(y) - 0.75, width: 1.5, height: 1.5))
        }
    }

    // Two families of fingertip trails bend past each other under the drop targets.
    // Keep the main sweep within the area visible with Finder's path and status bars.
    glow(74, 319, 130, 0x7138ec, 0.32)
    glow(555, 314, 141, 0x4a65de, 0.27)
    for i in 0...22 {
        let d = CGFloat(i)
        let alpha = 1 - d / 26
        c.setLineWidth(i == 0 ? 1.6 : 0.75)
        c.setStrokeColor(color(0x989eff, (i == 0 ? 0.8 : 0.49) * alpha).cgColor)
        c.move(to: CGPoint(x: -10, y: 357 + d * 2))
        c.addCurve(to: CGPoint(x: 630, y: 268 + d * 6),
                   control1: CGPoint(x: 251, y: 191 + d * 4),
                   control2: CGPoint(x: 359 + d * 6, y: 410 - d * 2))
        c.addCurve(to: CGPoint(x: 990, y: 296),
                   control1: CGPoint(x: 765.5 - d * 3, y: 197 + d * 10),
                   control2: CGPoint(x: 890, y: 228))
        c.strokePath()
        c.setStrokeColor(color(0xc197ff, (i == 0 ? 0.9 : 0.52) * alpha).cgColor)
        c.move(to: CGPoint(x: -10, y: 274 + d * 6))
        c.addCurve(to: CGPoint(x: 630, y: 351 + d * 2),
                   control1: CGPoint(x: 189 - d * 3, y: 421 - d * 3),
                   control2: CGPoint(x: 360, y: 194 + d * 4))
        c.addCurve(to: CGPoint(x: 990, y: 296),
                   control1: CGPoint(x: 765, y: 429.5 + d),
                   control2: CGPoint(x: 910, y: 384))
        c.strokePath()
    }
    let tail = gradient([color(0x19162e, 0), color(0x19162e)])
    c.drawLinearGradient(tail, start: CGPoint(x: 625, y: 0), end: CGPoint(x: 980, y: 0),
                         options: .drawsAfterEndLocation)

    // A pair of angled touch marks echo the mouse icon. The leading stroke
    // becomes the drag arrow, with the tips clear of both icon hit areas.
    glow(310, 180, 57, 0xa570ff, 0.22)
    for i in 0...1 {
        let x = 268 + CGFloat(i) * 13
        let h = 4 + CGFloat(i) * 5
        stroke([CGPoint(x: x - h * 0.4, y: 180 + h), CGPoint(x: x + h * 0.4, y: 180 - h)],
               5.5, color(0xc3a5ff, i == 0 ? 0.52 : 0.84))
    }
    stroke([CGPoint(x: 298, y: 180), CGPoint(x: 354, y: 180)], 5, color(0xddccff))
    stroke([CGPoint(x: 338, y: 164), CGPoint(x: 354, y: 180), CGPoint(x: 338, y: 196)], 5, color(0xddccff))

    // Finder uses dark filenames on picture backgrounds.
    for (center, width) in [(158, 176), (462, 126)] {
        let rect = CGRect(x: center - width / 2, y: 236, width: width, height: 26)
        c.addPath(CGPath(roundedRect: rect, cornerWidth: 13, cornerHeight: 13, transform: nil))
        c.setFillColor(color(center == 158 ? 0xe9dfff : 0xddeaff).cgColor)
        c.fillPath()
    }

    func label(_ parts: [(String, Int)], _ font: NSFont, _ y: CGFloat, _ kern: CGFloat) {
        let text = NSMutableAttributedString()
        for (string, tint) in parts {
            text.append(NSAttributedString(string: string, attributes: [
                .font: font, .foregroundColor: color(tint), .kern: kern
            ]))
        }
        text.draw(at: CGPoint(x: round((layoutWidth - text.size().width) / 2), y: y))
    }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: c, flipped: true)
    label([("Better Touch ", 0xf9f8ff), ("Vim", 0xc2a1ff)],
          .systemFont(ofSize: 35, weight: .bold), 28, -1.1)
    label([("왼쪽 앱을 오른쪽 폴더로 드래그하세요", 0xd4d1e8)],
          .systemFont(ofSize: 15, weight: .medium), 80, 0)
    NSGraphicsContext.restoreGraphicsState()

    let url = output.appendingPathComponent("scene-\(scale)x.tiff")
    let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.tiff.identifier as CFString, 1, nil)!
    let options: [CFString: Any] = [
        kCGImagePropertyDPIWidth: 72 * scale, kCGImagePropertyDPIHeight: 72 * scale,
        kCGImagePropertyTIFFDictionary: [kCGImagePropertyTIFFCompression: 5]
    ]
    CGImageDestinationAddImage(dest, c.makeImage()!, options as CFDictionary)
    precondition(CGImageDestinationFinalize(dest))
}

render(1)
render(2)
