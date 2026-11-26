import AppKit
import Foundation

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

func color(hex: UInt32, alpha: CGFloat = 1) -> NSColor {
    let red = CGFloat((hex >> 16) & 0xff) / 255
    let green = CGFloat((hex >> 8) & 0xff) / 255
    let blue = CGFloat(hex & 0xff) / 255
    return NSColor(calibratedRed: red, green: green, blue: blue, alpha: alpha)
}

func lerpColor(_ a: UInt32, _ b: UInt32, t: CGFloat, alpha: CGFloat = 1) -> NSColor {
    let clamped = min(max(t, 0), 1)
    let ar = CGFloat((a >> 16) & 0xff) / 255
    let ag = CGFloat((a >> 8) & 0xff) / 255
    let ab = CGFloat(a & 0xff) / 255
    let br = CGFloat((b >> 16) & 0xff) / 255
    let bg = CGFloat((b >> 8) & 0xff) / 255
    let bb = CGFloat(b & 0xff) / 255
    return NSColor(
        calibratedRed: ar + (br - ar) * clamped,
        green: ag + (bg - ag) * clamped,
        blue: ab + (bb - ab) * clamped,
        alpha: alpha
    )
}

func drawTokenPilotIcon(pixels: Int) throws -> Data {
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixels,
        pixelsHigh: pixels,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else {
        throw NSError(domain: "TokenPilotIcon", code: 1, userInfo: [NSLocalizedDescriptionKey: "Could not create bitmap representation"])
    }

    rep.size = NSSize(width: pixels, height: pixels)
    guard let context = NSGraphicsContext(bitmapImageRep: rep) else {
        throw NSError(domain: "TokenPilotIcon", code: 2, userInfo: [NSLocalizedDescriptionKey: "Could not create graphics context"])
    }

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    context.cgContext.setShouldAntialias(true)
    context.cgContext.setAllowsAntialiasing(true)

    let size = CGFloat(pixels)
    let rect = NSRect(x: 0, y: 0, width: size, height: size)
    let insetRect = rect.insetBy(dx: size * 0.025, dy: size * 0.025)
    let radius = insetRect.width * 0.225
    let outer = NSBezierPath(roundedRect: insetRect, xRadius: radius, yRadius: radius)
    outer.addClip()

    // Deep obsidian-slate precision titanium gradient
    if let gradient = NSGradient(colors: [
        color(hex: 0x181E2B),
        color(hex: 0x0D111A),
        color(hex: 0x090C12)
    ]) {
        gradient.draw(in: outer, angle: -48)
    }

    let center = NSPoint(x: rect.midX, y: rect.midY)

    // Subtle ambient telemetry glow behind upper gauge arc
    if let radial = NSGradient(colors: [
        color(hex: 0x38BDF8, alpha: 0.22),
        color(hex: 0x6366F1, alpha: 0.10),
        color(hex: 0x090C12, alpha: 0.0)
    ]) {
        radial.draw(
            fromCenter: NSPoint(x: center.x - size * 0.04, y: center.y + size * 0.10),
            radius: 0,
            toCenter: NSPoint(x: center.x - size * 0.04, y: center.y + size * 0.10),
            radius: size * 0.46,
            options: []
        )
    }

    // Recessed circular gauge track (270-degree sweep from 225° clockwise to -45°/315°)
    let gaugeRadius = size * 0.305
    let strokeWidth = max(size * 0.072, 1.8)

    let trackPath = NSBezierPath()
    trackPath.appendArc(
        withCenter: center,
        radius: gaugeRadius,
        startAngle: 225,
        endAngle: 315,
        clockwise: true
    )
    trackPath.lineWidth = strokeWidth
    trackPath.lineCapStyle = .round
    color(hex: 0x1E293B, alpha: 0.95).setStroke()
    trackPath.stroke()

    // Inner subtle track groove highlight
    let innerTrackPath = NSBezierPath()
    innerTrackPath.appendArc(
        withCenter: center,
        radius: gaugeRadius,
        startAngle: 225,
        endAngle: 315,
        clockwise: true
    )
    innerTrackPath.lineWidth = max(strokeWidth * 0.35, 0.8)
    innerTrackPath.lineCapStyle = .round
    color(hex: 0x0F172A, alpha: 0.65).setStroke()
    innerTrackPath.stroke()

    // Calibrated tick marks around outer dial perimeter at 64px+
    if pixels >= 64 {
        let tickCount = 9
        let tickOuter = gaugeRadius + strokeWidth * 0.78
        let tickInner = gaugeRadius + strokeWidth * 0.56
        for index in 0..<tickCount {
            let fraction = CGFloat(index) / CGFloat(tickCount - 1)
            let degrees = 225 - fraction * 270
            let radians = degrees * .pi / 180
            let tick = NSBezierPath()
            tick.move(to: NSPoint(x: center.x + cos(radians) * tickInner, y: center.y + sin(radians) * tickInner))
            tick.line(to: NSPoint(x: center.x + cos(radians) * tickOuter, y: center.y + sin(radians) * tickOuter))
            tick.lineWidth = index % 2 == 0 ? max(size * 0.013, 1.0) : max(size * 0.008, 0.7)
            tick.lineCapStyle = .round
            let alpha: CGFloat = fraction <= 0.74 ? 0.55 : 0.22
            color(hex: 0xCBD5E1, alpha: alpha).setStroke()
            tick.stroke()
        }
    }

    // Active telemetry arc (~72% of 270° = 195° sweep from 225° clockwise to 30°)
    let segments = 56
    let startDeg: CGFloat = 225
    let endDeg: CGFloat = 30
    let stepDeg = (startDeg - endDeg) / CGFloat(segments)
    for i in 0..<segments {
        let t0 = CGFloat(i) / CGFloat(segments)
        let a0 = startDeg - CGFloat(i) * stepDeg + (i > 0 ? 0.8 : 0)
        let a1 = startDeg - CGFloat(i + 1) * stepDeg
        let segColor: NSColor = t0 < 0.5
            ? lerpColor(0x38BDF8, 0x6366F1, t: t0 * 2)
            : lerpColor(0x6366F1, 0x818CF8, t: (t0 - 0.5) * 2)
        let segPath = NSBezierPath()
        segPath.appendArc(withCenter: center, radius: gaugeRadius, startAngle: a0, endAngle: a1, clockwise: true)
        segPath.lineWidth = strokeWidth
        segPath.lineCapStyle = (i == 0 || i == segments - 1) ? .round : .butt
        segColor.setStroke()
        segPath.stroke()
    }

    // Bright tip beacon on the active arc end (30°)
    let tipRad = endDeg * .pi / 180
    let tipCenter = NSPoint(x: center.x + cos(tipRad) * gaugeRadius, y: center.y + sin(tipRad) * gaugeRadius)
    let tipRadius = strokeWidth * 0.28
    color(hex: 0xE0F2FE, alpha: 0.95).setFill()
    NSBezierPath(
        ovalIn: NSRect(x: tipCenter.x - tipRadius, y: tipCenter.y - tipRadius, width: tipRadius * 2, height: tipRadius * 2)
    ).fill()

    // Centered geometric 4-point AI spark / cockpit reticle emblem
    let sparkOuter = size * 0.165
    let sparkInner = size * 0.036
    let spark = NSBezierPath()
    spark.move(to: NSPoint(x: center.x, y: center.y + sparkOuter))
    spark.curve(
        to: NSPoint(x: center.x + sparkOuter, y: center.y),
        controlPoint1: NSPoint(x: center.x + sparkInner * 0.25, y: center.y + sparkInner),
        controlPoint2: NSPoint(x: center.x + sparkInner, y: center.y + sparkInner * 0.25)
    )
    spark.curve(
        to: NSPoint(x: center.x, y: center.y - sparkOuter),
        controlPoint1: NSPoint(x: center.x + sparkInner, y: center.y - sparkInner * 0.25),
        controlPoint2: NSPoint(x: center.x + sparkInner * 0.25, y: center.y - sparkInner)
    )
    spark.curve(
        to: NSPoint(x: center.x - sparkOuter, y: center.y),
        controlPoint1: NSPoint(x: center.x - sparkInner * 0.25, y: center.y - sparkInner),
        controlPoint2: NSPoint(x: center.x - sparkInner, y: center.y - sparkInner * 0.25)
    )
    spark.curve(
        to: NSPoint(x: center.x, y: center.y + sparkOuter),
        controlPoint1: NSPoint(x: center.x - sparkInner, y: center.y + sparkInner * 0.25),
        controlPoint2: NSPoint(x: center.x - sparkInner * 0.25, y: center.y + sparkInner)
    )
    spark.close()
    color(hex: 0xF8FAFC, alpha: 0.96).setFill()
    spark.fill()

    // Subtle glass outer precision border
    let highlightRect = insetRect.insetBy(dx: size * 0.008, dy: size * 0.008)
    let border = NSBezierPath(roundedRect: highlightRect, xRadius: radius * 0.96, yRadius: radius * 0.96)
    border.lineWidth = max(size * 0.012, 1.0)
    color(hex: 0x94A3B8, alpha: 0.22).setStroke()
    border.stroke()

    NSGraphicsContext.restoreGraphicsState()

    guard let data = rep.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "TokenPilotIcon", code: 3, userInfo: [NSLocalizedDescriptionKey: "Could not encode PNG"])
    }
    return data
}

try FileManager.default.createDirectory(at: appIconDir, withIntermediateDirectories: true)
if FileManager.default.fileExists(atPath: iconsetDir.path) {
    try FileManager.default.removeItem(at: iconsetDir)
}
try FileManager.default.createDirectory(at: iconsetDir, withIntermediateDirectories: true)

for spec in specs {
    let data = try drawTokenPilotIcon(pixels: spec.pixels)
    try data.write(to: appIconDir.appendingPathComponent(spec.filename), options: .atomic)
    try data.write(to: iconsetDir.appendingPathComponent(spec.filename), options: .atomic)
}

let headerMarkData = try drawTokenPilotIcon(pixels: 256)
try FileManager.default.createDirectory(at: outputHeaderMark.deletingLastPathComponent(), withIntermediateDirectories: true)
try headerMarkData.write(to: outputHeaderMark, options: .atomic)

let process = Process()
process.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
process.arguments = ["-c", "icns", iconsetDir.path, "-o", outputICNS.path]
try process.run()
process.waitUntilExit()
if process.terminationStatus != 0 {
    throw NSError(domain: "TokenPilotIcon", code: Int(process.terminationStatus), userInfo: [NSLocalizedDescriptionKey: "iconutil failed"])
}

print("Generated TokenPilot app icons, header mark, and icns at \(appIconDir.path)")
