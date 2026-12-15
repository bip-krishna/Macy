// Original 40 × 40 pixel poses. Paired shapes meet at the center between columns 18 and 19.
extension PetFrame {
    private mutating func pair(_ half: String, _ x: Int, _ y: Int) {
        stamp(half, x, y)
        stamp(half, 37 - x, y, mirror: true)
    }

    mutating func drawCompanion(_ pet: PetKind, mood: PetMood, beat: Int, hop: Int, nod: Int, sway: Int) {
        let y = hop + nod
        switch pet {
        case .corgi:
            stamp(Self.wag, 26 + sway, 24 + hop - (sway == 1 ? 2 : 0))
            pair(Self.corgiBody, 7, 25 + hop)
            stamp(Self.bandana, 11, 26 + hop)
            pair(Self.corgiEar, 3, 4 + y + (beat == 4 ? 1 : 0))
            pair(Self.corgiHead, 3, 10 + y)
        case .rabbit:
            stamp(Self.puff, 26, 27 + hop + sway)
            pair(Self.rabbitBody, 8, 26 + hop)
            stamp(Self.carrot, 16, 26 + hop)
            pair(Self.paw, 11, 28 + hop)
            stamp(Self.rabbitEar, 8 + (beat == 4 ? 1 : 0), max(0, 1 + y))
            stamp(Self.rabbitEar, 29 + sway, max(0, 1 + y), mirror: true)
            pair(Self.rabbitHead, 4, 11 + y)
            stamp(Self.flower, 6, 9 + y)
        case .penguin:
            let up = mood == .celebrating || beat == 2 || beat == 3
            pair(up ? Self.wingUp : Self.wing, up ? 1 : 2, (up ? 19 : 23) + hop)
            pair(Self.penguinBody, 7, 22 + hop)
            pair(Self.penguinHead, 5, 7 + y)
            stamp(Self.tuft, 13 + sway, 3 + y)
            stamp(Self.scarf, 7, 25 + hop)
        case .kitten: return
        }

        pair("pppp\n.pp.", 8, 21 + y)
        switch mood {
        case .sleepy: pair("#..#\n.##.", 11, 20 + y)
        case .celebrating: pair(".##.\n#..#", 11, 18 + y)
        default:
            if beat == 5 && mood != .searching {
                pair("####", 11, 20 + y)
            } else {
                pair("###\n#W#\n###\n.K.", 11, 17 + y)
            }
        }
        if pet == .penguin {
            stamp(mood == .celebrating ? ".oooo.\noyyyyo\n#OOOO#\n.KppK.\n..##.." :
                  ".oooo.\noyyyyo\n.OOOO.", 16, 20 + y)
        } else if pet == .corgi {
            stamp(".####.\n#K####\n.####.", 16, 18 + y)
            if mood == .happy || mood == .celebrating {
                stamp("#..##..#\n.######.\n..#pp#..\n..#PP#..\n...##...", 15, 20 + y)
            } else {
                stamp(mood == .worried ? ".##.\n#..#" : "####", 17, 22 + y)
            }
        } else {
            stamp("QQQQ\n.ff.", 17, 20 + y)
            switch mood {
            case .celebrating: stamp("####\n#pp#\n.##.", 17, 22 + y)
            case .worried: stamp(".##.\n#..#", 17, 22 + y)
            default: stamp("#.##.#\n.#..#.", 16, 22 + y)
            }
        }
        switch mood {
        case .happy: break
        case .sleepy:
            stamp("ZZZZZ\n...Z.\n..Z..\n.Z...\nZZZZZ", 33, 6 + beat % 2)
            if beat % 4 < 2 { stamp("ZZZ\n.Z.\nZZZ", 30, 1) }
        case .searching:
            stamp(Self.glass, 3 + sway, 13)
        case .worried:
            pair("..##\n##..", 11, 14)
            stamp("..B..\n.BaB.\n.BaB.\nBaWbB\nBabbB\n.BBB.", 33, 11 + beat % 2)
        case .celebrating:
            stamp(Self.heart, 32, 3 + sway)
            stamp("..o..\n..y..\noyWyo\n..y..\n..o..", 0, 7 - sway)
            stamp(".o.\noyo\n.o.", 35, 16 + sway)
        }
    }

    private static let corgiEar = """
    ..####......
    .#yyyo##....
    #yoooooo#...
    #yooppOoo#..
    #yopqqpOoo#.
    #yopqqppOoo#
    #oopppppPOoo
    #ooPPPPPOooo
    .#oOOOOooooo
    .#oooooooooo
    ..#ooooooooo
    ...#ooooooo#
    ....#######
    """
    private static let corgiHead = """
    .........#######
    .......##yyyyyyW
    ......#oyoooooWW
    .....#yoooooooWW
    ....#yooooyyowWW
    ...#yooooooyowWW
    ...#ooooooooowWW
    ..#yoOoooooowWWW
    ..#ooOooooowWWWW
    .#ooOoooowWWWWWW
    .#oOooowWWWWWWWW
    #oswwWWWWWWWWWWW
    #swwwwwwwwwwwwww
    .#swwwwwwwwwwwww
    ..#sswwwwwwwwwww
    ...##sswwwwwwwww
    .....###ssssssss
    ........########
    """
    private static let corgiBody = """
    .....#######
    ...##ooooooo
    ..#oyooooooo
    .#oooooowwww
    .#ooOoowwwww
    #yooOoowwwww
    #ooOowwwwwww
    #oOoO#wwwwww
    #oOOs#wwwwws
    #OO##WWwwww#
    .##WWwwwwww#
    ..#wwswswss#
    ...#######..
    """
    private static let bandana = """
    #PPPPPPPPPPPPP#
    .#RRWWRRRRWWR#.
    ..#RRRRRRRRR#..
    ...##RWWRR##...
    .....#rrr#.....
    ......###......
    """
    private static let wag = """
    ......####..
    .....#WWWw#.
    .....#Wwww#.
    ....#Wwwss#.
    ....#wssyo#.
    ...#yooooo#.
    ...#yoooOo#.
    ..#yoooOO#..
    .#ooooOOO#..
    #oooOOOO#...
    #OOOOO##....
    ######......
    """
    private static let rabbitEar = """
    ...####..
    ..#UUUv#.
    .#UUqUU#.
    #UUqQqUv#
    #UqQQqUv#
    #UqQQqUv#
    #UqQQqUv#
    #UqQQqUv#
    #UqQQqUv#
    #UqQQqUv#
    .#UqQqUv#
    .#UUqqUv#
    ..#UUUUv#
    ...#vvv#.
    ....###..
    """
    private static let rabbitHead = """
    .......########
    .....##UUUUUUUU
    ....#UUUUUUUUUU
    ...#UUUUUUUUUUU
    ..#UUUUUUUUUUUU
    ..#UUUUUUUUUUUU
    .#UUUUUUUUUUUUU
    .#UUUUUUUUUUUUU
    #vUUUUUUUUUUUUU
    #vUUUUUUUUUUUUU
    #vUUUUUUUUUUUUU
    #VvUUUUUUUUUUUU
    .#vvUUUUUUUUUUU
    .#VvvUUUUUUUUUU
    ..##VvvvUUUUUUU
    ....##Vvvvvvvvv
    ......#########
    """
    private static let rabbitBody = """
    .....######
    ...##vvvUUU
    ..#UUUUUUUU
    .#UUUUUUUUU
    .#vUUUUUUUU
    #vUUUUUUUUU
    #vvUUUUUUUU
    #vvvUUUUUUU
    .###vvvvvvv
    .#UUUUUvvv#
    .#UvvUvvvV#
    ..########.
    """
    private static let paw = """
    ..###.
    .#UUU#
    #UUUU#
    #vUUU#
    .#vv#.
    ..##..
    """
    private static let carrot = """
    M..M.M
    mlMmMl
    .gmmg.
    #oooo#
    #yyOo#
    #yooo#
    .#Ooo#
    .#yo#.
    ..#o#.
    ..##..
    """
    private static let puff = """
    ...####..
    ..#UUUU#.
    .#UUUUUU#
    .#UUUUUU#
    #UUUUUUv#
    #UUUUUvv#
    .#vvvVV#.
    ..#####..
    """
    private static let flower = """
    ...ff...
    ..fqqf..
    .ffQQff.
    fqqyyqqf
    fQQyoQQf
    .ffQQff.
    ..fppf..
    ...ff...
    """
    private static let penguinHead = """
    .......#######
    .....##hhhhhhN
    ....#hhNNNNNNN
    ...#hNNNNNNNNN
    ..#hNNNNNNNNNN
    .#hNNnnnnnNNNN
    .#NNnUUUUUnNNN
    #hNnUUUUUUUnNN
    #hNnUUUUUUUUnN
    #NNnUUUUUUUUUn
    #NnUUUUUUUUUUU
    #NnUUUUUUUUUUU
    #NnUUUUUUUUUUU
    #NnUUUUUUUUUUU
    #NnUUUUUUUUUUU
    #nnvUUUUUUUUUU
    .#nnvUUUUUUUUU
    .#nnnddUUUUUUU
    ..##nnnddddddd
    ....##########
    """
    private static let tuft = """
    .###....##.
    .#hh##.#Nh#
    ..#NNN#NN#.
    ...#NNNN#..
    ...#NNNN#..
    ....hNNN...
    """
    private static let penguinBody = """
    ..##########
    .#nnNNNNNNNN
    .#nnNNNNNNNN
    #nnNNNNNNNNN
    #nnNNNNNNNNN
    #nnnnddUUUUU
    #nnndUUUUUUU
    #nndUUUUUUUU
    #nndUUUUUUUU
    #nndUUUUUUUU
    #nndUUUUUUUU
    .#nnddUUUUUU
    .##nnndddddd
    #oyo########
    #yyyyooo#...
    #ooOOOoo#...
    .#######....
    """
    private static let wing = """
    ....###
    ...#hNN
    ..#hNNn
    ..#NNnn
    .#NNnnn
    .#Nnnn#
    #Nnnn#.
    #nnn#..
    .###...
    """
    private static let wingUp = """
    .##.....
    #hN#....
    #NNN##..
    .#NNNN##
    .#nNNNNN
    ..#nnNNN
    ...##nnn
    .....###
    """
    private static let scarf = """
    .######################.
    #PPPPPPPWWPPPPPPPPPPPPP#
    #RRRRRRRWWRRRRRRRRRRRRR#
    .#rrrrrrWWrrrrrrrrrrrr#.
    ..#####rrRRP##########..
    .....#RRRRP#............
    .....#WWWW#.............
    ....#RRRRP#.............
    ....#rrrR#..............
    .....####...............
    """
}
