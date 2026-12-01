import SwiftUI

/// A hug for the orb. A soft, faceless figure, round like a marshmallow, rises up behind it,
/// wraps its arms around it and squeezes gently three times, then lets go.
///
/// Supportive touch (a self-hug, a hand on the chest, holding something soft) calms the body
/// even when thinking is hard. So the only words ask you to hug something soft, or imagine
/// being held, and the figure shows the rhythm. About 24 seconds.
struct HugView: View {
    var palette: OrbPalette
    var onFinish: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date.now

    /// The arms coming in, each slow squeeze, and letting go, in seconds.
    static let arrive = 3.0
    static let squeeze = 6.0
    static let squeezes = 3
    static let leave = 3.0
    static var length: Double { arrive + squeeze * Double(squeezes) + leave }

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { timeline in
            // With less motion, the figure simply holds the orb, still.
            let t = reduceMotion ? Self.arrive : timeline.date.timeIntervalSince(start)
            let hold = Self.hold(at: t)
            let press = reduceMotion ? 0 : Self.press(at: t)
            VStack(spacing: 28) {
                GeometryReader { proxy in
                    let s = min(proxy.size.width, proxy.size.height)
                    ZStack {
                        HugFigure(palette: palette, hold: hold, press: press, part: .body)
                        OrbView(palette: palette, speed: 0.5, state: .settling, exercise: true)
                            .frame(width: s * 0.5, height: s * 0.5)
                            // Held from the sides: a little narrower, a little taller.
                            .scaleEffect(x: 1 - 0.07 * press, y: 1 + 0.04 * press)
                            .position(x: s / 2, y: s * 0.6)
                        HugFigure(palette: palette, hold: hold, press: press, part: .arms)
                    }
                    .frame(width: s, height: s)
                }
                .aspectRatio(1, contentMode: .fit)
                .frame(maxWidth: 280)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("A soft figure hugging the orb")

                Text("hug something soft, or imagine being held")
                    .font(.system(.title3, design: .serif))
                    .multilineTextAlignment(.center)
            }
            // A soft press each time the arms squeeze, so you can follow with your eyes closed.
            .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.6), trigger: Self.squeezeIndex(at: t))
        }
        .onAppear { start = .now }
        .task {
            try? await Task.sleep(for: .seconds(Self.length))
            if !Task.isCancelled { onFinish() }
        }
    }

    private static func ease(_ x: Double) -> Double {
        let x = min(max(x, 0), 1)
        return x * x * (3 - 2 * x)
    }

    /// How closed the arms are, 0 (open) to 1 (wrapped around the orb).
    static func hold(at t: Double) -> Double {
        if t < arrive { return ease(t / arrive) }
        let letGo = length - leave
        if t > letGo { return 1 - ease((t - letGo) / leave) }
        return 1
    }

    /// How hard the arms are squeezing right now, 0 to 1: slowly in, slowly out.
    static func press(at t: Double) -> Double {
        let inside = t - arrive
        guard inside > 0, inside < squeeze * Double(squeezes) else { return 0 }
        let u = inside.truncatingRemainder(dividingBy: squeeze) / squeeze
        return pow(sin(.pi * u), 2)
    }

    static func squeezeIndex(at t: Double) -> Int {
        t < arrive ? -1 : min(Int((t - arrive) / squeeze), squeezes - 1)
    }
}

/// The soft figure, in two layers so the orb can sit between them:
/// the head and round body behind it, the arms in front.
private struct HugFigure: View {
    enum Part { case body, arms }
    var palette: OrbPalette
    var hold: Double
    var press: Double
    var part: Part

    var body: some View {
        // The orb's own colors, softened, so the figure feels made of the same light.
        let tone = palette.colors[0].mix(with: palette.colors[2], by: 0.5)
        Canvas { context, size in
            let s = min(size.width, size.height)
            func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * s, y: y * s) }
            context.addFilter(.blur(radius: s * 0.012))
            switch part {
            case .body:
                // It rises a little as it arrives, and sinks back as it leaves.
                let rise = (1 - hold) * 0.06
                context.opacity = 0.38 * hold
                let head = 0.1
                context.fill(Path(ellipseIn: CGRect(x: (0.5 - head) * s, y: (0.2 - head + rise) * s,
                                                    width: head * 2 * s, height: head * 2 * s)),
                             with: .color(tone))
                context.fill(Path(roundedRect: CGRect(x: 0.2 * s, y: (0.33 + rise) * s, width: 0.6 * s, height: 0.67 * s),
                                  cornerRadius: 0.22 * s, style: .continuous),
                             with: .color(tone))
            case .arms:
                context.opacity = 0.55 * hold
                for side in [-1.0, 1.0] {
                    // Open: out to the side. Closed: around the orb, hands meeting in front.
                    let shoulder = p(0.5 + side * 0.27, 0.42)
                    let openEnd = (0.5 + side * 0.47, 0.6)
                    let openBend = (0.5 + side * 0.44, 0.4)
                    let closedEnd = (0.5 + side * (0.06 - 0.02 * press), 0.75)
                    let closedBend = (0.5 + side * (0.37 - 0.03 * press), 0.76)
                    func mix(_ a: (Double, Double), _ b: (Double, Double)) -> CGPoint {
                        p(a.0 + (b.0 - a.0) * hold, a.1 + (b.1 - a.1) * hold)
                    }
                    var arm = Path()
                    arm.move(to: shoulder)
                    arm.addQuadCurve(to: mix(openEnd, closedEnd), control: mix(openBend, closedBend))
                    context.stroke(arm, with: .color(tone),
                                   style: StrokeStyle(lineWidth: 0.11 * s, lineCap: .round, lineJoin: .round))
                }
            }
        }
        .allowsHitTesting(false)
    }
}

/// The hug on its own, from "calm your body" on Today.
struct HugSheet: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(OrbPalette.storageKey) private var palette: OrbPalette = .midnight
    @State private var finished = false

    var body: some View {
        VStack(spacing: 26) {
            Spacer()
            HugView(palette: palette) { withAnimation(.calm) { finished = true } }
            Spacer()
            Button(finished ? "done" : "stop") { dismiss() }
                .buttonStyle(.paper)
        }
        .padding(28)
        .background(Color(uiColor: .systemBackground).ignoresSafeArea())
    }
}
