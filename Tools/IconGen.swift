// Draws the Bus Rush app icon (1024×1024, no transparency) with CoreGraphics.
// Run:  swift Tools/IconGen.swift BusRush/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let size = 1024
let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "AppIcon-1024.png"
let cs = CGColorSpaceCreateDeviceRGB()
guard let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: cs,
                          bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { fatalError("no context") }

func rgb(_ hex: Int, _ a: CGFloat = 1) -> CGColor {
    CGColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}

func rounded(_ r: CGRect, _ radius: CGFloat) -> CGPath {
    CGPath(roundedRect: r, cornerWidth: radius, cornerHeight: radius, transform: nil)
}

func fill(_ path: CGPath, _ color: CGColor) {
    ctx.addPath(path)
    ctx.setFillColor(color)
    ctx.fillPath()
}

func gradientFill(_ path: CGPath, _ colors: [CGColor], from: CGPoint, to: CGPoint) {
    ctx.saveGState()
    ctx.addPath(path)
    ctx.clip()
    let g = CGGradient(colorsSpace: cs, colors: colors as CFArray, locations: nil)!
    ctx.drawLinearGradient(g, start: from, end: to, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    ctx.restoreGState()
}

// CoreGraphics origin is bottom-left.
let full = CGRect(x: 0, y: 0, width: size, height: size)
gradientFill(CGPath(rect: full, transform: nil), [rgb(0x5C_B8_FF), rgb(0x8C_66_FA)], from: CGPoint(x: 0, y: 1024), to: CGPoint(x: 1024, y: 0))

// Sun glow
let glow = CGGradient(colorsSpace: cs, colors: [rgb(0xFF_FF_FF, 0.35), rgb(0xFF_FF_FF, 0)] as CFArray, locations: [0, 1])!
ctx.drawRadialGradient(glow, startCenter: CGPoint(x: 760, y: 800), startRadius: 0, endCenter: CGPoint(x: 760, y: 800), endRadius: 420, options: [])

// Road
fill(rounded(CGRect(x: -40, y: 90, width: 1104, height: 230), 40), rgb(0x3E_44_5C))
for i in 0..<6 {
    fill(rounded(CGRect(x: 40 + i * 190, y: 196, width: 110, height: 18), 9), rgb(0xFF_DD_66))
}

// Speed lines
for (i, y) in [520, 600, 680].enumerated() {
    fill(rounded(CGRect(x: 70 + i * 30, y: y, width: 170 - i * 30, height: 26), 13), rgb(0xFF_FF_FF, 0.8))
}

// Bus body (front view, leaning forward slightly)
ctx.saveGState()
ctx.translateBy(x: 590, y: 520)
ctx.rotate(by: -0.04)
let body = CGRect(x: -300, y: -300, width: 600, height: 620)
// shadow
fill(rounded(body.offsetBy(dx: 18, dy: -26), 110), rgb(0x1A_1E_40, 0.35))
gradientFill(rounded(body, 110), [rgb(0xFF_D9_3B), rgb(0xF6_A5_1A)], from: CGPoint(x: 0, y: 320), to: CGPoint(x: 0, y: -300))
// roof stripe + sign
fill(rounded(CGRect(x: -230, y: 220, width: 460, height: 64), 30), rgb(0x2B_2F_4A))
fill(rounded(CGRect(x: -200, y: 234, width: 400, height: 36), 18), rgb(0x7D_F0_B0))
// windscreen
gradientFill(rounded(CGRect(x: -250, y: -10, width: 500, height: 210), 50), [rgb(0x9F_E1_FF), rgb(0x3F_7F_D8)], from: CGPoint(x: 0, y: 200), to: CGPoint(x: 0, y: -10))
// windscreen shine
ctx.saveGState()
ctx.addPath(rounded(CGRect(x: -250, y: -10, width: 500, height: 210), 50))
ctx.clip()
ctx.setFillColor(rgb(0xFF_FF_FF, 0.35))
ctx.move(to: CGPoint(x: -160, y: 220)); ctx.addLine(to: CGPoint(x: -60, y: 220)); ctx.addLine(to: CGPoint(x: -200, y: -20)); ctx.addLine(to: CGPoint(x: -300, y: -20))
ctx.fillPath()
ctx.restoreGState()
// passengers in the windscreen (coloured heads)
let heads: [(CGFloat, Int)] = [(-150, 0xE8_3B_4A), (0, 0x45_C1_4E), (150, 0x8E_52_E0)]
for (x, c) in heads {
    fill(CGPath(ellipseIn: CGRect(x: x - 52, y: -10, width: 104, height: 120), transform: nil), rgb(c))
    fill(CGPath(ellipseIn: CGRect(x: x - 40, y: 70, width: 80, height: 80), transform: nil), rgb(0xF6_D2_B5))
    fill(CGPath(ellipseIn: CGRect(x: x - 20, y: 100, width: 12, height: 16), transform: nil), rgb(0x2A_22_33))
    fill(CGPath(ellipseIn: CGRect(x: x + 8, y: 100, width: 12, height: 16), transform: nil), rgb(0x2A_22_33))
}
// grille band
fill(rounded(CGRect(x: -250, y: -120, width: 500, height: 70), 30), rgb(0xE0_8A_10))
// headlights
for x in [-200, 140] as [CGFloat] {
    fill(CGPath(ellipseIn: CGRect(x: x, y: -230, width: 70, height: 70), transform: nil), rgb(0xFF_FF_FF))
    fill(CGPath(ellipseIn: CGRect(x: x + 12, y: -218, width: 46, height: 46), transform: nil), rgb(0xFF_F2_A0))
}
// bumper
fill(rounded(CGRect(x: -280, y: -300, width: 560, height: 50), 25), rgb(0x2B_2F_4A))
// wheels
fill(rounded(CGRect(x: -250, y: -360, width: 110, height: 90), 30), rgb(0x22_24_36))
fill(rounded(CGRect(x: 140, y: -360, width: 110, height: 90), 30), rgb(0x22_24_36))
ctx.restoreGState()

guard let image = ctx.makeImage(),
      let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: out) as CFURL, UTType.png.identifier as CFString, 1, nil) else {
    fatalError("could not write \(out)")
}
CGImageDestinationAddImage(dest, image, nil)
CGImageDestinationFinalize(dest)
print("wrote \(out)")
