import SwiftUI
import StorageKit

extension Color {
    nonisolated init(hex value: Int) {
        self.init(red: Double(value >> 16) / 255, green: Double(value >> 8 & 255) / 255,
                  blue: Double(value & 255) / 255)
    }
}

struct Palette {
    let dark: Bool
    var paper: Color { Color(hex: dark ? 0x20272b : 0xf8f8f4) }
    var surface: Color { Color(hex: dark ? 0x2e373a : 0xffffff) }
    var ink: Color { Color(hex: dark ? 0xfaf8ef : 0x24383a) }
    var sub: Color { Color(hex: dark ? 0xbac6c4 : 0x586768) }
    var green: Color { Color(hex: dark ? 0x7ae0c2 : 0x08725f) }
    var saffron: Color { Color(hex: dark ? 0xffbd87 : 0xa14e17) }
    var line: Color { ink.opacity(0.10) }
}

struct Meadow: View {
    @Environment(\.colorScheme) private var scheme
    let model: Model
    var staticPet = false
    private var dark: Bool { scheme == .dark }
    private var ink: Color { Color(hex: dark ? 0xf8fcfb : 0x164637) }
    var body: some View {
        ZStack(alignment: .leading) {
            LinearGradient(colors: dark ? [Color(hex: 0x23395b), Color(hex: 0x354e59)] :
                            [Color(hex: 0xc5ebed), Color(hex: 0xf8fae0)], startPoint: .top, endPoint: .bottom)
            Landscape(dark: dark)
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: "internaldrive.fill")
                    Text("Mac storage")
                }.font(.system(size: 12, weight: .semibold, design: .rounded))
                if let capacity = model.capacity {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(sizeText(capacity.free)).font(.system(size: 32, weight: .bold, design: .rounded))
                            .monospacedDigit().minimumScaleFactor(0.7)
                        Text("free").font(.system(size: 17, weight: .medium, design: .rounded))
                    }.lineLimit(1)
                    let usage = 1 - Double(capacity.free) / Double(capacity.total)
                    GeometryReader { geo in
                        Capsule().fill(ink.opacity(0.15))
                        Capsule().fill(Color(hex: model.low ? 0xe18050 : 0x359678))
                            .frame(width: geo.size.width * usage)
                    }.frame(width: 178, height: 7)
                    Text("\(usage.formatted(.percent.precision(.fractionLength(0)))) of \(sizeText(capacity.total)) used")
                        .font(.system(size: 12, weight: .medium))
                } else {
                    Text("Capacity unavailable").font(.headline)
                }
            }.foregroundStyle(ink).padding(.leading, 20).padding(.bottom, 17)
                .frame(maxWidth: 236, alignment: .leading)
            HStack {
                Spacer()
                Button { model.wake(greet: true) } label: {
                    PetSprite(model.pet, mood: model.mood, animated: !staticPet && model.animations)
                        .frame(width: 100, height: 100)
                        .contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityLabel("Pet Macy the \(model.pet.title)")
            }.padding(.trailing, 28).padding(.top, 18)
        }
        .frame(height: 146).clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 17, style: .continuous).strokeBorder(ink.opacity(0.08)))
    }
}

private struct Landscape: View {
    let dark: Bool
    var body: some View {
        let night = dark
        Canvas { ctx, size in
            let w = Int(size.width / 2), h = Int(size.height / 2)
            func rect(_ x: Int, _ y: Int, _ width: Int, _ height: Int, _ color: Int) {
                ctx.fill(Path(CGRect(x: 2*x, y: 2*y, width: 2*width, height: 2*height)), with: .color(Color(hex: color)))
            }
            func cloud(_ x: Int, _ y: Int) {
                let light = night ? 0x42617a : 0xfbfff6
                let shade = night ? 0x395770 : 0xd3efef
                rect(x+2,y+5,26,3,shade)
                rect(x,y+4,29,2,light)
                rect(x+4,y+2,20,2,light)
                rect(x+8,y-1,10,3,light)
                rect(x+10,y-2,6,2,light)
            }
            cloud(w-84, 11)
            cloud(w-11, 24)
            if night {
                for (x, y) in [(31,6), (50,15), (85,24), (19,22), (74,4), (99,8), (6,11)] {
                    rect(w-x,y,1,1,0xffeca8)
                }
            }
            rect(w-22,7,10,14,0xffe29f)
            rect(w-24,9,14,10,0xffe29f)
            rect(w-22,9,10,10,0xfff3bd)
            if night {
                rect(w-18,6,10,12,0x273e5b)
                rect(w-20,8,4,8,0x273e5b)
            }
            let distant = night ? 0x315867 : 0xb7e2c9
            let ridge = night ? 0x275356 : 0x91cfad
            let grass = night ? 0x214946 : 0x76bd91
            for x in stride(from: 0, to: w + 2, by: 4) {
                let y1 = min(h-6, min(h-18+x/3, h-29+abs(w-7-x)/3))
                let y2 = min(h-5, min(h-13+x/5, h-19+abs(w-39-x)/4))
                rect(x,y1,4,h-y1,distant)
                rect(x,y2,4,h-y2,ridge)
                rect(x,h-6-(x % 28 < 9 ? 1 : 0),4,8,grass)
            }
            for offset in [4, 11, 78, 84, 88, 101, 123, 147, 172, 193] {
                let x = w - offset, y = offset % 2 == 0 ? h-8 : h-6
                rect(x,y,1,4,night ? 0x418877 : 0x469970)
                rect(x-1,y+1,1,1,night ? 0x70a992 : 0x469970)
                let c = offset % 3 == 0 ? 0xffc0ac : 0xfff8d8
                rect(x-1,y-2,3,1,c)
                rect(x,y-3,1,3,c)
                rect(x,y-2,1,1,0xffb04c)
            }
        }.accessibilityHidden(true)
    }
}
