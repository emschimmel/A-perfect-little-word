import AppKit
import Foundation

guard CommandLine.arguments.count == 2 else {
    fputs("Usage: swift draw-app-icon.swift output.iconset\n", stderr)
    exit(2)
}

let destination = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true)

func color(_ hex: UInt32) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 255) / 255,
            green: CGFloat((hex >> 8) & 255) / 255,
            blue: CGFloat(hex & 255) / 255, alpha: 1)
}

func rectangle(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat,
               _ fill: UInt32, radius: CGFloat = 0) {
    color(fill).setFill()
    NSBezierPath(roundedRect: NSRect(x: x, y: y, width: width, height: height),
                 xRadius: radius, yRadius: radius).fill()
}

func oval(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, _ fill: UInt32) {
    color(fill).setFill()
    NSBezierPath(ovalIn: NSRect(x: x, y: y, width: width, height: height)).fill()
}

func polygon(_ points: [(CGFloat, CGFloat)], _ fill: UInt32) {
    let path = NSBezierPath()
    path.move(to: NSPoint(x: points[0].0, y: points[0].1))
    for point in points.dropFirst() { path.line(to: NSPoint(x: point.0, y: point.1)) }
    path.close()
    color(fill).setFill()
    path.fill()
}

func tree(_ x: CGFloat, _ y: CGFloat, scale: CGFloat) {
    rectangle(x - 13 * scale, y, 26 * scale, 95 * scale, 0x805B40, radius: 7 * scale)
    oval(x - 59 * scale, y + 54 * scale, 118 * scale, 115 * scale, 0x498B6A)
    oval(x - 40 * scale, y + 95 * scale, 81 * scale, 85 * scale, 0x68AB78)
}

func draw() {
    let clip = NSBezierPath(roundedRect: NSRect(x: 50, y: 50, width: 924, height: 924),
                            xRadius: 205, yRadius: 205)
    clip.addClip()
    rectangle(50, 50, 924, 924, 0xA9DCE2)
    oval(702, 755, 116, 116, 0xFFE7A6)
    oval(138, 742, 150, 55, 0xEDF7EF)
    oval(179, 763, 102, 69, 0xEDF7EF)
    oval(282, 800, 116, 44, 0xEDF7EF)
    oval(-130, 180, 1220, 620, 0x8EC69A)
    oval(290, 95, 860, 510, 0x73B284)
    oval(-100, -190, 1250, 570, 0x539E76)

    // Castle on the hill.
    rectangle(570, 420, 230, 265, 0xEEDCC0, radius: 14)
    rectangle(548, 408, 60, 300, 0xF5E7CF, radius: 11)
    rectangle(760, 408, 60, 300, 0xF5E7CF, radius: 11)
    polygon([(533, 703), (578, 770), (623, 703)], 0xB76159)
    polygon([(745, 703), (790, 770), (835, 703)], 0xB76159)
    rectangle(638, 600, 92, 82, 0xF5E7CF, radius: 8)
    polygon([(625, 675), (684, 737), (743, 675)], 0xB76159)
    rectangle(675, 737, 7, 48, 0x805B40)
    polygon([(682, 780), (725, 768), (682, 755)], 0xE9A85F)
    rectangle(595, 548, 26, 54, 0x5C8991, radius: 12)
    rectangle(748, 548, 26, 54, 0x5C8991, radius: 12)
    rectangle(656, 420, 55, 100, 0x987052, radius: 25)

    // Winding lane leading to the foreground cottage.
    polygon([(400, 50), (635, 50), (691, 222), (624, 345), (532, 375),
             (486, 335), (562, 266), (504, 166)], 0xEBD6A8)
    tree(162, 256, scale: 1.0)
    tree(859, 239, scale: 0.9)
    tree(876, 458, scale: 0.65)

    // A little home with a warm window and flower garden.
    rectangle(223, 192, 293, 251, 0xFFF0D5, radius: 18)
    polygon([(190, 423), (370, 568), (550, 423)], 0xBC665E)
    rectangle(245, 431, 45, 93, 0xA95A54, radius: 5)
    rectangle(341, 192, 65, 122, 0xA87350, radius: 26)
    oval(391, 239, 10, 10, 0xF8D38D)
    rectangle(252, 300, 67, 68, 0x72A8AF, radius: 10)
    rectangle(261, 330, 49, 7, 0xFFF0D5)
    rectangle(282, 307, 7, 54, 0xFFF0D5)
    rectangle(427, 300, 57, 68, 0xF5CA79, radius: 10)
    rectangle(452, 307, 7, 54, 0xFFF0D5)
    for (x, y, shade): (CGFloat, CGFloat, UInt32) in [
        (155, 176, 0xF7D788), (193, 139, 0xF2A5A4), (554, 136, 0xF7D788),
        (743, 162, 0xF4A8A4), (800, 118, 0xF7D788)
    ] {
        rectangle(x - 3, y - 16, 6, 21, 0x3E805F, radius: 3)
        oval(x - 11, y, 22, 22, shade)
    }
}

let images: [(String, Int)] = [
    ("icon_16x16.png", 16), ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32), ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128), ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256), ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512), ("icon_512x512@2x.png", 1024)
]

for (name, size) in images {
    guard let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
                                       bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
                                       isPlanar: false, colorSpaceName: .deviceRGB,
                                       bytesPerRow: 0, bitsPerPixel: 0),
          let context = NSGraphicsContext(bitmapImageRep: bitmap) else {
        fatalError("Could not create icon bitmap: \(name)")
    }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    context.cgContext.scaleBy(x: CGFloat(size) / 1024, y: CGFloat(size) / 1024)
    draw()
    NSGraphicsContext.restoreGraphicsState()
    guard let png = bitmap.representation(using: .png, properties: [:]) else {
        fatalError("Could not encode icon: \(name)")
    }
    try png.write(to: destination.appendingPathComponent(name))
}
