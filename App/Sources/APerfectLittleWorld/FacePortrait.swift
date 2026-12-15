import SwiftUI

/// A simple 2D bust with a face. Presentation only: the colours come from the caller
/// (settings preview) or from the snapshot via `WorkerFigureAppearance` (conversations).
struct FacePortrait: View {
    let skin: Color
    let hair: Color
    let clothes: Color
    let longHair: Bool
    /// 0 = closed mouth, 1 = fully open.
    var mouthOpen: CGFloat = 0
    var width: CGFloat = 120

    private let design = CGSize(width: 120, height: 140)

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12).fill(Color(nsColor: Palette.color("#e8e4dc")))
            if longHair {
                RoundedRectangle(cornerRadius: 30).fill(hair)
                    .frame(width: 86, height: 96).offset(y: -14)
            }
            RoundedRectangle(cornerRadius: 22).fill(clothes)
                .frame(width: 100, height: 54).offset(y: 56)
            Capsule().fill(skin).frame(width: 22, height: 26).offset(y: 28)
            Circle().fill(skin).frame(width: 66, height: 66).offset(y: -4)
            HairCap().fill(hair).frame(width: 72, height: 34).offset(y: -24)
            HStack(spacing: 20) {
                Circle().fill(Color(nsColor: Palette.color("#2f2a28"))).frame(width: 7, height: 7)
                Circle().fill(Color(nsColor: Palette.color("#2f2a28"))).frame(width: 7, height: 7)
            }
            .offset(y: -6)
            Capsule().fill(Color(nsColor: Palette.color("#7a2e2e")))
                .frame(width: 16 - 2 * mouthOpen, height: 3 + 11 * mouthOpen)
                .offset(y: 14)
        }
        .frame(width: design.width, height: design.height)
        .scaleEffect(width / design.width)
        .frame(width: width, height: width * design.height / design.width)
        .accessibilityHidden(true)
    }
}

private struct HairCap: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addArc(center: CGPoint(x: rect.midX, y: rect.maxY), radius: rect.width / 2,
                    startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
        path.closeSubpath()
        return path
    }
}

/// Opens and closes the mouth while `speaking`; closed otherwise.
struct SpeakingFacePortrait: View {
    let skin: Color
    let hair: Color
    let clothes: Color
    let longHair: Bool
    let speaking: Bool
    var width: CGFloat = 120

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20.0, paused: !speaking)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            let open = speaking ? CGFloat(0.5 + 0.5 * sin(t * 14)) * CGFloat(0.6 + 0.4 * sin(t * 5.3)) : 0
            FacePortrait(skin: skin, hair: hair, clothes: clothes, longHair: longHair,
                         mouthOpen: max(0, open), width: width)
        }
    }
}
