import SwiftUI

/// The one heavy-to-light slider, used everywhere the app asks how heavy something is.
/// Heavy is always on the left, light always on the right, with a cue you can see at
/// each end: a solid stone sitting low on the heavy side, a small bubble floating up on
/// the light side. The track has no colored fill, so neither end reads as "more".
struct HeavyLightSlider: View {
    /// How light it is: the low end of `range` is heavy, the high end light.
    @Binding var lightness: Double
    var range: ClosedRange<Double> = 0...1
    var accessibilityLabel: String
    var accessibilityValue: String? = nil
    var onEditingChanged: (Bool) -> Void = { _ in }

    private var isLighter: Bool {
        lightness >= (range.lowerBound + range.upperBound) / 2
    }

    var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 12) {
                Image(systemName: "circle.fill")
                    .font(.system(size: 17))
                    .foregroundStyle(.tint.opacity(0.85))
                    .offset(y: 3)
                Slider(value: $lightness, in: range, onEditingChanged: onEditingChanged)
                    .tint(Color(uiColor: .systemGray4))
                    .accessibilityLabel(accessibilityLabel)
                    .accessibilityValue(accessibilityValue ?? (isLighter ? "lighter" : "heavier"))
                Image(systemName: "circle")
                    .font(.system(size: 9, weight: .light))
                    .foregroundStyle(.tint.opacity(0.85))
                    .offset(y: -5)
            }
            .accessibilityElement(children: .contain)
            HStack {
                Text("heavy")
                Spacer()
                Text("light")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .accessibilityHidden(true)
        }
    }
}
