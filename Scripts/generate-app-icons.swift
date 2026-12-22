import AppKit
import SwiftUI

let projectRoot = URL(fileURLWithPath: FileManager.default.currentDirectoryPath, isDirectory: true)
let appIconDir = projectRoot.appendingPathComponent("Resources/Assets.xcassets/AppIcon.appiconset", isDirectory: true)
let iconsetDir = projectRoot.appendingPathComponent(".build/TokenPilot.iconset", isDirectory: true)
let outputICNS = projectRoot.appendingPathComponent("Resources/TokenPilot.icns")
let outputHeaderMark = projectRoot.appendingPathComponent("Sources/TokenApp/Resources/TokenPilotMark.png")

let specs: [(pixels: Int, filename: String)] = [
    (16, "icon_16x16.png"),
    (32, "icon_16x16@2x.png"),
    (32, "icon_32x32.png"),
    (64, "icon_32x32@2x.png"),
    (128, "icon_128x128.png"),
    (256, "icon_128x128@2x.png"),
    (256, "icon_256x256.png"),
    (512, "icon_256x256@2x.png"),
    (512, "icon_512x512.png"),
    (1024, "icon_512x512@2x.png")
]

func color(_ hex: UInt32) -> NSColor {
    NSColor(
        srgbRed: CGFloat((hex >> 16) & 0xff) / 255,
        green: CGFloat((hex >> 8) & 0xff) / 255,
        blue: CGFloat(hex & 0xff) / 255,
        alpha: 1
    )
}

let plateColor = color(0xE9E9EC)
let filledColor = color(0x1C1C1E)
let emptyColor = color(0xBFBFC5)
let nowColor = color(0xDB3B40)

/// The mark is the ruler from the top of the popover: five cells of a limit window, the ones still
/// left filled in, and a line for where the clock is. Everything lands on whole pixels, so the small
/// sizes are drawn for their size instead of scaled down from the big one.
func drawIcon(pixels: Int) throws -> Data {
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    ), let context = NSGraphicsContext(bitmapImageRep: rep) else {
        throw NSError(domain: "TokenPilotIcon", code: 1, userInfo: [NSLocalizedDescriptionKey: "Could not create a bitmap"])
    }
    NSGraphicsContext.saveGraphicsState()
    defer { NSGraphicsContext.restoreGraphicsState() }
    NSGraphicsContext.current = context
    let cg = context.cgContext

    let scale = CGFloat(pixels) / 1024
    func whole(_ units: CGFloat) -> CGFloat { max(1, (units * scale).rounded()) }
    func even(_ units: CGFloat) -> CGFloat { max(2, (units * scale / 2).rounded() * 2) }
    let size = CGFloat(pixels)

    // Apple's macOS grid: an 824-point plate on a 1024-point canvas.
    let small = pixels <= 16
    let margin = small ? 1 : whole(100)
    let plate = CGRect(x: margin, y: margin, width: size - margin * 2, height: size - margin * 2)
    cg.addPath(RoundedRectangle(cornerRadius: plate.width * 0.225, style: .continuous).path(in: plate).cgPath)
    cg.setFillColor(plateColor.cgColor)
    cg.fillPath()

    // Five cells do not fit in 16 pixels, three do.
    let cells = small ? 3 : 5
    let filled = small ? 1 : 2
    let lineAfter = small ? 2 : 3
    let cell = small ? 2 : whole(92)
    let gap = whole(24)
    let cellHeight = small ? 6 : even(300)
    let lineHeight = small ? 10 : even(480)
    var line = whole(28)
    let withoutLine = cell * CGFloat(cells) + gap * CGFloat(cells)
    if Int(withoutLine + line) % 2 != pixels % 2 { line += 1 }

    var x = (size - withoutLine - line) / 2
    func bar(_ width: CGFloat, _ height: CGFloat, _ radius: CGFloat, _ fill: NSColor) {
        let rect = CGRect(x: x, y: (size - height) / 2, width: width, height: height)
        cg.addPath(CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil))
        cg.setFillColor(fill.cgColor)
        cg.fillPath()
        x += width + gap
    }
    for index in 0..<cells {
        if index == lineAfter { bar(line, lineHeight, 0, nowColor) }
        bar(cell, cellHeight, pixels < 64 ? 0 : 12 * scale, index < filled ? filledColor : emptyColor)
    }

    guard let data = rep.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "TokenPilotIcon", code: 2, userInfo: [NSLocalizedDescriptionKey: "Could not encode PNG"])
    }
    return data
}

try FileManager.default.createDirectory(at: appIconDir, withIntermediateDirectories: true)
if FileManager.default.fileExists(atPath: iconsetDir.path) {
    try FileManager.default.removeItem(at: iconsetDir)
}
try FileManager.default.createDirectory(at: iconsetDir, withIntermediateDirectories: true)

for spec in specs {
    let data = try drawIcon(pixels: spec.pixels)
    try data.write(to: appIconDir.appendingPathComponent(spec.filename), options: .atomic)
    try data.write(to: iconsetDir.appendingPathComponent(spec.filename), options: .atomic)
}
try drawIcon(pixels: 256).write(to: outputHeaderMark, options: .atomic)

let process = Process()
process.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
process.arguments = ["-c", "icns", iconsetDir.path, "-o", outputICNS.path]
try process.run()
process.waitUntilExit()
if process.terminationStatus != 0 {
    throw NSError(domain: "TokenPilotIcon", code: Int(process.terminationStatus), userInfo: [NSLocalizedDescriptionKey: "iconutil failed"])
}

print("Generated the app icons, the header mark and the icns")
