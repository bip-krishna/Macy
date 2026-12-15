import Foundation
import Testing
@testable import Macy

@MainActor
struct PetTests {
    @Test func framesRenderForEveryPetAndMood() {
        #expect(PetKind.allCases.count == 4)
        for pet in PetKind.allCases {
            var moods = Set<[Character]>()
            for mood in PetMood.allCases {
                var frames = Set<[Character]>()
                for beat in 0..<12 {
                    let pose = PetFrame(pet, mood: mood, beat: beat).pixels
                    #expect(pose.count == 1600)
                    #expect(pose.contains("#"))
                    frames.insert(pose)
                    if beat == 0 { moods.insert(pose) }
                }
                #expect(frames.count > 1)
            }
            #expect(moods.count == PetMood.allCases.count)
        }
    }

    @Test func choicesAreDistinct() {
        for mood in PetMood.allCases {
            let poses = PetKind.allCases.map { PetFrame($0, mood: mood, beat: 0).pixels }
            #expect(Set(poses).count == PetKind.allCases.count)
        }
    }

    @Test func remembersTheSelectedPetAndHandlesUnknownValues() throws {
        let suite = "MacyTests.\(UUID().uuidString)"
        let preferences = try #require(UserDefaults(suiteName: suite))
        defer { preferences.removePersistentDomain(forName: suite) }
        #expect(PetKind.saved(in: preferences) == .kitten)
        for kind in PetKind.allCases {
            kind.save(in: preferences)
            let reloaded = try #require(UserDefaults(suiteName: suite))
            #expect(PetKind.saved(in: reloaded) == kind)
        }
        preferences.set("unsupported", forKey: "desktopPetKind")
        #expect(PetKind.saved(in: preferences) == .kitten)
    }
}
