import SwiftUI

// Render only the hand-drawn sprites. This gallery contains no live storage information.
@main struct PetGallery {
    static func main() throws {
        // The website uses the app's exact animation frames, one row per mood.
        for kind in PetKind.allCases {
            let sheet = Canvas { context, _ in
                for (row, mood) in PetMood.allCases.enumerated() {
                    for beat in 0..<12 {
                        var cell = context
                        cell.translateBy(x: CGFloat(beat * 40), y: CGFloat(row * 40))
                        PetFrame(kind, mood: mood, beat: beat).draw(
                            in: &cell, size: CGSize(width: 40, height: 40), scale: 1
                        )
                    }
                }
            }.frame(width: 480, height: CGFloat(PetMood.allCases.count * 40))
            try render(sheet, to: "docs/assets/\(kind.rawValue).png", scale: 1)
        }

        let gallery = VStack(spacing: 12) {
            ForEach(PetMood.allCases, id: \.self) { mood in
                HStack(spacing: 24) {
                    ForEach(PetKind.allCases) { kind in
                        PetSprite(kind, mood: mood, animated: false).frame(width: 120, height: 120)
                    }
                }
            }
        }.padding(20).background(Color(red: 0.97, green: 0.97, blue: 0.94))
        try render(gallery, to: ".build/gallery.png", scale: 1)
        let lineup = HStack(spacing: 28) {
            ForEach(PetKind.allCases) { kind in
                VStack(spacing: 10) {
                    PetSprite(kind, mood: .happy, animated: false).frame(width: 120, height: 120)
                    Text(kind.title).font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color(red: 0.13, green: 0.30, blue: 0.28))
                }
            }
        }.padding(.horizontal, 34).padding(.vertical, 18)
            .background(LinearGradient(colors: [Color(red: 0.8, green: 0.93, blue: 0.94),
                                              Color(red: 0.97, green: 0.99, blue: 0.88)],
                                       startPoint: .top, endPoint: .bottom))
            .clipShape(RoundedRectangle(cornerRadius: 20))
        try render(lineup, to: "docs/macy-pets.png", scale: 2)
    }

    private static func render(_ view: some View, to path: String, scale: CGFloat) throws {
        let render = ImageRenderer(content: view.environment(\.displayScale, scale))
        render.scale = scale
        guard let cg = render.cgImage, let png = NSBitmapImageRep(cgImage: cg)
            .representation(using: .png, properties: [:]) else { throw CocoaError(.fileWriteUnknown) }
        try png.write(to: URL(filePath: path))
    }
}
