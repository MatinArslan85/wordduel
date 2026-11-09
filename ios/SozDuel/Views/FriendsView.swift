import SwiftUI

/// Serverless friend challenges: share your daily result (it carries a code), paste friends' codes, compare on today's and the weekly board.
struct FriendsView: View {
    @Environment(AppStore.self) private var store
    @State private var pasted = ""
    @State private var message: String?
    @State private var messageIsError = false
    #if DEBUG
    @State private var scope = ProcessInfo.processInfo.arguments.contains("-dbgGlobal") ? 1 : 0
    #else
    @State private var scope = 0
    #endif

    private var today: Int { GameEngine.dayNumber() }
    private var lang: String { store.target.rawValue }

    private var allResults: [ChallengeResult] { store.data.dailyHistory + store.data.friendResults }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Picker("", selection: $scope) {
                    Text(L("friends.scope.friends")).tag(0)
                    Text("🌍 " + L("friends.scope.global")).tag(1)
                }.pickerStyle(.segmented)
                if scope == 1 { GlobalBoardView() } else { friendsContent }
            }
            .padding(16)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(L("friends.title")).navigationBarTitleDisplayMode(.inline)
    }

    private var friendsContent: some View {
        Group {
            VStack(spacing: 16) {
                Card {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("🤝 " + L("friends.how.title")).font(.headline)
                        Text(L("friends.how")).font(.footnote).foregroundStyle(.secondary)
                        if !store.data.daily.lastShare.isEmpty {
                            ShareLink(item: store.data.daily.lastShare) {
                                Label(L("friends.share"), systemImage: "square.and.arrow.up").fontWeight(.bold)
                                    .frame(maxWidth: .infinity).padding(.vertical, 12)
                                    .background(Color.purple, in: RoundedRectangle(cornerRadius: 14)).foregroundStyle(.white)
                            }
                        } else {
                            Text(L("friends.playFirst")).font(.footnote.weight(.semibold)).foregroundStyle(.orange)
                        }
                    }
                }
                Card {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(L("friends.add")).font(.headline)
                        TextField(L("friends.paste"), text: $pasted, axis: .vertical).lineLimit(1...3)
                            .textInputAutocapitalization(.never).autocorrectionDisabled()
                            .padding(10).background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 10))
                        HStack(spacing: 10) {
                            BigButton(title: L("friends.fromClipboard"), icon: "doc.on.clipboard", tint: .brand, prominent: false) {
                                if let s = UIPasteboard.general.string { pasted = s; add() } else { show(L("friends.invalid"), error: true) }
                            }
                            BigButton(title: L("tasks.add"), icon: "plus", tint: .brand, disabled: pasted.trimmingCharacters(in: .whitespaces).isEmpty) { add() }
                        }
                        if let message { Text(message).font(.footnote.weight(.semibold)).foregroundStyle(messageIsError ? .red : .green) }
                    }
                }
                board(title: L("friends.today", today), rows: todayRows)
                weekly
                if !store.data.friendResults.isEmpty { friendList }
                Text(L("friends.note")).font(.caption2).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
        }
    }

    private var todayRows: [ChallengeResult] {
        allResults.filter { $0.day == today && $0.lang == lang }.sorted { $0.rankKey < $1.rankKey }
    }

    private func board(title: String, rows: [ChallengeResult]) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                Text(title).font(.headline)
                if rows.isEmpty { Text(L("friends.empty")).font(.footnote).foregroundStyle(.secondary) }
                ForEach(Array(rows.enumerated()), id: \.element.id) { i, r in
                    HStack(spacing: 10) {
                        Text(i == 0 ? "🥇" : (i == 1 ? "🥈" : (i == 2 ? "🥉" : "\(i + 1)"))).frame(width: 28)
                        Text(r.name).fontWeight(r.mine ? .heavy : .semibold)
                        if r.mine { Chip(text: L("friends.you"), tint: .brand) }
                        Spacer()
                        Text(r.win ? "✅ \(r.secs)s · 💡\(r.hints)" : "❌").font(.footnote.monospacedDigit()).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private var weekly: some View {
        let days = Set((today - 6)...today)
        var points: [String: (pts: Int, mine: Bool)] = [:]
        for r in allResults where days.contains(r.day) && r.lang == lang {
            let cur = points[r.name] ?? (0, r.mine)
            points[r.name] = (cur.pts + r.points, cur.mine || r.mine)
        }
        let rows = points.sorted { $0.value.pts > $1.value.pts }
        return Card {
            VStack(alignment: .leading, spacing: 10) {
                Text(L("friends.weekly")).font(.headline)
                if rows.isEmpty { Text(L("friends.empty")).font(.footnote).foregroundStyle(.secondary) }
                ForEach(Array(rows.enumerated()), id: \.offset) { i, row in
                    HStack {
                        Text(i == 0 ? "🏆" : "\(i + 1)").frame(width: 28)
                        Text(row.key).fontWeight(row.value.mine ? .heavy : .semibold)
                        Spacer()
                        Text(L("n.points", row.value.pts)).font(.footnote.monospacedDigit()).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private var friendList: some View {
        let names = Array(Set(store.data.friendResults.map(\.name))).sorted()
        return Card {
            VStack(alignment: .leading, spacing: 8) {
                Text(L("friends.list")).font(.headline)
                ForEach(names, id: \.self) { n in
                    HStack {
                        Text(n)
                        Spacer()
                        Button(role: .destructive) { store.removeFriend(named: n) } label: { Image(systemName: "trash") }
                    }.font(.subheadline)
                }
            }
        }
    }

    private func add() {
        switch store.importFriend(from: pasted) {
        case .added(let r): show(L("friends.added", r.name), error: false); pasted = ""; Haptics.success()
        case .duplicate: show(L("friends.duplicate"), error: true)
        case .invalid: show(L("friends.invalid"), error: true); Haptics.error()
        }
    }
    private func show(_ s: String, error: Bool) { message = s; messageIsError = error }
}
