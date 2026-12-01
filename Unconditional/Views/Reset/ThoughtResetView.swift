import SwiftUI
import SwiftData

/// "I'm spiraling": first, a choice of how much. "Just a moment" is one small thing for the
/// body (two breaths, a hug, 5-4-3-2-1, or releasing tension, whichever helped last time sits first), then one
/// kind sentence and one anchor. "Work through it" is the whole way,
/// one calm moment at a time, with as little to read as possible.
/// 1. Breathe: the orb breathes three short breaths, and you breathe with it.
/// 2. Pick: a few heavy words drift by (your loops among them, and a few you picked in past
///    spirals, marked by a faint dot). Tap what's in your head. Long-press a past word to forget it.
/// 3. Order: put the words in the order they lead into each other.
/// 4. The stream: the words sit along a stream in that order. Drag across between two
///    of them to dam it: above, a still pool; below, the cut-off words stay on a dry bed.
/// 5. Release (only the words above the dam): drag each word down into the water to let it go, or up into the
///    cloud to save it for Sunday, when the cloud rains it back for a calm look.
struct ThoughtResetView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(OrbPalette.storageKey) private var orbPalette: OrbPalette = .midnight
    @Query(sort: \Loop.sortOrder) private var loops: [Loop]
    @Query private var laughs: [Laugh]
    @Query private var photos: [GroundingPhoto]
    @Query private var wins: [Win]
    @Query private var values: [PersonalValue]
    @Query private var reminders: [SavedReminder]

    private enum Step: Equatable { case choose, moment, breathe, pick, order, stream, release, closing }
    enum Destination { case water, cloud }

    @State private var step: Step = .choose
    @State private var momentStart = Date.now
    @State private var momentDone = false
    @State private var momentAnchor: AnyAnchor?
    /// What's helping in "just a moment". Nil while you choose.
    @State private var calm: CalmChoice?
    /// The one you chose last time comes first, a little stronger than the others.
    @AppStorage(CalmChoice.storageKey) private var lastCalm: CalmChoice = .breathe
    /// Words you picked in past spirals, newest first. Only ever what you tapped or typed
    /// here, never anything taken from your check-ins.
    @AppStorage(PastWords.storageKey) private var pastWords = ""
    /// Words you asked to forget: they never come back on their own.
    @AppStorage(PastWords.forgottenKey) private var forgottenWords = ""
    @State private var pool: [String] = []
    @State private var picked: [String] = []
    @State private var own = ""
    @State private var placed: [String: Destination] = [:]
    @State private var dragging: String?
    @State private var dragOffset: CGSize = .zero
    @State private var ripple = 0
    @State private var rippleX: CGFloat = 0.5
    @State private var closingRipple = 0
    @State private var breathStart = Date.now
    /// The orb breaking into light at the end of the breaths, which becomes the words.
    @State private var scattering = false
    @State private var cloudPuff = 0
    @State private var fuseTarget: String?
    @State private var fuseCount = 0
    @State private var bursts: [Burst] = []
    /// Whether the dam cut some words off.
    @State private var cutOff = false
    /// A word tapped in the rain cycle, to choose water or cloud without dragging.
    @State private var choosing: String?

    struct Burst: Identifiable {
        let id = UUID()
        let point: CGPoint
    }
    /// After a reset, one thing from Anchors, if you asked for something lighter.
    @State private var lighter: AnyAnchor?
    @FocusState private var typing: Bool

    var body: some View {
        NavigationStack {
            ZStack {
                ThemeBackground()
                // The sunset only fades in for the water and cloud, slowly, like evening arriving,
                // and leaves quickly so it's gone before the last screen's words appear.
                SunsetBackground()
                    .opacity(step == .release ? 1 : 0)
                    .animation(step == .release ? .easeInOut(duration: 1.8) : .easeOut(duration: 0.3), value: step)
                switch step {
                case .choose: chooseStep
                case .moment: momentStep
                case .breathe: breatheStep
                case .pick: pickStep
                case .order:
                    StreamOrderView(words: $picked) { go(.stream) }
                        .transition(.calmSwap())
                case .stream:
                    // Only the words above the dam go on to the water and the cloud.
                    // The ones you cut off stay behind on the dry bed.
                    StreamDamView(words: picked) { kept in
                        cutOff = kept.count < picked.count
                        picked = kept
                        go(kept.isEmpty ? .closing : .release)
                    }
                    .transition(.calmSwap())
                case .release: releaseStep
                case .closing: closingStep
                }
            }
            .animation(.calm, value: step)
            .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.7), trigger: fuseCount)
            .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.5), trigger: ripple)
            .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.5), trigger: cloudPuff)
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .keyboardDoneButton()
            .onAppear {
                if pool.isEmpty {
                    pool = ResetWords.pool(loops: loops.map(\.name), past: PastWords.list(pastWords))
                }
            }
        }
    }

    // MARK: - 0. How much right now?

    /// The more overwhelming the moment, the less the app should ask. So first:
    /// just a moment (one small thing for the body), or the whole way through.
    private var chooseStep: some View {
        VStack(spacing: 22) {
            Spacer()
            OrbView(palette: orbPalette, speed: 0.5, state: .resting, exercise: true)
                .frame(width: 130, height: 130)
            Text("what would help right now?")
                .font(.system(.title3, design: .serif))
            Spacer()
            VStack(spacing: 12) {
                Button("just a moment") {
                    calm = nil
                    momentDone = false
                    momentAnchor = AnyAnchor.random(laughs: laughs, photos: photos, wins: wins,
                                                    values: values, words: reminders)
                    go(.moment)
                }
                .buttonStyle(.paper)
                Button("work through it") { go(.breathe) }
                    .font(.body.weight(.medium))
                    .frame(minHeight: 44)
                // Quiet, but always here: the moment it matters most is this one.
                NavigationLink { SupportView() } label: {
                    Label("talk to someone", systemImage: "phone")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(minHeight: 44)
            }
            .padding(.bottom, 16)
        }
        .padding(.horizontal, 28)
        .transition(.calmSwap())
    }

    /// One small thing for the body, then one kind sentence and one thing from Anchors, done.
    private var momentStep: some View {
        ZStack {
            if momentDone {
                momentEnding
            } else if let calm {
                switch calm {
                case .breathe: momentBreathe
                case .hug:
                    VStack(spacing: 22) {
                        Spacer()
                        HugView(palette: orbPalette) { finishMoment() }
                        Spacer()
                        showMeNow
                    }
                    .padding(.horizontal, 28)
                    .transition(.calmSwap())
                case .ground:
                    // Grounding and tension each have their own quiet way out ("that's enough").
                    GroundingView { finishMoment() }
                        .transition(.calmSwap())
                case .tension:
                    TensionReleaseView { finishMoment() }
                        .transition(.calmSwap())
                }
            } else {
                calmChoices
            }
        }
        .transition(.calmSwap())
    }

    /// Breathe, hug, 5-4-3-2-1, or release tension: four soft words under the orb, no boxes.
    /// The one that helped last time comes first and sits a little stronger.
    private var calmChoices: some View {
        let order = [lastCalm] + CalmChoice.allCases.filter { $0 != lastCalm }
        return VStack(spacing: 22) {
            Spacer()
            OrbView(palette: orbPalette, speed: 0.5, state: .resting, exercise: true)
                .frame(width: 150, height: 150)
            Spacer()
            HStack(spacing: 14) {
                ForEach(order) { choice in
                    let first = choice == lastCalm
                    Button {
                        lastCalm = choice
                        momentStart = .now
                        withAnimation(.calm) { calm = choice }
                    } label: {
                        VStack(spacing: 8) {
                            Image(systemName: choice.symbol)
                                .font(.title3)
                                .foregroundStyle(.tint.opacity(first ? 1 : 0.55))
                            Text(choice.label)
                                .font(.system(first ? .body : .callout, design: .serif))
                                .foregroundStyle(first ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .frame(minWidth: 62, minHeight: 64)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            Spacer()
            showMeNow
        }
        .padding(.horizontal, 28)
        .transition(.calmSwap())
    }

    /// Two short breaths with the orb.
    private var momentBreathe: some View {
        TimelineView(.animation(paused: reduceMotion)) { timeline in
            let time = timeline.date.timeIntervalSince(momentStart)
            let length = ResetWords.breathLength * Double(ResetWords.momentBreaths)
            let inhaling = ResetWords.isInhaling(at: time) && time < length
            VStack(spacing: 22) {
                Spacer()
                OrbView(palette: orbPalette, speed: 0.5, state: .breathing, exercise: true)
                    .frame(width: 180, height: 180)
                    .scaleEffect(reduceMotion ? 0.85 : 0.7 + 0.35 * ResetWords.breath(at: min(time, length - 0.01)))
                Text(inhaling ? "breathe in as it grows" : "breathe out as it shrinks")
                    .font(.system(.title3, design: .serif))
                    .contentTransition(.opacity)
                    .animation(.easeInOut(duration: 0.6), value: inhaling)
                Spacer()
                showMeNow
            }
            .padding(.horizontal, 28)
            .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.5), trigger: inhaling)
        }
        .transition(.calmSwap())
        .task {
            try? await Task.sleep(for: .seconds(reduceMotion ? 3 : ResetWords.breathLength * Double(ResetWords.momentBreaths)))
            if !Task.isCancelled { finishMoment() }
        }
    }

    /// The kind sentence and one anchor, after whatever helped.
    private var momentEnding: some View {
        VStack(spacing: 22) {
            Spacer()
            OrbView(palette: orbPalette, speed: 0.5, state: .settling, exercise: true)
                .frame(width: 180, height: 180)
                .scaleEffect(0.85)
            Text("This is a hard moment, and it will pass. You don't have to solve anything right now.")
                .font(.system(.title3, design: .serif))
                .multilineTextAlignment(.center)
            if let momentAnchor {
                AnchorCard(anchor: momentAnchor)
                    .frame(maxWidth: .infinity)
                    .paperCard(padding: 14)
            }
            Spacer()
            Button("Done") { dismiss() }
                .buttonStyle(.paper)
                .padding(.bottom, 12)
        }
        .padding(.horizontal, 28)
        .transition(.calmSwap())
    }

    /// Nothing here is ever a wait: skip straight to the words.
    private var showMeNow: some View {
        Button("show me now") { finishMoment() }
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .frame(minHeight: 44)
            .padding(.bottom, 12)
    }

    private func finishMoment() {
        guard step == .moment, !momentDone else { return }
        withAnimation(.calm) { momentDone = true }
    }

    // MARK: - 1. Breathe

    /// The orb grows as you breathe in and shrinks as you breathe out, with the
    /// words to match and three small dots for the three breaths.
    private var breatheStep: some View {
        TimelineView(.animation(paused: reduceMotion)) { timeline in
            let time = timeline.date.timeIntervalSince(breathStart)
            // After the third breath out, nothing asks for another one.
            let finished = scattering || time >= ResetWords.breathLength * 3
            let inhaling = !finished && ResetWords.isInhaling(at: time)
            let done = min(Int(time / ResetWords.breathLength), 3)
            VStack(spacing: 30) {
                Spacer()
                DispersingOrb(palette: orbPalette, state: .breathing, dispersed: scattering)
                    .frame(width: 220, height: 220)
                    .scaleEffect(scattering ? 1 : 0.7 + 0.35 * (reduceMotion ? 0.5 : ResetWords.breath(at: min(time, ResetWords.breathLength * 3 - 0.01))))
                Text(inhaling ? "breathe in as it grows" : "breathe out as it shrinks")
                    .font(.system(.title3, design: .serif))
                    .contentTransition(.opacity)
                    .animation(.easeInOut(duration: 0.6), value: inhaling)
                    .opacity(finished ? 0 : 1)
                    .animation(.easeOut(duration: 0.4), value: finished)
                HStack(spacing: 10) {
                    ForEach(0..<3, id: \.self) { i in
                        Circle()
                            .fill(i < done ? AnyShapeStyle(.tint) : AnyShapeStyle(.tint.opacity(0.2)))
                            .frame(width: 8, height: 8)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Breath \(min(done + 1, 3)) of 3")
                Spacer()
                Text("tap to skip")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.bottom, 24)
            }
            .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.5), trigger: inhaling)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .onTapGesture { finishBreathing() }
        .transition(.calmSwap())
        .onAppear { breathStart = .now }
        .task {
            // Three breaths, then on to the words.
            try? await Task.sleep(for: .seconds(reduceMotion ? 3 : ResetWords.breathLength * 3 + 0.3))
            finishBreathing()
        }
    }

    /// The orb breaks into specks of light, and the words float in where they were.
    private func finishBreathing() {
        guard step == .breathe, !scattering else { return }
        if reduceMotion { go(.pick); return }
        scattering = true
        Task {
            try? await Task.sleep(for: .seconds(1.1))
            go(.pick)
        }
    }

    // MARK: - 2. Pick from floating words

    private var pickStep: some View {
        VStack(spacing: 16) {
            Text("what's in your head?")
                .font(.system(.title2, design: .serif).weight(.semibold))
                .padding(.top, 12)

            GeometryReader { proxy in
                TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { timeline in
                    let t = reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate
                    let spots = ResetWords.homes(for: pool, in: proxy.size)
                    ZStack {
                        ForEach(Array(pool.enumerated()), id: \.element) { index, word in
                            let home = spots[index]
                            let isPicked = picked.contains(word)
                            let isPast = PastWords.list(pastWords).contains(word.lowercased())
                            Button {
                                withAnimation(.calm) {
                                    if isPicked { picked.removeAll { $0 == word } } else { picked.append(word) }
                                }
                            } label: {
                                Text(word)
                                    .font(.system(.callout, design: .serif))
                                    .foregroundStyle(isPicked ? AnyShapeStyle(.white) : AnyShapeStyle(.primary.opacity(0.75)))
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 9)
                                    .background(isPicked ? AnyShapeStyle(.tint) : AnyShapeStyle(.tint.opacity(0.1)), in: Capsule())
                                    // A faint dot: you've had this one before.
                                    .overlay(alignment: .topTrailing) {
                                        if isPast {
                                            Circle()
                                                .fill(.tint.opacity(0.45))
                                                .frame(width: 5, height: 5)
                                                .offset(x: -6, y: 3)
                                        }
                                    }
                                    .fixedSize()
                            }
                            .buttonStyle(.plain)
                            .contextMenu {
                                if isPast {
                                    Button("forget this word", systemImage: "xmark") { forget(word) }
                                }
                            }
                            .position(x: home.x + 10 * Rhythm.sway(t, beats: 0.5, phase: Double(index) * 1.3),
                                      y: home.y + 8 * Rhythm.sway(t, beats: 0.5, phase: Double(index) * 0.9 + .pi / 2))
                            .accessibilityAddTraits(isPicked ? .isSelected : [])
                        }
                    }
                }
            }
            .sensoryFeedback(.selection, trigger: picked.count)

            HStack {
                TextField("or a word of your own", text: $own)
                    .focused($typing)
                    .submitLabel(.done)
                    .onSubmit(addOwn)
                if !own.trimmingCharacters(in: .whitespaces).isEmpty {
                    Button("Add", action: addOwn).font(.subheadline.weight(.semibold))
                }
            }
            .paperCard(padding: 14)

            Button(picked.isEmpty ? "Skip" : "Next") {
                pastWords = PastWords.remember(picked, in: pastWords, forgotten: PastWords.list(forgottenWords))
                go(picked.isEmpty ? .closing : picked.count > 1 ? .order : .stream)
            }
                .buttonStyle(.paper)
                .padding(.bottom, 8)
        }
        .padding(.horizontal, 20)
        .transition(.calmSwap())
    }

    /// Forget a past word for good: it leaves the screen now and never comes back on its own.
    private func forget(_ shown: String) {
        let word = shown.lowercased()
        pastWords = PastWords.join(PastWords.list(pastWords).filter { $0 != word })
        let forgotten = PastWords.list(forgottenWords)
        if !forgotten.contains(word) { forgottenWords = PastWords.join(forgotten + [word]) }
        let isOwnLoop = loops.contains { $0.name.lowercased() == word }
        withAnimation(.calm) {
            picked.removeAll { $0.lowercased() == word }
            if !isOwnLoop && !ResetWords.common.contains(word) { pool.removeAll { $0.lowercased() == word } }
        }
    }

    private func addOwn() {
        let word = own.trimmingCharacters(in: .whitespacesAndNewlines)
        own = ""
        typing = false
        guard !word.isEmpty else { return }
        // Typing a word again on purpose brings it back, even if you once forgot it.
        forgottenWords = PastWords.join(PastWords.list(forgottenWords).filter { $0 != word.lowercased() })
        withAnimation(.calm) {
            if !pool.contains(word) { pool.append(word) }
            if !picked.contains(word) { picked.append(word) }
        }
    }

    // MARK: - 3. Water or cloud

    /// Drag each word down into the water to let it go, or up into the cloud
    /// for Sunday. Drop one word onto another and they melt into one thought.
    /// Everything moves softly: words bob while they wait, the water rises a
    /// little to meet a word near it, the cloud glows when one comes close, and
    /// each landing has its own small moment (bubbles, or a puff of the cloud).
    private var releaseStep: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let cloudCenter = CGPoint(x: size.width / 2, y: 70)
            let waterTop = size.height - 150
            let live = dragging.flatMap { word in homes(in: size)[word].map { CGPoint(x: $0.x + dragOffset.width, y: $0.y + dragOffset.height) } }
            let nearWater = live.map { $0.y > waterTop - 90 } ?? false
            let nearCloud = live.map { $0.y < cloudCenter.y + 110 } ?? false
            TimelineView(.animation(minimumInterval: 1 / 60, paused: reduceMotion)) { timeline in
                let t = reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate
                ZStack {
                    // The cloud drifts a little, glows when a word comes near, and puffs when it takes one.
                    VStack(spacing: 4) {
                        Cloud()
                            .fill(Color(light: 0xE6EBF2, dark: 0x3A4152))
                            .frame(width: 150, height: 60)
                            .shadow(color: orbPalette.colors[2].opacity(nearCloud ? 0.8 : 0), radius: nearCloud ? 18 : 0)
                            .shadow(color: .black.opacity(0.06), radius: 8, y: 4)
                            .scaleEffect(1 + 0.05 * CGFloat(saved.count) + (nearCloud ? 0.05 : 0))
                            .keyframeAnimator(initialValue: 1.0, trigger: cloudPuff) { content, scale in
                                content.scaleEffect(scale)
                            } keyframes: { _ in
                                SpringKeyframe(1.18, duration: 0.25, spring: .bouncy)
                                SpringKeyframe(1.0, duration: 0.6, spring: .smooth)
                            }
                        Text("sunday")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .position(x: cloudCenter.x + 6 * sin(t * 0.25), y: cloudCenter.y + 10 + 3 * sin(t * 0.4))
                    .animation(.spring(duration: 0.4), value: nearCloud)

                    ReleaseWater(color: orbPalette.colors[0], ripple: ripple, rippleX: rippleX, swell: nearWater ? 1 : 0)
                        .frame(height: 170)
                        .overlay(alignment: .bottom) {
                            Text("let go")
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.85))
                                .padding(.bottom, 30)
                        }
                        .frame(maxHeight: .infinity, alignment: .bottom)
                        .ignoresSafeArea(edges: .bottom)
                        .animation(.spring(duration: 0.5), value: nearWater)

                    ForEach(bursts) { burst in
                        BubbleBurst(color: .white)
                            .frame(width: 120, height: 160)
                            .position(burst.point)
                            .allowsHitTesting(false)
                    }

                    let spots = homes(in: size)
                    ForEach(Array(picked.enumerated()), id: \.element) { index, word in
                        if let home = spots[word] {
                            releaseWord(word, home: home, bob: CGFloat(5 * Rhythm.sway(t, beats: 1.5, phase: Double(index) * 1.7)),
                                        cloud: cloudCenter, waterTop: waterTop, size: size)
                        }
                    }
                }
            }
        }
        .transition(.calmSwap())
        .confirmationDialog(choosing ?? "", isPresented: Binding(get: { choosing != nil }, set: { if !$0 { choosing = nil } }),
                            titleVisibility: .visible) {
            if let word = choosing {
                Button("Let it go") { rippleX = 0.5; place(word, .water); choosing = nil }
                Button("Save for Sunday") { place(word, .cloud); choosing = nil }
            }
        }
    }

    private var saved: [String] { placed.filter { $0.value == .cloud }.map(\.key) }

    /// Where each waiting word rests: spread across the middle in a soft zigzag.
    private func homes(in size: CGSize) -> [String: CGPoint] {
        var result: [String: CGPoint] = [:]
        let count = picked.count
        // Fewer to a row when the orbs are big, so they never overlap.
        let biggest = picked.map(ResetWords.orbSize(for:)).max() ?? 90
        let perRow = min(max(count, 1), biggest > size.width / 3.4 ? 2 : 3)
        for (index, word) in picked.enumerated() {
            let row = index / perRow, col = index % perRow
            let inRow = min(perRow, count - row * perRow)
            let x = size.width * CGFloat(col + 1) / CGFloat(inRow + 1)
            let y = size.height * 0.4 + CGFloat(row) * (biggest + 24) + (col.isMultiple(of: 2) ? -12 : 12)
            result[word] = CGPoint(x: x, y: y)
        }
        return result
    }

    private func releaseWord(_ word: String, home: CGPoint, bob: CGFloat, cloud: CGPoint, waterTop: CGFloat, size: CGSize) -> some View {
        let destination = placed[word]
        let isDragging = dragging == word
        let isFuseTarget = fuseTarget == word
        let target: CGSize = switch destination {
        case .water: CGSize(width: 0, height: waterTop + 70 - home.y)
        case .cloud: CGSize(width: cloud.x - home.x, height: cloud.y - home.y)
        case nil: isDragging ? dragOffset : CGSize(width: 0, height: bob)
        }
        // Stretch a little in the direction it's being pulled, like something soft.
        let stretch = isDragging ? min(hypot(dragOffset.width, dragOffset.height) / 900, 0.12) : 0
        let fused = word.contains(" + ")
        let diameter = ResetWords.orbSize(for: word)
        return ZStack {
            MiniOrb(color: fused ? orbPalette.colors[0] : orbPalette.colors[1], seed: Double(word.count))
            Text(word.replacingOccurrences(of: " + ", with: "\n+ "))
                .font(.system(.footnote, design: .serif).weight(.semibold))
                .foregroundStyle(FeelingWords.ink(on: orbPalette))
                .multilineTextAlignment(.center)
                .lineLimit(fused ? 3 : 2)
                .minimumScaleFactor(0.85)
                .padding(.horizontal, diameter * 0.14)
        }
        .frame(width: diameter, height: diameter)
        .contentShape(Circle())
        .scaleEffect(x: 1 + stretch, y: 1 - stretch * 0.6)
        .scaleEffect(destination == nil ? (isDragging ? 1.1 : isFuseTarget ? 1.15 : 1) : (destination == .water ? 0.5 : 0.2))
        .blur(radius: destination == .water ? 6 : 0)
        .opacity(destination == nil ? 1 : 0)
        .offset(target)
        .position(home)
        .animation(.spring(duration: 0.35, bounce: 0.4), value: isFuseTarget)
        .gesture(
            DragGesture(minimumDistance: 2)
                .onChanged { value in
                    guard placed[word] == nil else { return }
                    dragging = word
                    dragOffset = value.translation
                    let point = CGPoint(x: home.x + value.translation.width, y: home.y + value.translation.height)
                    fuseTarget = homes(in: size).first { other, spot in
                        other != word && placed[other] == nil && hypot(spot.x - point.x, spot.y - point.y) < 60
                    }?.key
                }
                .onEnded { value in
                    let point = CGPoint(x: home.x + value.translation.width, y: home.y + value.translation.height)
                    if let other = fuseTarget {
                        fuse(word, into: other)
                    } else if point.y > waterTop - 20 {
                        rippleX = min(max(point.x / max(size.width, 1), 0.1), 0.9)
                        bursts.append(Burst(point: CGPoint(x: point.x, y: waterTop + 20)))
                        place(word, .water)
                    } else if point.y < cloud.y + 70 {
                        place(word, .cloud)
                    } else {
                        withAnimation(.spring(duration: 0.6, bounce: 0.4)) { dragOffset = .zero }
                        dragging = nil
                    }
                    fuseTarget = nil
                }
        )
        .onTapGesture { choosing = word }
        .allowsHitTesting(destination == nil)
        .zIndex(isDragging ? 10 : 0)
        .accessibilityElement()
        .accessibilityLabel(word)
        .accessibilityHint("Drag down to let it go, or up to save it for Sunday")
        .accessibilityAction(named: "Let it go") { rippleX = home.x / max(size.width, 1); place(word, .water) }
        .accessibilityAction(named: "Save for Sunday") { place(word, .cloud) }
    }

    /// Two words melt into one thought, where the second one was.
    private func fuse(_ word: String, into other: String) {
        withAnimation(.spring(duration: 0.6, bounce: 0.35)) {
            guard let index = picked.firstIndex(of: other) else { return }
            picked[index] = other + " + " + word
            picked.removeAll { $0 == word }
            dragging = nil
            dragOffset = .zero
        }
        fuseCount += 1
    }

    private func place(_ word: String, _ destination: Destination) {
        withAnimation(destination == .water ? .easeIn(duration: 0.9) : .spring(duration: 0.8, bounce: 0.2)) {
            placed[word] = destination
            dragging = nil
            dragOffset = .zero
        }
        if destination == .cloud {
            context.insert(ParkedThought(text: word))
            try? context.save()
            ReminderScheduler.scheduleSundayReview()
            Task {
                try? await Task.sleep(for: .milliseconds(550))
                cloudPuff += 1
            }
        } else {
            Task {
                try? await Task.sleep(for: .milliseconds(500))
                ripple += 1
            }
        }
        if picked.allSatisfy({ placed[$0] != nil }) {
            Task {
                try? await Task.sleep(for: .seconds(1.8))
                go(.closing)
            }
        }
    }

    // MARK: - A calm close

    private var closingStep: some View {
        VStack(spacing: 18) {
            Spacer()
            // Everything the orb became on the way (words, water, stones) gathers back into it.
            GatheringOrb(palette: orbPalette) {
                OrbView(palette: orbPalette, state: .settling, ripple: closingRipple)
            }
            .frame(width: 140, height: 140)
            .task {
                try? await Task.sleep(for: .seconds(GatheringOrb<EmptyView>.duration))
                closingRipple += 1
            }
            Text(closingMessage)
                .font(.system(.title3, design: .serif))
                .multilineTextAlignment(.center)
            if let lighter {
                AnchorCard(anchor: lighter)
                    .frame(maxWidth: .infinity)
                    .paperCard(padding: 14)
                    .transition(.scale(scale: 0.9).combined(with: .opacity))
            } else if let any = AnyAnchor.random(laughs: laughs, photos: photos, wins: wins,
                                                 values: values, words: reminders) {
                Button("Want something lighter?", systemImage: "face.smiling") {
                    withAnimation(.calm) { lighter = any }
                }
                .font(.subheadline)
            }
            Spacer()
            Button("Done") { dismiss() }
                .buttonStyle(.paper)
                .padding(.bottom, 12)
        }
        .padding(.horizontal, 28)
        .transition(.calmSwap())
    }

    private var closingMessage: String {
        if picked.isEmpty { return cutOff ? "You stopped it there. That's enough for now." : "You slowed down. That's enough for now." }
        if saved.isEmpty { return "Let go, for now. It can come back, and that's okay." }
        return "Saved for Sunday. You don't have to carry it until then."
    }

    private func go(_ next: Step) {
        withAnimation(.calm) { step = next }
    }
}

/// The words and timings behind "i'm spiraling".
enum ResetWords {
    /// One short breath for a hard moment: three seconds in, five out, no hold.
    /// (Shorter than the orb's resting breath, so it never feels like a task.)
    static let inhale = 3.0
    static let exhale = 5.0
    static let breathLength = inhale + exhale
    /// How many breaths "just a moment" takes when you choose to breathe.
    static let momentBreaths = 2

    /// The first part of each breath is breathing in.
    static func isInhaling(at time: Double) -> Bool {
        time.truncatingRemainder(dividingBy: breathLength) < inhale
    }

    /// How full the breath is, 0 to 1, at a moment in time.
    static func breath(at time: Double) -> Double {
        func ease(_ x: Double) -> Double { let x = min(max(x, 0), 1); return x * x * (3 - 2 * x) }
        let phase = time.truncatingRemainder(dividingBy: breathLength)
        return phase < inhale ? ease(phase / inhale) : 1 - ease((phase - inhale) / exhale)
    }

    /// A few heavy words, each a different kind of weight, so none repeat each other.
    static let common = ["not enough", "what if", "too late", "alone", "wasted time", "pressure", "ashamed", "tired"]

    /// The words that drift by: your loops first, then common ones that don't
    /// overlap with them (no "behind" when you have "Falling behind"). Nine at most,
    /// so they fit on screen with room to breathe.
    /// Your loops first, then up to four words you picked in past spirals, then common words.
    static func pool(loops: [String], past: [String] = [], limit: Int = 9) -> [String] {
        var result: [String] = []
        for name in loops.map({ $0.lowercased() }) where !result.contains(name) && result.count < 4 {
            result.append(name)
        }
        var fromPast = 0
        for word in past where !result.contains(word) && fromPast < PastWords.shown && result.count < limit {
            result.append(word)
            fromPast += 1
        }
        let taken = Set(result.flatMap { $0.split(separator: " ").map(String.init) })
        for word in common where result.count < limit {
            let parts = word.split(separator: " ").map(String.init)
            if !result.contains(word) && taken.isDisjoint(with: parts) { result.append(word) }
        }
        return result
    }

    /// An orb just big enough for its word: the longest line plus a soft margin,
    /// never tiny and never huge. A melted pair stacks its words, so it's a little taller.
    static func orbSize(for word: String) -> CGFloat {
        let parts = word.components(separatedBy: " + ")
        let longest = CGFloat(parts.map(\.count).max() ?? 0)
        let size = longest * 7.8 + 40 + CGFloat(parts.count - 1) * 18
        return min(max(size, 66), 140)
    }

    /// About how wide a word's capsule is, so it can be kept on screen.
    static func width(of word: String) -> CGFloat { CGFloat(word.count) * 8.5 + 32 }

    /// A loose, scattered spot for each word, always fully on screen and never
    /// on top of each other: two short words share a row, a long one gets its own.
    static func homes(for words: [String], in size: CGSize) -> [CGPoint] {
        var rows: [[Int]] = []
        for (index, word) in words.enumerated() {
            let wide = width(of: word) > size.width * 0.44
            if let last = rows.last, last.count == 1, !wide, width(of: words[last[0]]) <= size.width * 0.44 {
                rows[rows.count - 1].append(index)
            } else {
                rows.append([index])
            }
        }
        let cellH = size.height / CGFloat(max(rows.count, 1))
        var result = Array(repeating: CGPoint.zero, count: words.count)
        for (r, row) in rows.enumerated() {
            let y = cellH * (CGFloat(r) + 0.5)
            for (c, index) in row.enumerated() {
                let stagger: CGFloat = r.isMultiple(of: 2) ? -0.05 : 0.05
                var x = row.count == 1 ? size.width * (0.5 + stagger * 2) : size.width * ((c == 0 ? 0.27 : 0.73) + stagger)
                let half = width(of: words[index]) / 2 + 12
                x = min(max(x, half), max(half, size.width - half))
                let nudgeY = CGFloat(((index * 53) % 17) - 8) * cellH / 70
                result[index] = CGPoint(x: x, y: y + nudgeY)
            }
        }
        return result
    }
}

/// The small things for the body in "just a moment".
enum CalmChoice: String, CaseIterable, Identifiable {
    case breathe, hug, ground, tension

    static let storageKey = "lastCalmChoice"
    var id: String { rawValue }

    var label: String {
        switch self {
        case .breathe: "breathe"
        case .hug: "hug"
        case .ground: "5-4-3-2-1"
        case .tension: "release"
        }
    }

    var symbol: String {
        switch self {
        case .breathe: "wind"
        case .hug: "heart"
        case .ground: "hand.raised"
        case .tension: "figure.cooldown"
        }
    }
}

/// Words you picked in past spirals, kept on this device as a short list, newest first.
enum PastWords {
    static let storageKey = "spiralPastWords"
    static let forgottenKey = "spiralForgottenWords"
    /// How many come back among the floating words.
    static let shown = 4
    /// How many are kept at all.
    static let kept = 12

    static func list(_ stored: String) -> [String] {
        stored.split(separator: "\n").map(String.init).filter { !$0.isEmpty }
    }

    static func join(_ words: [String]) -> String { words.joined(separator: "\n") }

    /// Adds this spiral's picks to the front, skipping forgotten ones and repeats.
    static func remember(_ picks: [String], in stored: String, forgotten: [String]) -> String {
        var result: [String] = []
        for word in picks.map({ $0.lowercased() }) + list(stored)
        where !word.isEmpty && !forgotten.contains(word) && !result.contains(word) {
            result.append(word)
        }
        return join(Array(result.prefix(kept)))
    }
}
