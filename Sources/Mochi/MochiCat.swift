import SwiftUI

enum CatMood: Hashable, Sendable {
    case happy, worried, sleepy, searching, celebrating
}

/// Hand-drawn 40-pixel sprites. Only the parts that change need additional poses.
struct MochiCat: View {
    let mood: CatMood
    let animated: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.displayScale) private var scale
    @State private var beat = 0

    init(mood: CatMood, animated: Bool = true) {
        self.mood = mood
        self.animated = animated
    }

    var body: some View {
        let moving = animated && !reduceMotion
        let frame = Kitten(mood: mood, beat: moving ? beat : 0)
        let density = scale
        Canvas { context, size in
            frame.draw(in: &context, size: size, scale: density)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
        .task(id: moving ? mood : nil) {
            beat = 0
            guard moving else { return }
            while !Task.isCancelled {
                let duration: Duration = switch mood {
                case .sleepy: .milliseconds(900)
                case .searching, .celebrating: .milliseconds(240)
                case .happy, .worried: .milliseconds(beat == 5 ? 150 : 650)
                }
                do { try await Task.sleep(for: duration) } catch { return }
                beat = (beat + 1) % 12
            }
        }
    }
}

private struct Kitten {
    private static let width = 40
    private var pixels = Array(repeating: Character("."), count: width * width)

    private static let palette: [Character: Color] = {
        func rgb(_ hex: Int) -> Color {
            Color(red: Double(hex >> 16) / 255, green: Double((hex >> 8) & 255) / 255, blue: Double(hex & 255) / 255)
        }
        return [
            "_": rgb(0x442234).opacity(0.18), "#": rgb(0x412a36),
            "K": rgb(0x68424b), "k": rgb(0x936058), "t": rgb(0xb77b66),
            "O": rgb(0xd57046), "o": rgb(0xffa555), "y": rgb(0xffcf79),
            "W": rgb(0xfffcf1), "w": rgb(0xffefd4), "s": rgb(0xf2c5a4), "Z": rgb(0x8d88c6),
            "p": rgb(0xff9c99), "P": rgb(0xec626f), "r": rgb(0xb43d52),
            "l": rgb(0xd4f6a1), "m": rgb(0x77dfa9), "M": rgb(0x38aa8c), "g": rgb(0x24716a),
            "a": rgb(0xc6f6ff), "b": rgb(0x73d4ed), "B": rgb(0x3478a0)
        ]
    }()

    private mutating func stamp(_ art: String, _ x: Int, _ y: Int) {
        for (j, row) in art.split(separator: "\n").enumerated() {
            for (i, pixel) in row.enumerated() where pixel != "." {
                pixels[(y + j) * Self.width + x + i] = pixel
            }
        }
    }

    init(mood: CatMood, beat: Int) {
        let nod = mood == .sleepy ? 1 : 0
        let hop = mood == .celebrating && beat % 4 == 1 ? -2 : 0
        let sway = [0, 1, 1, 0, -1, -1][beat % 6]
        stamp("..._______________________\n_____________________________", 4, 37)
        stamp(Self.tail, 25 + sway, 23 + hop + (sway == -1 ? 1 : 0))
        stamp(Self.body, 5, 25 + hop)
        let y = hop + nod
        stamp(Self.head, 3, 7 + y)
        stamp(Self.leaves, 11 + (sway == 1 ? 1 : 0), max(0, 1 + y))
        stamp("pppp\n.pp.", 7, 21 + y)
        stamp("pppp\n.pp.", 24, 21 + y)
        stamp("##..\n..##\n....\n.##.", 0, 19 + y)
        stamp("..##\n##..\n....\n.##.", 31, 19 + y)

        let blink = beat == 5 && (mood == .happy || mood == .worried)
        for x in [10, 22] {
            switch mood {
            case .sleepy: stamp("#..#\n.##.", x, 20 + y)
            case .celebrating: stamp(".##.\n#..#", x, 18 + y)
            default:
                if blink {
                    stamp("####", x, 20 + y)
                } else {
                    stamp("###\n#W#\n###\n.K.", x, 17 + y)
                }
            }
        }

        switch mood {
        case .happy:
            stamp(Self.smile, 14, 20 + y)
        case .sleepy:
            stamp("ppp\n.#.", 16, 21 + y)
            stamp("ZZZZZ\n...Z.\n..Z..\n.Z...\nZZZZZ", 33, 5 + beat % 2)
            if beat % 4 < 2 { stamp("ZZZ\n.Z.\nZZZ", 29, 1) }
        case .worried:
            stamp("..##\n##..", 10, 14)
            stamp("##..\n..##", 21, 14)
            stamp("ppp\n...\n.#.\n#.#", 16, 20)
            stamp("..B..\n.BaB.\n.BaB.\nBaWbB\nBabbB\n.BBB.", 31, 10 + beat % 2)
        case .searching:
            stamp(".ppp\n....\n.###", 16, 20)
            stamp(Self.glass, 1 + sway, 13)
        case .celebrating:
            stamp(".ppp.\n#####\n#KKK#\n#ppp#\n.###.", 15, 20 + y)
            stamp(Self.heart, 31, 4 + sway)
            stamp("..o..\n..y..\noyWyo\n..y..\n..o..", 0, 7 - sway)
            stamp(".o.\noyo\n.o.", 35, 15 + sway)
        }
    }

    private static let leaves = """
    ........#####
    .####..#lllm#
    #llmm##lmmM#
    .#mmM#mmMM#
    ..##M##M##
    ....##g#
    .....#g#
    .....#g#
    .....###
    """

    private static let head = """
    ....###...............###....
    ...#yyo#.............#tkK#...
    ...#yoOo#...........#kkKK#...
    ...#opPOo###########kkppK#...
    ..#yopppoyyyyWWWwwkkkpppKK#..
    ..#oopppoyooWWWwwkkkKppPKK#..
    ..#oOppooooWWWwwwwkKKKPKKK#..
    ..#oooooooWWWWwwwwwwwkKKKK#..
    ..#ooooooWWWWWwwwwwwwwwkKK#..
    .#yoOoooWWWWWWwwwwwwwwwkKKK#.
    .#ooOooWWWWWWWwwwwwwwwwwwKK#.
    .#oOowWWWWWWWWwwwwwwwwwwwwK#.
    .#oowwwwwwwwwwwwwwwwwwwwwww#.
    #swwwwwwwwwwwwwwwwwwwwwwwwws#
    #swwwwwwwwwwwwwwwwwwwwwwwwws#
    .#swwwwwwwwwwwwwwwwwwwwwwws#.
    .#sswwwwwwwwwwwwwwwwwwwwwss#.
    ..#sswwwwwwwwwwwwwwwwwwwss#..
    ...##sswwwwwwwwwwwwwwwss##...
    .....###sssssssssssss###.....
    ........#############........
    """

    private static let body = """
    ....#################....
    ...#oyommmmmmmmMwwwww#...
    ..#ooO#MMMMMMMM#wwwwww#..
    ..#oOo#mmmmmmmmmM#wwww#..
    .#yoo#mmgg#yyy#gg#wwwws#.
    .#oo#MmMg#yWyyo#wwswwss#.
    #yoO#MM#s#yyOoo#wwswwssO#
    #oOO##swww#oOo#wwwswwwso#
    #oOOswwwwww###wwwwwswsoO#
    #OOs#WWwwwww#wwwwwWW#sOO#
    .###Wwwwwwww#wwwwwwwW###.
    ...#wwswwsss#ssswwsww#...
    ....########.########....
    """

    private static let tail = """
    .......####..
    ......#yyyo#.
    .....#yoooOo#
    .....#yoOOOo#
    .....#oOOooo#
    ......#ooyyo#
    .......#ywws#
    .......#wwss#
    ......#wwssO#
    .....#wssOoO#
    ....#ssOoooO#
    ..##OoooOOO#.
    .#oooOOOKK#..
    #OOOKKKK##...
    ########.....
    """

    private static let smile = "..ppp..\n...#...\n#..#..#\n.##.##."
    private static let heart = ".rr.rr.\nrWPrPPr\nrPPPPPr\n.rPPPr.\n..rPr..\n...r..."
    private static let glass = """
    .......######...
    .....##mmmmmm##.
    ....#mlaaaaaam#.
    ....#maWWaabaaM#
    ...#mlaWa###bam#
    ...#maaab#W#bam#
    ...#maabb###bam#
    ...#Mabbb###baM#
    ....#Mabbbbbam#.
    ....#gMaaaaamM#.
    ...####MmmmM##..
    ..#kk#.#####....
    .#kk#...........
    #kk#............
    .##.............
    """

    func draw(in context: inout GraphicsContext, size: CGSize, scale: CGFloat) {
        let side = min(size.width, size.height)
        let unit = side / CGFloat(Self.width)
        let edge = (0...Self.width).map { (CGFloat($0) * unit * scale).rounded() / scale }
        context.translateBy(x: (size.width - side) / 2, y: (size.height - side) / 2)
        var paths: [Character: Path] = [:]
        for row in 0..<Self.width {
            var x = 0
            let start = row * Self.width
            while x < Self.width {
                let shade = pixels[start + x]
                var end = x + 1
                while end < Self.width && pixels[start + end] == shade { end += 1 }
                if shade != "." {
                    let rect = CGRect(x: edge[x], y: edge[row], width: edge[end] - edge[x], height: edge[row + 1] - edge[row])
                    paths[shade, default: Path()].addRect(rect)
                }
                x = end
            }
        }
        for (shade, path) in paths {
            if let color = Self.palette[shade] {
                context.fill(path, with: .color(color), style: FillStyle(antialiased: false))
            }
        }
    }
}
