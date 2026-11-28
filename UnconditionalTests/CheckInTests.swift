import Foundation
import SwiftUI
import Testing
import SwiftData
@testable import Unconditional

/// Words: feeling words offered after a slide, and how kept words are written down.
@MainActor
struct FeelingWordsTests {
    /// Every heavier (or lighter) word Words can offer: the general lists and every theme.
    private var anyHeavy: Set<String> { Set(FeelingWords.heavy + WordThemes.all.flatMap(\.heavy)) }
    private var anyLight: Set<String> { Set(FeelingWords.light + WordThemes.all.flatMap(\.light)) }

    @Test("Sliding heavier offers heavier words, and lighter offers lighter ones")
    func sideMatchesSlide() {
        let heavy = FeelingWords.related(to: "exam", leaning: -0.7)
        let light = FeelingWords.related(to: "exam", leaning: 0.7)
        #expect(heavy.count == 6)
        #expect(heavy.allSatisfy(anyHeavy.contains))
        #expect(light.allSatisfy(anyLight.contains))
        #expect(!heavy.contains("exam"))
    }

    @Test("Your word's theme comes first: failure offers words about failing")
    func specificToTheWord() throws {
        let failure = try #require(WordThemes.all.first { $0.name == "failure" })
        #expect(WordThemes.theme(for: "Failure", embedding: nil)?.name == "failure")
        #expect(WordThemes.theme(for: "my job", embedding: nil)?.name == "work")
        #expect(WordThemes.theme(for: "father", embedding: nil)?.name == "family")
        #expect(WordThemes.theme(for: "worthless", embedding: nil)?.name == "self-worth")
        #expect(WordThemes.theme(for: "not good enough", embedding: nil)?.name == "self-worth")
        let heavy = FeelingWords.related(to: "failure", leaning: -0.4, count: 5)
        let light = FeelingWords.related(to: "failure", leaning: 0.4, count: 5)
        #expect(heavy.filter(failure.heavy.contains).count >= 3)
        #expect(light.filter(failure.light.contains).count >= 3)
    }

    @Test("Words you already kept aren't offered again, and 'show others' changes them")
    func excludesAndShuffles() {
        let used: Set = ["sad", "lonely", "stuck"]
        let first = FeelingWords.related(to: "down", leaning: -0.5, excluding: used)
        #expect(first.allSatisfy { !used.contains($0) })
        let next = FeelingWords.related(to: "down", leaning: -0.5, excluding: used, shuffle: 1)
        #expect(Set(first) != Set(next))
    }

    @Test("A little heavier and a lot heavier offer different words")
    func strengths() {
        let little = FeelingWords.related(to: "exam", leaning: -0.3)
        let lot = FeelingWords.related(to: "exam", leaning: -0.9)
        #expect(Set(little).isDisjoint(with: lot))
        #expect(Set(FeelingWords.light).count == FeelingWords.light.count)
        #expect(Set(FeelingWords.heavy).count == FeelingWords.heavy.count)
        for theme in WordThemes.all {
            #expect(Set(theme.heavy).isDisjoint(with: theme.light), "\(theme.name)")
        }
    }

    @Test("The same word brings different suggestions from one slide to the next")
    func variesBetweenSlides() {
        let one = FeelingWords.related(to: "tired", leaning: -0.3, seed: 1)
        let two = FeelingWords.related(to: "tired", leaning: -0.3, seed: 500)
        #expect(one.count == 6 && two.count == 6)
        #expect(Set(one) != Set(two))
        #expect(FeelingWords.heavyMild.count >= 60 && FeelingWords.lightStrong.count >= 60)
    }

    @Test("Each bubble looks a little different, and the same word always looks the same")
    func shades() {
        let a = FeelingWords.bubbleShade(index: 0, word: "calm")
        let b = FeelingWords.bubbleShade(index: 1, word: "warm")
        #expect(a.hue != b.hue)
        #expect(FeelingWords.bubbleShade(index: 0, word: "calm").hue == a.hue)
    }

    @Test("A small slide is in between, and offers both sides")
    func inBetween() {
        #expect(FeelingWords.describe(0.05) == "in between")
        let both = FeelingWords.related(to: "okay", leaning: 0, count: 12)
        #expect(both.contains(where: anyHeavy.contains))
        #expect(both.contains(where: anyLight.contains))
    }

    @Test("How far you slide is written in plain words")
    func describe() {
        #expect(FeelingWords.describe(-0.3) == "heavier, a little")
        #expect(FeelingWords.describe(0.6) == "lighter, quite")
        #expect(FeelingWords.describe(-1) == "heavier, a lot")
    }

    @Test("Kept words become one line of the entry, and lean on average")
    func compose() {
        let words = [KeptWord(word: "tired", lean: -0.9), KeptWord(word: "hopeful", lean: 0.3)]
        #expect(FeelingWords.compose(words) == "tired (heavier, a lot) · hopeful (lighter, a little)")
        #expect(abs(FeelingWords.averageLean(words) - -0.3) < 0.0001)
        #expect(FeelingWords.averageLean([]) == 0)
    }

    @Test("Kept words can be read back from the entry")
    func parse() {
        let words = [KeptWord(word: "tired", lean: -0.9), KeptWord(word: "cared for", lean: 0.6), KeptWord(word: "meh", lean: 0)]
        let back = FeelingWords.parse(FeelingWords.compose(words))
        #expect(back.map(\.word) == ["tired", "cared for", "meh"])
        #expect(back.map(\.lean) == [-0.9, 0.6, 0])
        #expect(FeelingWords.parse("Just some writing").isEmpty)
    }

    @Test("Only the first typed word is used, tidied")
    func firstWord() {
        #expect(FeelingWords.firstWord(of: "  Tired, really tired ") == "tired")
        #expect(FeelingWords.firstWord(of: "   ") == nil)
    }
}

/// One check-in for every kind of moment.
@MainActor
struct CheckInTests {
    @Test("Hard and good starting points are both offered, taking turns")
    func promptsMixed() {
        let mixed = SituationPrompts.mixed
        #expect(mixed.count == SituationPrompts.all.count + SituationPrompts.goodOnes.count)
        #expect(mixed[0].title == SituationPrompts.all[0].title)
        #expect(mixed[1].title == SituationPrompts.goodOnes[0].title)
        #expect(Set(mixed.map(\.id)).count == mixed.count)
    }

    @Test("Words is a text kind of entry")
    func wordsIsText() {
        #expect(EntryKind.words.isText)
        #expect(EntryKind.allCases.count == 4)
    }
}

/// One step at a time: the faint next print, and the whole path from above.
@MainActor
struct NextStepTests {
    @Test("A next step asks if it's too big only after a few untouched days")
    func feelsBig() {
        let path = StepPath(title: "Finding a job")
        let day = Date(timeIntervalSince1970: 1_795_910_400)
        #expect(!path.nextFeelsBig(now: day))
        path.setNext("  Write the whole cover letter ", now: day)
        #expect(path.nextStep == "Write the whole cover letter")
        #expect(!path.nextFeelsBig(now: day.addingTimeInterval(86_400)))
        #expect(path.nextFeelsBig(now: day.addingTimeInterval(3 * 86_400)))
        // Making it smaller starts the clock again.
        path.setNext("Open the document", now: day.addingTimeInterval(3 * 86_400))
        #expect(!path.nextFeelsBig(now: day.addingTimeInterval(4 * 86_400)))
        path.setNext("")
        #expect(path.nextSetAt == nil)
    }

    @Test("Seen from above, the whole trail fits on screen however long it is")
    func trailFits() {
        let size = CGSize(width: 390, height: 760)
        for count in [1, 5, 40, 300] {
            let points = TrailLayout.points(count: count, in: size)
            #expect(points.count == count)
            #expect(points.allSatisfy { $0.x > 0 && $0.x < size.width && $0.y > 0 && $0.y < size.height })
            if count > 1 { #expect(points.first!.y > points.last!.y) }
        }
        #expect(TrailLayout.printHeight(count: 300, in: size) < TrailLayout.printHeight(count: 5, in: size))
    }
}

/// A hard day on a path: the tide comes in and goes out.
@MainActor
struct TideTests {
    @Test("The tide rises with how hard it felt, but never covers the whole screen")
    func reach() {
        #expect(Footstep.tideReach(heaviness: 0) < Footstep.tideReach(heaviness: 1))
        #expect(Footstep.tideReach(heaviness: 5) == Footstep.tideReach(heaviness: 1))
        #expect(Footstep.tideReach(heaviness: 1) < 0.7)
    }

    @Test("It comes in, holds, and goes back out completely")
    func surge() {
        #expect(SandBackground.surge(elapsed: 0) == 0)
        #expect(SandBackground.surge(elapsed: 2) == 1)
        #expect(SandBackground.surge(elapsed: 4) > 0)
        #expect(SandBackground.surge(elapsed: 4) < 1)
        #expect(SandBackground.surge(elapsed: SandBackground.surgeDuration) == 0)
    }

    @Test("A print is dry above the water and wet below it")
    func wetness() {
        #expect(WashablePrint.wetness(printY: 100, waterY: 300) == 0)
        #expect(WashablePrint.wetness(printY: 330, waterY: 300) == 0.5)
        #expect(WashablePrint.wetness(printY: 900, waterY: 300) == 1)
    }
}

/// Reflect, on your mind lately, and the map's sun.
@MainActor
struct ReflectTests {
    @Test("Loops compare this month with the month before, in plain words")
    func trends() throws {
        let container = try AppSchema.inMemoryContainer()
        let context = container.mainContext
        let now = Date(timeIntervalSince1970: 1_790_000_000)
        let loop = Loop(name: "Falling behind", coreBelief: "", pattern: "", sortOrder: 0)
        context.insert(loop)
        for days in [1.0, 2, 40, 41, 42, 43] {
            let entry = Entry(kind: .write, text: "x", createdAt: now.addingTimeInterval(-days * 86_400))
            context.insert(entry)
            entry.loop = loop
        }
        let good = Entry(kind: .write, text: "nice", createdAt: now.addingTimeInterval(-86_400))
        context.insert(good)
        good.isGood = true

        let trends = LoopTrend.trends(entries: try context.fetch(FetchDescriptor<Entry>()), loops: [loop], now: now)
        let falling = try #require(trends.first { !$0.isGood })
        #expect(falling.recent == 2)
        #expect(falling.before == 4)
        #expect(falling.sentence == "Falling behind came up less than the month before.")
        #expect(trends.contains { $0.isGood && $0.recent == 1 })
        #expect(LoopTrend.headline(trends) == falling)
    }

    @Test("Entries are grouped by month, newest first")
    func months() {
        let calendar = Calendar(identifier: .gregorian)
        let a = Entry(kind: .write, text: "a", createdAt: Date(timeIntervalSince1970: 1_790_000_000))
        let b = Entry(kind: .write, text: "b", createdAt: Date(timeIntervalSince1970: 1_790_000_000 - 40 * 86_400))
        let months = BranchMonth.group([b, a], calendar: calendar)
        #expect(months.count == 2)
        #expect(months.first?.entries.first?.text == "a")
    }

    @Test("Sunday is the day for the look-back")
    func sunday() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let sunday = Date(timeIntervalSince1970: 1_795_910_400) // 2026-11-29
        #expect(ReminderScheduler.isReviewDay(sunday, calendar: calendar))
        #expect(!ReminderScheduler.isReviewDay(sunday.addingTimeInterval(86_400), calendar: calendar))
    }
}

/// I'm spiraling: breathing, floating words.
@MainActor
struct SpiralingTests {
    @Test("A short breath fills over three seconds and empties over five")
    func breath() {
        #expect(ResetWords.breath(at: 0) == 0)
        #expect(ResetWords.breath(at: 3) == 1)
        #expect(ResetWords.breath(at: 5.5) > 0 && ResetWords.breath(at: 5.5) < 1)
        #expect(ResetWords.breath(at: 8) == 0)
        #expect(ResetWords.isInhaling(at: 2.9) && !ResetWords.isInhaling(at: 3.1))
    }

    @Test("The hug wraps in, squeezes three times, and lets go")
    func hug() {
        #expect(HugView.hold(at: 0) == 0)
        #expect(HugView.hold(at: HugView.arrive) == 1)
        #expect(HugView.hold(at: HugView.length) == 0)
        #expect(HugView.press(at: 1) == 0)
        #expect(HugView.press(at: HugView.arrive + HugView.squeeze / 2) > 0.99)
        #expect(HugView.squeezeIndex(at: HugView.length) == HugView.squeezes - 1)
        #expect(HugView.length >= 20 && HugView.length <= 30)
    }

    @Test("Your loops float first, then words that don't overlap them, nine at most")
    func pool() {
        let words = ResetWords.pool(loops: ["Falling behind", "Wasted effort"])
        #expect(words.first == "falling behind")
        #expect(Set(words).count == words.count)
        #expect(words.count <= 9)
        // "wasted time" shares a word with a loop, so it stays out.
        #expect(!words.contains("wasted time"))
    }

    @Test("Past spiral words come back, a few at most, and forgotten ones never do")
    func pastWords() {
        var stored = PastWords.remember(["Deadline", "alone"], in: "", forgotten: [])
        #expect(PastWords.list(stored) == ["deadline", "alone"])
        stored = PastWords.remember(["alone", "my sister"], in: stored, forgotten: ["deadline"])
        #expect(PastWords.list(stored) == ["alone", "my sister"])
        let many = PastWords.join((1...10).map { "word \($0)" })
        let pool = ResetWords.pool(loops: ["Not good enough"], past: PastWords.list(many))
        #expect(pool.first == "not good enough")
        #expect(pool.filter { $0.hasPrefix("word ") }.count == PastWords.shown)
        #expect(pool.count <= 9)
        let long = PastWords.remember((1...30).map { "w\($0)" }, in: "", forgotten: [])
        #expect(PastWords.list(long).count == PastWords.kept)
    }

    @Test("Each orb fits its word: never tiny, never huge")
    func orbSizes() {
        #expect(ResetWords.orbSize(for: "alone") >= 66)
        #expect(ResetWords.orbSize(for: "alone") < ResetWords.orbSize(for: "career indecision"))
        #expect(ResetWords.orbSize(for: String(repeating: "a", count: 60)) == 140)
        #expect(ResetWords.orbSize(for: "not enough + alone") > ResetWords.orbSize(for: "not enough"))
        #expect(FeelingWords.orbSize(for: "ok", small: true) == 60)
        #expect(FeelingWords.orbSize(for: "calm", small: true) < FeelingWords.orbSize(for: "overwhelmed", small: true))
    }

    @Test("Floating words stay fully on screen and never sit on each other")
    func homes() {
        let size = CGSize(width: 350, height: 420)
        let words = ResetWords.pool(loops: ["Career indecision", "Not good enough", "Comparing myself"])
        let spots = ResetWords.homes(for: words, in: size)
        let boxes = zip(words, spots).map { word, p in
            CGRect(x: p.x - ResetWords.width(of: word) / 2, y: p.y - 18, width: ResetWords.width(of: word), height: 36)
        }
        for box in boxes {
            #expect(box.minX >= 0 && box.maxX <= size.width)
        }
        for i in boxes.indices {
            for j in boxes.indices where j > i {
                #expect(!boxes[i].intersects(boxes[j]))
            }
        }
    }
}

/// Head and heart, and damming the stream in i'm spiraling.
@MainActor
struct HeadHeartAndStreamTests {
    @Test("Head and heart: in tune is no gap, far apart is a big one")
    func gap() {
        #expect(HeadAndHeart.gap(head: 0.8, heart: 0.8) == 0)
        #expect(HeadAndHeart.gap(head: 0.9, heart: 0.2) > HeadAndHeart.noticeable)
        #expect(HeadAndHeart.gap(head: 2, heart: -1) == 1)
    }

    @Test("The message names a gap only when there is one")
    func message() {
        #expect(HeadAndHeart.message(gap: 0.6).contains("different times"))
        #expect(HeadAndHeart.message(gap: 0.05).contains("agree"))
        // Both heavy is in tune, the same as both light.
        #expect(HeadAndHeart.gap(head: 0.1, heart: 0.15) < HeadAndHeart.noticeable)
    }

    @Test("Only a line across most of the stream builds the dam")
    func crossing() {
        let size = CGSize(width: 390, height: 760)
        let y: CGFloat = 400
        let c = StreamDrawing.centerX(y: y, size: size)
        let w = StreamDrawing.width(size: size)
        let across = [CGPoint(x: c - w, y: y), CGPoint(x: c + w, y: y + 10)]
        let short = [CGPoint(x: c - 10, y: y), CGPoint(x: c + 10, y: y)]
        let down = [CGPoint(x: c - w, y: y - 300), CGPoint(x: c + w, y: y + 300)]
        #expect(StreamDrawing.crossesStream(across, size: size))
        #expect(!StreamDrawing.crossesStream(short, size: size))
        #expect(!StreamDrawing.crossesStream(down, size: size))
        #expect(!StreamDrawing.crossesStream([], size: size))
    }

    @Test("The dam goes between two words: the ones above stay, the rest are cut off")
    func damBetweenWords() {
        let size = CGSize(width: 390, height: 760)
        let spots = StreamDrawing.wordSpots(count: 4, size: size)
        #expect(spots.count == 4)
        #expect(zip(spots, spots.dropFirst()).allSatisfy { $0.y < $1.y })
        let between = (spots[1].y + spots[2].y) / 2
        #expect(StreamDrawing.cutIndex(atY: between, spots: spots) == 2)
        #expect(StreamDrawing.cutIndex(atY: 0, spots: spots) == 0)
        #expect(StreamDrawing.cutIndex(atY: size.height, spots: spots) == 4)
        let dam = StreamDrawing.damY(cut: 2, spots: spots, size: size)
        #expect(dam > spots[1].y && dam < spots[2].y)
    }
}

/// One world around the orb: shared rhythm, colors, and anchors.
@MainActor
struct WorldTests {
    @Test("Everything sways at the orb's breath")
    func rhythm() {
        #expect(abs(Rhythm.sway(0)) < 0.0001)
        #expect(abs(Rhythm.sway(Rhythm.breath) - Rhythm.sway(0)) < 0.0001)
        #expect(abs(Rhythm.sway(Rhythm.breath / 4) - 1) < 0.0001)
        #expect(Rhythm.breath == ResetWords.breathLength)
    }

    @Test("Something lighter can be any kind of anchor, and nothing when Anchors is empty")
    func anyAnchor() {
        #expect(AnyAnchor.random(laughs: [], photos: [], wins: [], values: [], words: []) == nil)
        let only = AnyAnchor.random(laughs: [], photos: [], wins: [], values: [],
                                    words: [SavedReminder(text: "One step is enough")])
        if case .words(let reminder) = only { #expect(reminder.text == "One step is enough") } else { Issue.record("expected words") }
    }
}
