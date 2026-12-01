import SwiftUI

/// The strum plate: strings across a tall strip, low at the bottom. Touch a string to
/// pluck it, or sweep across them to strum; further right is louder, and sliding a
/// held finger sideways swells or softens the sound. Every finger is followed, and a
/// fast sweep that skips strings between touch reports still plays each one, in
/// order. Held strings follow a chord change.
struct StrumPlateView: View {
    @ObservedObject var player: HarpPlayer

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let notes = player.plateNotes
            // A figure too sparse to fill every string even centred (one or two steps
            // on 24 strings climbs more octaves than MIDI has) gets only the strings it
            // can fill, spread over the plate, rather than silent ones at the top.
            let count = notes.isEmpty ? player.stringCount : min(player.stringCount, notes.count)
            ZStack {
                RoundedRectangle(cornerRadius: 16)
                    .fill(LinearGradient(colors: [StudioStyle.trackTop, StudioStyle.trackBottom],
                                         startPoint: .leading, endPoint: .trailing))
                    .overlay(RoundedRectangle(cornerRadius: 16)
                        .stroke(LinearGradient(colors: [Color.black.opacity(0.9), Color.white.opacity(0.08)],
                                               startPoint: .top, endPoint: .bottom), lineWidth: 1))

                // With a scale, the held chord's own notes are drawn brighter and its root
                // brightest, so the chord's shape shows among the scale (2026-12-01).
                PlateStrings(lights: player.plateLights, notes: notes, count: count,
                             preferFlats: player.key.prefersFlats, size: size,
                             chordTones: player.plateScale != .chord
                                 ? Set(player.chord?.pitchClasses ?? []) : [],
                             root: player.plateScale != .chord ? player.chord?.root : nil)

                if notes.isEmpty {
                    Text("Hold a chord pad, then strum here")
                        .font(.callout)
                        .foregroundStyle(StudioStyle.scaleText)
                        .multilineTextAlignment(.center)
                        .padding()
                        .background(.black.opacity(0.4), in: RoundedRectangle(cornerRadius: 10))
                }

                // Each finger is followed by the harp itself (HarpPlayer.touchBegan …), so
                // a chord change can retune the strings held.
                MultiTouchSurface(
                    onBegan: { id, point in
                        let spot = place(point, in: size, strings: count)
                        player.touchBegan(id, string: spot.string, loudness: spot.loudness)
                    },
                    onMoved: { id, point in
                        let spot = place(point, in: size, strings: count)
                        player.touchMoved(id, string: spot.string, loudness: spot.loudness)
                    },
                    onEnded: { id in player.touchEnded(id) }
                )
                .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Strum plate")
        .accessibilityValue(player.chord.map { "Playing \($0.name(preferFlats: player.key.prefersFlats))" }
                            ?? "No chord held")
    }

    private func place(_ point: CGPoint, in size: CGSize, strings: Int) -> (string: Int, loudness: Double) {
        let fromBottom = size.height > 0 ? 1 - Double(point.y / size.height) : 0
        let across = size.width > 0 ? Double(point.x / size.width) : 0
        return (StrumPlate.string(atHeight: fromBottom, strings: strings), min(max(across, 0), 1))
    }
}

/// The strings, lit under the fingers. Watches only the lights, so a strum redraws
/// just the strings.
private struct PlateStrings: View {
    @ObservedObject var lights: PlateLights
    let notes: [Int]
    let count: Int
    let preferFlats: Bool
    let size: CGSize
    var chordTones: Set<Int> = []
    var root: Int? = nil

    var body: some View {
        let band = size.height / CGFloat(max(count, 1))
        ForEach(0..<count, id: \.self) { string in
            let note = notes.indices.contains(string) ? notes[string] : nil
            StringLine(note: note,
                       preferFlats: preferFlats,
                       isTouched: lights.touched.contains(string),
                       emphasis: note.map { n in
                           n % 12 == root ? .root : chordTones.contains(n % 12) ? .chordTone
                               : chordTones.isEmpty ? .plain : .passing
                       } ?? .plain)
                .frame(width: size.width, height: band)
                .position(x: size.width / 2, y: size.height - (CGFloat(string) + 0.5) * band)
        }
    }
}

/// One string: a line, its note's name at the left, lit while touched.
private struct StringLine: View, Equatable {
    /// With a scale: the chord's root, its other notes, and the scale's notes between.
    enum Emphasis { case plain, root, chordTone, passing }

    let note: Int?
    let preferFlats: Bool
    let isTouched: Bool
    var emphasis: Emphasis = .plain

    private var resting: Color {
        switch emphasis {
        case .plain: return Color(white: 0.55)
        case .root: return Color(white: 0.95)
        case .chordTone: return Color(white: 0.8)
        case .passing: return Color(white: 0.38)
        }
    }

    var body: some View {
        ZStack(alignment: .leading) {
            Rectangle()
                .fill(note == nil ? Color(white: 0.22)
                      : isTouched ? StudioStyle.displayText : resting)
                .frame(height: isTouched ? 3 : emphasis == .root ? 2.5 : emphasis == .chordTone ? 2 : 1.5)
                .shadow(color: isTouched ? StudioStyle.displayText : .clear, radius: 4)
                .padding(.horizontal, 12)
            if let note {
                Text(NoteNames.name(note % 12, preferFlats: preferFlats))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(isTouched || emphasis == .root ? StudioStyle.displayText : StudioStyle.scaleText)
                    .padding(.horizontal, 4)
                    .background(StudioStyle.trackTop.opacity(0.9), in: Capsule())
                    .padding(.leading, 16)
            }
        }
        .allowsHitTesting(false)
    }
}
