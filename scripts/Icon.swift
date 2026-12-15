import SwiftUI

@main struct MakeIcon {
    @MainActor static func main() throws {
        let folder = URL(filePath: CommandLine.arguments[1], directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let tile = RoundedRectangle(cornerRadius: 94, style: .continuous)
        let icon = ZStack {
            tile.fill(LinearGradient(colors: [Color(red: 0.84, green: 1, blue: 0.93),
                                               Color(red: 0.40, green: 0.80, blue: 0.67)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(tile.strokeBorder(.white.opacity(0.5), lineWidth: 5))
                .frame(width: 416, height: 416).shadow(color: .black.opacity(0.18), radius: 12, y: 8)
            PetSprite(.kitten, mood: .happy, animated: false).frame(width: 360, height: 360)
        }.frame(width: 512, height: 512)
        for points in [16, 32, 128, 256, 512] {
            for factor in [1, 2] {
                let render = ImageRenderer(content: icon.environment(\.displayScale, 2))
                render.scale = CGFloat(points * factor) / 512
                guard let cg = render.cgImage, let png = NSBitmapImageRep(cgImage: cg)
                    .representation(using: .png, properties: [:]) else { throw CocoaError(.fileWriteUnknown) }
                let suffix = factor == 2 ? "@2x" : ""
                try png.write(to: folder.appending(path: "icon_\(points)x\(points)\(suffix).png"))
            }
        }
    }
}
