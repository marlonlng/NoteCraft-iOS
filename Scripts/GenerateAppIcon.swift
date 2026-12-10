import AppKit

/// Draws the NoteCraft app icon for iPhone and iPad on a 1024 × 1024 canvas: the Mac icon's artwork without the
/// rounded body and its shadow, filling the whole square, because iOS rounds the corners itself.
func drawIcon(size: CGFloat) -> NSImage {
    let image = NSImage(size: NSSize(width: size, height: size))
    image.lockFocus()
    let transform = NSAffineTransform()
    transform.scale(by: size / 824)
    transform.translateX(by: -100, yBy: -100)
    transform.concat()

    let background = NSGradient(colors: [
        NSColor(srgbRed: 1.00, green: 0.56, blue: 0.36, alpha: 1),
        NSColor(srgbRed: 0.93, green: 0.30, blue: 0.40, alpha: 1)
    ])
    background?.draw(in: NSRect(x: 100, y: 100, width: 824, height: 824), angle: -90)

    let pageRect = NSRect(x: 292, y: 218, width: 440, height: 588)
    let fold: CGFloat = 116
    let page = NSBezierPath()
    page.move(to: NSPoint(x: pageRect.minX + 40, y: pageRect.minY))
    page.line(to: NSPoint(x: pageRect.maxX - 40, y: pageRect.minY))
    page.curve(to: NSPoint(x: pageRect.maxX, y: pageRect.minY + 40), controlPoint1: NSPoint(x: pageRect.maxX - 18, y: pageRect.minY), controlPoint2: NSPoint(x: pageRect.maxX, y: pageRect.minY + 18))
    page.line(to: NSPoint(x: pageRect.maxX, y: pageRect.maxY - fold))
    page.line(to: NSPoint(x: pageRect.maxX - fold, y: pageRect.maxY))
    page.line(to: NSPoint(x: pageRect.minX + 40, y: pageRect.maxY))
    page.curve(to: NSPoint(x: pageRect.minX, y: pageRect.maxY - 40), controlPoint1: NSPoint(x: pageRect.minX + 18, y: pageRect.maxY), controlPoint2: NSPoint(x: pageRect.minX, y: pageRect.maxY - 18))
    page.line(to: NSPoint(x: pageRect.minX, y: pageRect.minY + 40))
    page.curve(to: NSPoint(x: pageRect.minX + 40, y: pageRect.minY), controlPoint1: NSPoint(x: pageRect.minX, y: pageRect.minY + 18), controlPoint2: NSPoint(x: pageRect.minX + 18, y: pageRect.minY))
    page.close()

    NSGraphicsContext.saveGraphicsState()
    let pageShadow = NSShadow()
    pageShadow.shadowColor = NSColor(srgbRed: 0.45, green: 0.08, blue: 0.12, alpha: 0.35)
    pageShadow.shadowBlurRadius = 30
    pageShadow.shadowOffset = NSSize(width: 0, height: -14)
    pageShadow.set()
    NSColor(srgbRed: 0.99, green: 0.98, blue: 0.96, alpha: 1).setFill()
    page.fill()
    NSGraphicsContext.restoreGraphicsState()

    let corner = NSBezierPath()
    corner.move(to: NSPoint(x: pageRect.maxX - fold, y: pageRect.maxY))
    corner.line(to: NSPoint(x: pageRect.maxX - fold, y: pageRect.maxY - fold + 18))
    corner.curve(to: NSPoint(x: pageRect.maxX - fold + 18, y: pageRect.maxY - fold), controlPoint1: NSPoint(x: pageRect.maxX - fold, y: pageRect.maxY - fold + 6), controlPoint2: NSPoint(x: pageRect.maxX - fold + 6, y: pageRect.maxY - fold))
    corner.line(to: NSPoint(x: pageRect.maxX, y: pageRect.maxY - fold))
    corner.close()
    NSColor(srgbRed: 0.90, green: 0.86, blue: 0.82, alpha: 1).setFill()
    corner.fill()

    let ink = NSColor(srgbRed: 0.17, green: 0.18, blue: 0.27, alpha: 1)
    let lines: [(x: CGFloat, width: CGFloat, color: NSColor)] = [
        (350, 232, ink.withAlphaComponent(0.85)),
        (350, 300, NSColor(srgbRed: 0.95, green: 0.38, blue: 0.36, alpha: 1)),
        (402, 222, NSColor(srgbRed: 0.16, green: 0.56, blue: 0.62, alpha: 1)),
        (402, 174, ink.withAlphaComponent(0.45)),
        (350, 132, ink.withAlphaComponent(0.85))
    ]
    var y: CGFloat = 640
    for line in lines {
        let bar = NSBezierPath(roundedRect: NSRect(x: line.x, y: y, width: line.width, height: 30), xRadius: 15, yRadius: 15)
        line.color.setFill()
        bar.fill()
        y -= 78
    }
    let caret = NSBezierPath(roundedRect: NSRect(x: 350 + 132 + 26, y: y + 78 - 14, width: 14, height: 58), xRadius: 7, yRadius: 7)
    NSColor(srgbRed: 0.95, green: 0.38, blue: 0.36, alpha: 1).setFill()
    caret.fill()

    image.unlockFocus()
    return image
}

/// Writes `image` as an opaque PNG with exactly `pixels` × `pixels` pixels; App Store icons must not have alpha.
func writePNG(_ image: NSImage, pixels: Int, to url: URL) throws {
    guard let space = CGColorSpace(name: CGColorSpace.sRGB),
          let context = CGContext(
            data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0, space: space,
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
          ) else { return }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
    NSGraphicsContext.current?.imageInterpolation = .high
    image.draw(in: NSRect(x: 0, y: 0, width: pixels, height: pixels))
    NSGraphicsContext.restoreGraphicsState()
    guard let cgImage = context.makeImage(),
          let destination = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil) else { return }
    CGImageDestinationAddImage(destination, cgImage, nil)
    CGImageDestinationFinalize(destination)
}

let outputFolder = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? "NoteCraft/Resources/Assets.xcassets/AppIcon.appiconset")
try FileManager.default.createDirectory(at: outputFolder, withIntermediateDirectories: true)
try writePNG(drawIcon(size: 1024), pixels: 1024, to: outputFolder.appendingPathComponent("AppIcon.png"))
let contents = """
{
  "images" : [
    { "filename" : "AppIcon.png", "idiom" : "universal", "platform" : "ios", "size" : "1024x1024" }
  ],
  "info" : { "author" : "xcode", "version" : 1 }
}

"""
try contents.write(to: outputFolder.appendingPathComponent("Contents.json"), atomically: true, encoding: .utf8)
print("Wrote the app icon to \(outputFolder.path)")
