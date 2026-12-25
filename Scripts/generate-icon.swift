import AppKit
import CoreGraphics

func drawSquirclePath(in rect: CGRect, radius: CGFloat) -> CGPath {
    let path = CGMutablePath()
    let minX = rect.minX
    let maxX = rect.maxX
    let minY = rect.minY
    let maxY = rect.maxY
    let r = radius
    let k: CGFloat = 0.55228475 * 1.12

    path.move(to: CGPoint(x: minX + r, y: minY))
    path.addLine(to: CGPoint(x: maxX - r, y: minY))
    path.addCurve(
        to: CGPoint(x: maxX, y: minY + r),
        control1: CGPoint(x: maxX - r * (1 - k), y: minY),
        control2: CGPoint(x: maxX, y: minY + r * (1 - k))
    )
    path.addLine(to: CGPoint(x: maxX, y: maxY - r))
    path.addCurve(
        to: CGPoint(x: maxX - r, y: maxY),
        control1: CGPoint(x: maxX, y: maxY - r * (1 - k)),
        control2: CGPoint(x: maxX - r * (1 - k), y: maxY)
    )
    path.addLine(to: CGPoint(x: minX + r, y: maxY))
    path.addCurve(
        to: CGPoint(x: minX, y: maxY - r),
        control1: CGPoint(x: minX + r * (1 - k), y: maxY),
        control2: CGPoint(x: minX, y: maxY - r * (1 - k))
    )
    path.addLine(to: CGPoint(x: minX, y: minY + r))
    path.addCurve(
        to: CGPoint(x: minX + r, y: minY),
        control1: CGPoint(x: minX, y: minY + r * (1 - k)),
        control2: CGPoint(x: minX + r * (1 - k), y: minY)
    )
    path.closeSubpath()
    return path
}

func drawFourPointStar(center: CGPoint, outerRadius: CGFloat, innerRadius: CGFloat) -> CGPath {
    let path = CGMutablePath()
    let top = CGPoint(x: center.x, y: center.y + outerRadius)
    let right = CGPoint(x: center.x + outerRadius, y: center.y)
    let bottom = CGPoint(x: center.x, y: center.y - outerRadius)
    let left = CGPoint(x: center.x - outerRadius, y: center.y)

    path.move(to: top)
    path.addQuadCurve(to: right, control: CGPoint(x: center.x + innerRadius, y: center.y + innerRadius))
    path.addQuadCurve(to: bottom, control: CGPoint(x: center.x + innerRadius, y: center.y - innerRadius))
    path.addQuadCurve(to: left, control: CGPoint(x: center.x - innerRadius, y: center.y - innerRadius))
    path.addQuadCurve(to: top, control: CGPoint(x: center.x - innerRadius, y: center.y + innerRadius))
    path.closeSubpath()
    return path
}

func renderIconToCGImage(pixelSize: Int) -> CGImage {
    let s = CGFloat(pixelSize)
    let cs = CGColorSpaceCreateDeviceRGB()
    guard let ctx = CGContext(
        data: nil,
        width: pixelSize,
        height: pixelSize,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: cs,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else {
        fatalError("Failed to create CGContext")
    }

    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)

    let inset = s * 0.09765625
    let bodyRect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let cornerRadius = bodyRect.width * 0.225
    let squircle = drawSquirclePath(in: bodyRect, radius: cornerRadius)

    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -s * 0.015),
        blur: s * 0.028,
        color: CGColor(colorSpace: cs, components: [0, 0, 0, 0.36])!
    )
    ctx.addPath(squircle)
    ctx.setFillColor(CGColor(colorSpace: cs, components: [0.11, 0.106, 0.10, 1.0])!)
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(squircle)
    ctx.clip()

    let bgColors = [
        CGColor(colorSpace: cs, components: [0.168, 0.163, 0.153, 1.0])!,
        CGColor(colorSpace: cs, components: [0.104, 0.101, 0.096, 1.0])!
    ] as CFArray
    if let bgGrad = CGGradient(colorsSpace: cs, colors: bgColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            bgGrad,
            start: CGPoint(x: s * 0.5, y: bodyRect.maxY),
            end: CGPoint(x: s * 0.5, y: bodyRect.minY),
            options: []
        )
    }

    let glowCenter = CGPoint(x: s * 0.52, y: s * 0.55)
    let glowColors = [
        CGColor(colorSpace: cs, components: [0.87, 0.48, 0.34, 0.11])!,
        CGColor(colorSpace: cs, components: [0.87, 0.48, 0.34, 0.0])!
    ] as CFArray
    if let glowGrad = CGGradient(colorsSpace: cs, colors: glowColors, locations: [0.0, 1.0]) {
        ctx.drawRadialGradient(
            glowGrad,
            startCenter: glowCenter,
            startRadius: 0,
            endCenter: glowCenter,
            endRadius: bodyRect.width * 0.48,
            options: []
        )
    }

    ctx.saveGState()
    ctx.translateBy(x: s * 0.495, y: s * 0.525)
    ctx.rotate(by: -CGFloat.pi * 0.22)

    let nibH = bodyRect.height * 0.58
    let nibW = bodyRect.width * 0.275
    let tipY = nibH * 0.56
    let shoulderY = nibH * 0.02
    let baseY = -nibH * 0.34
    let shoulderX = nibW * 0.50
    let baseX = nibW * 0.26

    let nibPath = CGMutablePath()
    nibPath.move(to: CGPoint(x: 0, y: tipY))
    nibPath.addCurve(
        to: CGPoint(x: shoulderX, y: shoulderY),
        control1: CGPoint(x: nibW * 0.15, y: nibH * 0.34),
        control2: CGPoint(x: nibW * 0.38, y: nibH * 0.16)
    )
    nibPath.addCurve(
        to: CGPoint(x: baseX, y: baseY),
        control1: CGPoint(x: nibW * 0.46, y: -nibH * 0.12),
        control2: CGPoint(x: nibW * 0.34, y: -nibH * 0.24)
    )
    nibPath.addLine(to: CGPoint(x: -baseX, y: baseY))
    nibPath.addCurve(
        to: CGPoint(x: -shoulderX, y: shoulderY),
        control1: CGPoint(x: -nibW * 0.34, y: -nibH * 0.24),
        control2: CGPoint(x: -nibW * 0.46, y: -nibH * 0.12)
    )
    nibPath.addCurve(
        to: CGPoint(x: 0, y: tipY),
        control1: CGPoint(x: -nibW * 0.38, y: nibH * 0.16),
        control2: CGPoint(x: -nibW * 0.15, y: nibH * 0.34)
    )
    nibPath.closeSubpath()

    let baseGap = nibH * 0.044
    let baseH = nibH * 0.092
    let collarW = baseX * 2.15
    let collarRect = CGRect(
        x: -collarW * 0.5,
        y: baseY - baseGap - baseH,
        width: collarW,
        height: baseH
    )
    let collarPath = CGPath(
        roundedRect: collarRect,
        cornerWidth: baseH * 0.36,
        cornerHeight: baseH * 0.36,
        transform: nil
    )

    let orangeColors = [
        CGColor(colorSpace: cs, components: [0.945, 0.580, 0.412, 1.0])!,
        CGColor(colorSpace: cs, components: [0.855, 0.467, 0.341, 1.0])!,
        CGColor(colorSpace: cs, components: [0.745, 0.357, 0.243, 1.0])!
    ] as CFArray

    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -s * 0.012),
        blur: s * 0.026,
        color: CGColor(colorSpace: cs, components: [0, 0, 0, 0.34])!
    )
    ctx.addPath(nibPath)
    ctx.setFillColor(CGColor(colorSpace: cs, components: [0.855, 0.467, 0.341, 1.0])!)
    ctx.fillPath()
    ctx.addPath(collarPath)
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(nibPath)
    ctx.clip()
    if let orangeGrad = CGGradient(colorsSpace: cs, colors: orangeColors, locations: [0.0, 0.52, 1.0]) {
        ctx.drawLinearGradient(
            orangeGrad,
            start: CGPoint(x: -nibW * 0.3, y: tipY),
            end: CGPoint(x: nibW * 0.35, y: baseY),
            options: []
        )
    }

    let slitWidth = nibW * 0.055
    let holeRadius = nibW * 0.108
    let holeCenter = CGPoint(x: 0, y: nibH * 0.035)
    let darkInk = CGColor(colorSpace: cs, components: [0.130, 0.126, 0.119, 1.0])!
    ctx.setFillColor(darkInk)
    ctx.fill(CGRect(
        x: -slitWidth * 0.5,
        y: holeCenter.y,
        width: slitWidth,
        height: tipY - holeCenter.y + 2
    ))
    ctx.fillEllipse(in: CGRect(
        x: holeCenter.x - holeRadius,
        y: holeCenter.y - holeRadius,
        width: holeRadius * 2,
        height: holeRadius * 2
    ))
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(collarPath)
    ctx.clip()
    if let orangeGrad = CGGradient(colorsSpace: cs, colors: orangeColors, locations: [0.0, 0.5, 1.0]) {
        ctx.drawLinearGradient(
            orangeGrad,
            start: CGPoint(x: -collarW * 0.5, y: collarRect.maxY),
            end: CGPoint(x: collarW * 0.5, y: collarRect.minY),
            options: []
        )
    }
    ctx.restoreGState()

    ctx.restoreGState()

    let cream = CGColor(colorSpace: cs, components: [0.895, 0.882, 0.855, 1.0])!
    ctx.setFillColor(cream)
    let starCenter = CGPoint(x: bodyRect.maxX - bodyRect.width * 0.185, y: bodyRect.maxY - bodyRect.height * 0.185)
    let starPath = drawFourPointStar(
        center: starCenter,
        outerRadius: bodyRect.width * 0.095,
        innerRadius: bodyRect.width * 0.013
    )
    ctx.addPath(starPath)
    ctx.fillPath()

    let hashOriginX = bodyRect.minX + bodyRect.width * 0.12
    let hashOriginY = bodyRect.minY + bodyRect.height * 0.128
    let hashSize = bodyRect.width * 0.108
    let strokeW = bodyRect.width * 0.020
    let skew = hashSize * 0.17

    ctx.saveGState()
    ctx.setStrokeColor(cream)
    ctx.setLineWidth(strokeW)
    ctx.setLineCap(.butt)

    ctx.move(to: CGPoint(x: hashOriginX + hashSize * 0.30 - skew * 0.5, y: hashOriginY))
    ctx.addLine(to: CGPoint(x: hashOriginX + hashSize * 0.30 + skew * 0.5, y: hashOriginY + hashSize))
    ctx.move(to: CGPoint(x: hashOriginX + hashSize * 0.72 - skew * 0.5, y: hashOriginY))
    ctx.addLine(to: CGPoint(x: hashOriginX + hashSize * 0.72 + skew * 0.5, y: hashOriginY + hashSize))
    ctx.move(to: CGPoint(x: hashOriginX + hashSize * 0.04, y: hashOriginY + hashSize * 0.32))
    ctx.addLine(to: CGPoint(x: hashOriginX + hashSize * 0.96, y: hashOriginY + hashSize * 0.32))
    ctx.move(to: CGPoint(x: hashOriginX + hashSize * 0.08, y: hashOriginY + hashSize * 0.69))
    ctx.addLine(to: CGPoint(x: hashOriginX + hashSize * 1.00, y: hashOriginY + hashSize * 0.69))
    ctx.strokePath()

    let underscoreX = hashOriginX + hashSize * 1.15
    let underscoreW = hashSize * 0.78
    ctx.setFillColor(cream)
    ctx.fill(CGRect(x: underscoreX, y: hashOriginY, width: underscoreW, height: strokeW))
    ctx.restoreGState()

    ctx.addPath(squircle)
    ctx.setStrokeColor(CGColor(colorSpace: cs, components: [1, 1, 1, 0.08])!)
    ctx.setLineWidth(max(1.0, s * 0.0022))
    ctx.strokePath()

    ctx.restoreGState()
    return ctx.makeImage()!
}

func savePNG(_ cgImage: CGImage, to url: URL, pointSize: Int) throws {
    let rep = NSBitmapImageRep(cgImage: cgImage)
    rep.size = NSSize(width: pointSize, height: pointSize)
    guard let data = rep.representation(using: .png, properties: [:]) else {
        fatalError("Failed to encode PNG")
    }
    try data.write(to: url)
}

let args = CommandLine.arguments
let outIconsetDir = URL(fileURLWithPath: args.count > 1 ? args[1] : "build/MyWrite.iconset")
let fm = FileManager.default
try? fm.removeItem(at: outIconsetDir)
try fm.createDirectory(at: outIconsetDir, withIntermediateDirectories: true)

let specs: [(String, Int, Int)] = [
    ("icon_16x16.png", 16, 16),
    ("icon_16x16@2x.png", 32, 16),
    ("icon_32x32.png", 32, 32),
    ("icon_32x32@2x.png", 64, 32),
    ("icon_128x128.png", 128, 128),
    ("icon_128x128@2x.png", 256, 128),
    ("icon_256x256.png", 256, 256),
    ("icon_256x256@2x.png", 512, 256),
    ("icon_512x512.png", 512, 512),
    ("icon_512x512@2x.png", 1024, 512)
]

for (filename, px, pt) in specs {
    let cg = renderIconToCGImage(pixelSize: px)
    try savePNG(cg, to: outIconsetDir.appendingPathComponent(filename), pointSize: pt)
}

print("Generated iconset at \(outIconsetDir.path)")
