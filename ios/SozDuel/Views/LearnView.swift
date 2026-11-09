import SwiftUI

struct LearnView: View {
    @Environment(AppStore.self) private var store
    #if DEBUG
    @State private var tab = ProcessInfo.processInfo.arguments.contains("-dbgLearn") ? 1 : 0
    #else
    @State private var tab = 0
    #endif
    @State private var reviewing = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                LangPair(native: store.native, target: store.target)
                Text(store.target.nativeName).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                Spacer()
            }.padding(.horizontal, 16).padding(.top, 8)
            Picker("", selection: $tab) {
                Text(L("learn.review")).tag(0)
                Text(L("learn.mywords")).tag(1)
                Text(L("learn.dictionary")).tag(2)
            }
            .pickerStyle(.segmented).padding()
            switch tab {
            case 0: ReviewTab(reviewing: $reviewing)
            case 1: MyWordsTab()
            default: DictionaryTab()
            }
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(L("tab.learn"))
        .fullScreenCover(isPresented: $reviewing) { FlashcardView().environment(store) }
    }
}

private struct ReviewTab: View {
    @Environment(AppStore.self) private var store
    @Binding var reviewing: Bool
    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                Card {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(L("learn.srs.title")).font(.headline)
                        Text(L("learn.srs.body")).font(.footnote).foregroundStyle(.secondary)
                        HStack {
                            stat("\(store.dueWords.count)", L("learn.due"), .red)
                            stat("\(store.learningWords.count)", L("learn.learning"), .orange)
                            stat("\(store.masteredWords.count)", L("learn.mastered"), .green)
                        }
                    }
                }
                BigButton(title: store.dueWords.isEmpty ? L("learn.nothing") : L("learn.start", store.dueWords.count), icon: "rectangle.stack.fill", tint: .teal, disabled: store.dueWords.isEmpty) { reviewing = true }
                if !store.learningWords.isEmpty {
                    SectionTitle(L("learn.learningList"))
                    ForEach(store.learningWords) { WordRow(word: $0, days: store.memoryDays($0)) }
                }
            }
            .padding(.horizontal, 16).padding(.bottom, 24).contentWidth()
        }
    }
    private func stat(_ n: String, _ t: String, _ c: Color) -> some View {
        VStack { Text(n).font(.title.weight(.heavy)).foregroundStyle(c); Text(t).font(.caption).foregroundStyle(.secondary) }.frame(maxWidth: .infinity)
    }
}

struct WordRow: View {
    @Environment(AppStore.self) private var store
    let word: Word
    var days: Int? = nil
    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(word.answer(store.target)).font(.headline)
                    Chip(text: word.level, tint: .purple)
                    if let days { Chip(text: L("learn.holds", days), tint: .teal) }
                }
                Text(word.clue(store.native)).font(.subheadline).foregroundStyle(.secondary)
                if let sent = word.sentence(store.target) { Text(sent).font(.caption).italic().foregroundStyle(.tertiary) }
            }
            Spacer()
            SpeakButton(text: word.answer(store.target), lang: store.target)
        }
        .padding(12)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }
}

private struct WordList: View {
    let words: [Word]
    let empty: String
    var body: some View {
        ScrollView {
            LazyVStack(spacing: 8) {
                if words.isEmpty { Text(empty).foregroundStyle(.secondary).padding(.top, 40).multilineTextAlignment(.center) }
                ForEach(words) { WordRow(word: $0) }
            }.padding(.horizontal, 16).padding(.bottom, 24).contentWidth()
        }
    }
}

private struct DictionaryTab: View {
    @Environment(AppStore.self) private var store
    @State private var q = ""
    @State private var cat: WordCategory?
    var body: some View {
        let list = WordBank.playable(native: store.native, target: store.target).filter { w in
            (cat == nil || w.category == cat) && (q.isEmpty || w.answer(store.target).localizedCaseInsensitiveContains(q) || w.clue(store.native).localizedCaseInsensitiveContains(q))
        }.sorted { $0.answer(store.target).localizedCompare($1.answer(store.target)) == .orderedAscending }
        VStack(spacing: 8) {
            HStack { Image(systemName: "magnifyingglass").foregroundStyle(.secondary); TextField(L("learn.search"), text: $q).autocorrectionDisabled().textInputAutocapitalization(.never) }
                .padding(10).background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12)).padding(.horizontal, 16)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    pill(L("setup.all"), cat == nil) { cat = nil }
                    ForEach(WordCategory.allCases) { c in pill(c.emoji + " " + c.title, cat == c) { cat = c } }
                }.padding(.horizontal, 16)
            }
            WordList(words: list, empty: L("learn.notFound"))
        }
    }
    private func pill(_ t: String, _ on: Bool, _ a: @escaping () -> Void) -> some View {
        Button(action: a) {
            Text(t).font(.footnote.weight(.semibold)).padding(.horizontal, 12).padding(.vertical, 7)
                .background(on ? Color.brand : Color(.secondarySystemGroupedBackground), in: Capsule()).foregroundStyle(on ? .white : .primary)
        }
    }
}

// MARK: - Flashcards

struct FlashcardView: View {
    @Environment(AppStore.self) private var store
    var words: [Word]? = nil          // nil = today's due words
    @Environment(\.dismiss) private var dismiss
    @State private var queue: [Word] = []
    @State private var flipped = false
    @State private var done = 0
    @State private var total = 0
    @State private var reward: EnergyReward?

    var body: some View {
        VStack(spacing: 18) {
            HStack {
                Button { dismiss() } label: { Image(systemName: "xmark").padding(10).background(Color(.secondarySystemGroupedBackground), in: Circle()) }
                    .accessibilityLabel(L("close"))
                Spacer()
                Text("\(done)/\(total)").font(.headline.monospacedDigit())
                Spacer(); Color.clear.frame(width: 38)
            }
            ProgressView(value: Double(done), total: Double(max(1, total))).tint(.teal)
            Spacer()
            if let w = queue.first {
                let ans = w.answer(store.target)
                VStack(spacing: 14) {
                    Text(flipped ? ans : w.clue(store.native)).font(.system(size: 38, weight: .heavy, design: .rounded)).multilineTextAlignment(.center).minimumScaleFactor(0.5)
                    if flipped {
                        SpeakButton(text: ans, lang: store.target)
                        Text("\(L(w.posKey)) · \(w.level)").font(.caption).foregroundStyle(.secondary)
                        if store.target == .en { Text(w.definition).font(.callout).multilineTextAlignment(.center) }
                        if let sent = w.sentence(store.target) {
                            Text("“\(sent)”").italic().font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        }
                        PronounceButton(word: w, lang: store.target)
                    } else {
                        Text(L("flash.hint")).font(.footnote).foregroundStyle(.secondary)
                        let first = String(ans.prefix(1)).uppercased()
                        let info: String = L("play.letters", w.letters(store.target)) + " · " + first + "…"
                        Text(info).font(.footnote.monospaced()).foregroundStyle(.tertiary)
                    }
                }
                .padding(24).frame(maxWidth: .infinity, minHeight: 320)
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 26))
                .onTapGesture { reveal(w) }
                Spacer()
                if flipped {
                    HStack(spacing: 12) {
                        BigButton(title: L("flash.no"), icon: "xmark", tint: .red, prominent: false) { answer(false) }
                        BigButton(title: L("flash.yes"), icon: "checkmark", tint: .green) { answer(true) }
                    }
                } else {
                    BigButton(title: L("flash.show"), tint: .teal) { reveal(w) }
                }
            } else {
                Text("🎉").font(.system(size: 80))
                Text(L("flash.done")).font(.title.weight(.heavy))
                if let reward { rewardBanner(reward) }
                Spacer()
                BigButton(title: L("close"), tint: .teal) { dismiss() }
            }
        }
        .padding(20)
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
        .onAppear { queue = (words ?? store.dueWords).shuffled(); total = queue.count }
    }

    private func reveal(_ w: Word) {
        withAnimation(.spring) { flipped = true }
        Speech.shared.say(w.answer(store.target), lang: store.target)
    }

    private func answer(_ knew: Bool) {
        guard let w = queue.first else { return }
        store.reviewResult(w, lang: store.target, knew: knew)
        knew ? Haptics.success() : Haptics.warning()
        queue.removeFirst()
        if !knew { queue.append(w) } else { done += 1 }
        flipped = false
        if queue.isEmpty, reward == nil { reward = store.rewardReviewSession(cards: total) }
    }

    @ViewBuilder private func rewardBanner(_ r: EnergyReward) -> some View {
        switch r {
        case .earned: Chip(text: "⚡ " + L("flash.reward.earned"), tint: .energy)
        case .dailyLimit: Text(L("flash.reward.limit", AppStore.maxEarnPerDay)).font(.footnote).foregroundStyle(.secondary)
        case .tooShort: Text(L("flash.reward.short", AppStore.minReviewCards)).font(.footnote).foregroundStyle(.secondary)
        case .full, .premium: EmptyView()
        }
    }
}


// MARK: - My words (smart dictionary)

/// Words grouped by how well the player really knows them: speed, hints and mistakes over recent attempts.
private struct MyWordsTab: View {
    @Environment(AppStore.self) private var store
    @State private var bucket: Mastery = .hard
    @State private var practice: [Word]?

    var body: some View {
        let counts = Mastery.allCases.map { store.masteryCount($0) }
        let total = counts.reduce(0, +)
        ScrollView {
            VStack(spacing: 14) {
                if total == 0 {
                    Card {
                        VStack(spacing: 8) {
                            Text("📚").font(.system(size: 44))
                            Text(L("mw.empty")).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        }.frame(maxWidth: .infinity)
                    }
                } else {
                    Card {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(L("mw.summary", total)).font(.headline)
                            GeometryReader { geo in
                                HStack(spacing: 2) {
                                    ForEach(Mastery.allCases) { m in
                                        let n = counts[m.rawValue]
                                        if n > 0 { m.color.frame(width: max(6, geo.size.width * CGFloat(n) / CGFloat(total))) }
                                    }
                                }.clipShape(Capsule())
                            }.frame(height: 10)
                            Text(L("mw.how")).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    HStack(spacing: 10) { ForEach(Mastery.allCases) { chip($0, counts[$0.rawValue]) } }
                    let list = store.words(in: bucket)
                    Card {
                        HStack(spacing: 8) {
                            Text(bucket.emoji).font(.title3)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(bucket.title).font(.headline)
                                Text(bucket.detail).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                    if !list.isEmpty && bucket != .easy {
                        BigButton(title: L("mw.practice", list.count), icon: "rectangle.stack.fill", tint: bucket.color) { practice = list }
                    }
                    if list.isEmpty {
                        Text(L("learn.notFound")).foregroundStyle(.secondary).padding(.top, 20)
                    }
                    LazyVStack(spacing: 8) { ForEach(list) { StatWordRow(word: $0) } }
                }
            }
            .padding(.horizontal, 16).padding(.bottom, 24).contentWidth()
        }
        .onAppear { pickBusiestBucket() }
        .fullScreenCover(item: Binding(get: { practice.map { PracticeSet(words: $0) } }, set: { if $0 == nil { practice = nil } })) { set in
            FlashcardView(words: set.words).environment(store)
        }
    }

    private struct PracticeSet: Identifiable { let id = UUID(); let words: [Word] }

    private func pickBusiestBucket() {
        // Open on the bucket that needs attention first.
        for m in [Mastery.hard, .effort, .easy] where store.masteryCount(m) > 0 { bucket = m; return }
    }

    private func chip(_ m: Mastery, _ n: Int) -> some View {
        Button { Haptics.tick(); bucket = m } label: {
            VStack(spacing: 4) {
                Text(m.emoji)
                Text("\(n)").font(.title2.weight(.heavy).monospacedDigit()).foregroundStyle(.primary)
                Text(m.title).font(.caption2.weight(.semibold)).foregroundStyle(.secondary).lineLimit(2).multilineTextAlignment(.center).minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity).padding(.vertical, 12).padding(.horizontal, 4)
            .background(bucket == m ? m.color.opacity(0.18) : Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(bucket == m ? m.color : .clear, lineWidth: 2))
        }.buttonStyle(PressStyle())
    }
}

/// A word row with the evidence behind its classification.
struct StatWordRow: View {
    @Environment(AppStore.self) private var store
    let word: Word
    var body: some View {
        let st = store.stat(word)
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(word.answer(store.target)).font(.headline)
                    Chip(text: word.level, tint: .purple)
                }
                Text(word.clue(store.native)).font(.subheadline).foregroundStyle(.secondary)
                if let st {
                    HStack(spacing: 10) {
                        if st.wins > 0 { Label("\(st.avgSecs)s", systemImage: "timer") }
                        Label("\(st.hints)", systemImage: "lightbulb")
                        Label("\(st.wins)/\(st.attempts)", systemImage: "checkmark.circle")
                        HStack(spacing: 3) {
                            ForEach(Array(st.recent.enumerated()), id: \.offset) { _, g in
                                Circle().fill(Mastery(rawValue: g)?.color ?? .gray).frame(width: 7, height: 7)
                            }
                        }
                    }
                    .font(.caption2.weight(.semibold)).foregroundStyle(.secondary).labelStyle(.titleAndIcon)
                }
            }
            Spacer()
            SpeakButton(text: word.answer(store.target), lang: store.target)
        }
        .padding(12)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
        .accessibilityElement(children: .combine)
    }
}
