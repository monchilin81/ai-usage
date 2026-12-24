// Dibuja el icono de la app: swift Recursos/icono.swift
import AppKit
let dir = "Recursos/AppIcon.iconset"
try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
for (nombre, px) in [16, 32, 128, 256, 512].flatMap({ [("\($0)x\($0)", $0), ("\($0)x\($0)@2x", $0 * 2)] }) {
    let r = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: r)
    let k = CGFloat(px) / 1024
    let caja = NSBezierPath(roundedRect: NSRect(x: 100 * k, y: 100 * k, width: 824 * k, height: 824 * k), xRadius: 185 * k, yRadius: 185 * k)
    NSGradient(starting: NSColor(srgbRed: 0.90, green: 0.52, blue: 0.39, alpha: 1), ending: NSColor(srgbRed: 0.69, green: 0.33, blue: 0.21, alpha: 1))!.draw(in: caja, angle: -90)
    func arco(_ radio: CGFloat, _ parte: CGFloat, _ alfa: CGFloat) {
        let a = NSBezierPath(); a.lineWidth = 78 * k; a.lineCapStyle = .round
        a.appendArc(withCenter: NSPoint(x: 512 * k, y: 512 * k), radius: radio * k, startAngle: 90, endAngle: 90 - 359.9 * parte, clockwise: true)
        NSColor.white.withAlphaComponent(alfa).setStroke(); a.stroke()
    }
    arco(270, 1, 0.25); arco(270, 0.68, 1); arco(150, 1, 0.25); arco(150, 0.4, 1)
    try! r.representation(using: .png, properties: [:])!.write(to: URL(filePath: "\(dir)/icon_\(nombre).png"))
}
