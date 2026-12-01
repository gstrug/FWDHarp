import XCTest
import CoreGraphics
@testable import FWDHarpCore

/// The pads, the 7 modifier and the strum plate.
final class PadTests: XCTestCase {
    private let c = MusicKey(tonic: 0)

    func testThePadsPlayTheSixChordsOfTheKey() {
        var names: [String] = []
        for pad in ChordPad.allCases where !pad.isModifier {
            var selection = PadSelection()
            selection.press(pad)
            names.append(selection.chord(in: c)!.name(preferFlats: false))
        }
        XCTAssertEqual(names, ["F", "C", "G", "Dm", "Am", "Em"], "4 1 5 on top, 2 6 3 below")
    }

    func testSusReplacesTheThird() {
        var selection = PadSelection()
        selection.press(.one)
        selection.press(.sus4)
        XCTAssertEqual(selection.chord(in: c)?.name(preferFlats: false), "Csus4")
        XCTAssertEqual(selection.chord(in: c)?.pitchClasses, [0, 5, 7], "C F G")
        selection.release(.sus4)
        selection.press(.sus2)
        XCTAssertEqual(selection.chord(in: c)?.pitchClasses, [0, 2, 7], "C D G")
        selection.release(.one)
        selection.press(.six)
        XCTAssertEqual(selection.chord(in: c)?.name(preferFlats: false), "Asus2",
                       "a minor chord suspends like a major one")
    }

    func testTheSeventhWithASusGivesSevenSus() {
        var selection = PadSelection()
        selection.press(.five)
        selection.press(.seven)
        selection.press(.sus4)
        XCTAssertEqual(selection.chord(in: c)?.name(preferFlats: false), "G7sus4")
        XCTAssertEqual(selection.chord(in: c)?.pitchClasses, [7, 0, 2, 5], "G C D F")
    }

    func testWithBothSusPadsTheLastPressedCounts() {
        var selection = PadSelection()
        selection.press(.one)
        selection.press(.sus2)
        selection.press(.sus4)
        XCTAssertEqual(selection.suspension, .fourth)
        selection.release(.sus4)
        XCTAssertEqual(selection.suspension, .second, "the other is still held")
        XCTAssertTrue(selection.isHeld(.sus2))
        XCTAssertFalse(selection.isHeld(.sus4))
    }

    func testTheSevenAddsTheCommonSeventh() {
        var selection = PadSelection()
        selection.press(.seven)
        selection.press(.one)
        XCTAssertEqual(selection.chord(in: c)?.name(preferFlats: false), "C7")
        XCTAssertEqual(selection.chord(in: c)?.pitchClasses, [0, 4, 7, 10], "C E G B♭")
        selection.release(.one)
        selection.press(.six)
        XCTAssertEqual(selection.chord(in: c)?.name(preferFlats: false), "Am7")
        selection.release(.seven)
        XCTAssertEqual(selection.chord(in: c)?.name(preferFlats: false), "Am")
    }

    func testTheSevenAloneIsNoChord() {
        var selection = PadSelection()
        selection.press(.seven)
        XCTAssertNil(selection.chord(in: c))
    }

    func testTheLastPadPressedWinsAndHandsBack() {
        var selection = PadSelection()
        selection.press(.one)
        selection.press(.five)
        XCTAssertEqual(selection.current, .five)
        selection.release(.five)
        XCTAssertEqual(selection.current, .one, "the pad still held takes over")
        selection.release(.one)
        XCTAssertNil(selection.current)
    }

    func testFlatKeysNameTheirSevenths() {
        var selection = PadSelection()
        selection.press(.seven)
        selection.press(.five)
        let f = MusicKey(tonic: 5)
        XCTAssertEqual(selection.chord(in: f)?.name(preferFlats: f.prefersFlats), "C7")
        selection.release(.five)
        selection.press(.four)
        XCTAssertEqual(selection.chord(in: f)?.name(preferFlats: f.prefersFlats), "B♭7")
    }

    func testHoldKeepsTheLastChordAfterLifting() {
        var selection = PadSelection()
        selection.setHolding(true)
        selection.press(.five)
        selection.release(.five)
        XCTAssertEqual(selection.current, .five, "kept after lifting")
        selection.press(.seven)
        XCTAssertEqual(selection.chord(in: c)?.name(preferFlats: false), "G7", "modifiers still work on it")
        selection.release(.seven)
        selection.press(.two)
        selection.release(.two)
        XCTAssertEqual(selection.current, .two, "a new pad replaces it")
        selection.setHolding(false)
        XCTAssertNil(selection.current, "Hold off: the kept chord goes")
    }

    func testWithoutHoldLiftingLeavesNoChord() {
        var selection = PadSelection()
        selection.press(.one)
        selection.release(.one)
        XCTAssertNil(selection.current)
    }

    func testPadsDoNotOverlapAndATouchFindsItsPad() {
        let layout = PadLayout(size: CGSize(width: 700, height: 500))
        let frames = ChordPad.allCases.map(layout.frame(of:))
        for i in frames.indices {
            for j in frames.indices where j > i {
                XCTAssertFalse(frames[i].intersects(frames[j]),
                               "\(ChordPad.allCases[i]) and \(ChordPad.allCases[j]) overlap")
            }
            let centre = CGPoint(x: frames[i].midX, y: frames[i].midY)
            XCTAssertEqual(layout.pad(at: centre), ChordPad.allCases[i])
        }
        XCTAssertNil(layout.pad(at: CGPoint(x: -5, y: -5)))
    }

    func testViIsOutsideIiiAndHoldBesideV() {
        let layout = PadLayout(size: CGSize(width: 470, height: 340))
        XCTAssertLessThan(layout.frame(of: .three).minX, layout.frame(of: .six).minX, "iii in the middle, vi outside")
        let hold = layout.holdFrame(size: CGSize(width: 68, height: 34))
        XCTAssertGreaterThan(hold.minX, layout.frame(of: .five).maxX, "HOLD to the right of V")
        XCTAssertEqual(hold.midY, layout.frame(of: .five).midY, accuracy: 0.001, "in the top row")
        XCTAssertEqual(hold.midX, layout.frame(of: .sus4).midX, accuracy: 0.001, "over sus4")
        XCTAssertLessThanOrEqual(hold.maxX, layout.origin.x + PadLayout.gridSize.width * layout.unit + 0.001)
        for pad in ChordPad.allCases { XCTAssertFalse(hold.intersects(layout.frame(of: pad)), "\(pad)") }
        XCTAssertNil(layout.pad(at: CGPoint(x: hold.midX, y: hold.midY)))
    }

    func testPadsKeepTheirPortraitSizeUnderTheHand() {
        // An 11-inch iPad: 834 points across in portrait.
        let unit = PadLayout.unit(forShortSide: 834)
        XCTAssertEqual(unit, 470 / PadLayout.gridSize.width, accuracy: 0.001)
        let landscape = PadLayout(size: CGSize(width: 830, height: 560), maxUnit: unit)
        XCTAssertEqual(landscape.unit, unit, accuracy: 0.001, "no bigger in landscape")
        XCTAssertEqual(landscape.origin.x, 0)
        XCTAssertEqual(landscape.origin.y + unit * PadLayout.gridSize.height, 560, accuracy: 0.001, "at the bottom")
        let cramped = PadLayout(size: CGSize(width: 300, height: 200), maxUnit: unit)
        XCTAssertLessThan(cramped.unit, unit, "smaller when there is less room")
        XCTAssertGreaterThan(PadLayout.unit(forShortSide: 1024), unit, "bigger on a bigger iPad")
    }

    func testThePadsFitTheSpaceGiven() {
        let size = CGSize(width: 640, height: 420)
        let layout = PadLayout(size: size)
        for pad in ChordPad.allCases {
            let frame = layout.frame(of: pad)
            XCTAssertGreaterThanOrEqual(frame.minX, 0)
            XCTAssertGreaterThanOrEqual(frame.minY, 0)
            XCTAssertLessThanOrEqual(frame.maxX, size.width + 0.001)
            XCTAssertLessThanOrEqual(frame.maxY, size.height + 0.001)
        }
    }
}

final class StrumPlateTests: XCTestCase {
    func testThreeOctavesOfAChordRootToRoot() {
        let strings = StrumPlate.defaultStrings
        XCTAssertEqual(strings, 10)
        let c = MusicKey(tonic: 0)
        let notes = StrumPlate.notes(for: c.chord(degree: 1), strings: strings,
                                     from: StrumPlate.lowestNote(in: c))
        XCTAssertEqual(notes, [48, 52, 55, 60, 64, 67, 72, 76, 79, 84], "C3 up to C6")
    }

    func testOtherChordsStartFromTheirFirstNoteAboveTheBottom() {
        let c = MusicKey(tonic: 0)
        let g = StrumPlate.notes(for: c.chord(degree: 5), strings: 4, from: 48)
        XCTAssertEqual(g, [50, 55, 59, 62], "D G B D: the plate stays in place")
    }

    func testTheSeventhAddsNotesOnTheSameStrings() {
        let c = MusicKey(tonic: 0)
        let notes = StrumPlate.notes(for: c.chord(degree: 1).withSeventh, strings: 10, from: 48)
        XCTAssertEqual(notes.count, 10)
        XCTAssertEqual(Array(notes.prefix(5)), [48, 52, 55, 58, 60], "B♭ joins in")
    }

    func testThePlateFollowsTheKey() {
        XCTAssertEqual(StrumPlate.lowestNote(in: MusicKey(tonic: 7)), 55, "G3 in G")
    }

    func testStringsByHeight() {
        XCTAssertEqual(StrumPlate.string(atHeight: 0, strings: 10), 0, "bottom")
        XCTAssertEqual(StrumPlate.string(atHeight: 1, strings: 10), 9, "top")
        XCTAssertEqual(StrumPlate.string(atHeight: 0.55, strings: 10), 5)
        XCTAssertEqual(StrumPlate.string(atHeight: -1, strings: 10), 0)
    }

    func testLouderToTheRight() {
        XCTAssertEqual(StrumPlate.velocity(atWidth: 0), 30)
        XCTAssertEqual(StrumPlate.velocity(atWidth: 1), 127)
        XCTAssertLessThan(StrumPlate.velocity(atWidth: 0.3), StrumPlate.velocity(atWidth: 0.7))
        XCTAssertEqual(StrumPlate.velocity(atWidth: 5), 127)
    }

    func testAFastStrumPlaysEveryStringItCrossed() {
        XCTAssertEqual(StrumPlate.strings(crossedFrom: 2, to: 5), [3, 4, 5])
        XCTAssertEqual(StrumPlate.strings(crossedFrom: 5, to: 2), [4, 3, 2], "downward, in order")
        XCTAssertEqual(StrumPlate.strings(crossedFrom: 3, to: 3), [])
    }

    func testStringChoices() {
        XCTAssertEqual(StrumPlate.stringChoices, [10, 13, 16, 20, 24])
        XCTAssertEqual(StrumPlate.defaultStrings, 10, "the spread Graham likes")
    }

    func testTheOctaveButtonsMoveThePlate() {
        let c = MusicKey(tonic: 0)
        XCTAssertEqual(StrumPlate.lowestNote(in: c, octaveShift: -1), 36, "C2")
        XCTAssertEqual(StrumPlate.lowestNote(in: c, octaveShift: 2), 72, "C5")
        let high = StrumPlate.notes(for: c.chord(degree: 1), strings: 16,
                                    from: StrumPlate.lowestNote(in: MusicKey(tonic: 11), octaveShift: 2))
        XCTAssertTrue(high.allSatisfy { $0 <= 127 }, "never past the top of MIDI")
    }

    func testStringsAndOctaveAreSavedAndKeptInBounds() throws {
        var setup = HarpSetup()
        setup.plateStrings = 20
        setup.octaveShift = -1
        let back = try SetupStorage.decode(JSONEncoder().encode(setup))
        XCTAssertEqual(back.plateStrings, 20)
        XCTAssertEqual(back.octaveShift, -1)
        let bad = try SetupStorage.decode(Data(#"{"plateStrings": 18, "octaveShift": 7}"#.utf8))
        XCTAssertEqual(bad.plateStrings, 16, "to the nearest choice")
        XCTAssertEqual(bad.octaveShift, 0)
        XCTAssertEqual(try SetupStorage.decode(Data("{}".utf8)).plateStrings, 10)
    }

    func testTheOldRangeBecomesTheSameStrings() throws {
        XCTAssertEqual(try SetupStorage.decode(Data(#"{"plateOctaves": 4}"#.utf8)).plateStrings, 13)
        XCTAssertEqual(try SetupStorage.decode(Data(#"{"plateOctaves": 5}"#.utf8)).plateStrings, 16)
    }

    func testTheKeyIsSaved() throws {
        var setup = HarpSetup()
        setup.keyTonic = 7
        let data = try JSONEncoder().encode(setup)
        XCTAssertEqual(try SetupStorage.decode(data).key, MusicKey(tonic: 7))
        let bad = Data(#"{"keyTonic": 40}"#.utf8)
        XCTAssertEqual(try SetupStorage.decode(bad).keyTonic, 0)
    }
}
