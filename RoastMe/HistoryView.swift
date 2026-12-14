import SwiftUI

/// The rap sheet: every roast, stamped like evidence, grouped by day.
struct HistoryView: View {
    @State private var store = Store.shared
    @Environment(\.dismiss) private var dismiss

    private var days: [(day: Date, entries: [HistoryEntry])] {
        Dictionary(grouping: store.history) { Calendar.current.startOfDay(for: $0.date) }
            .map { ($0.key, $0.value.sorted { $0.date > $1.date }) }
            .sorted { $0.day > $1.day }
    }

    var body: some View {
        ZStack {
            Stage(tier: .brutal)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 18, pinnedViews: .sectionHeaders) {
                    HStack {
                        Text("RAP SHEET")
                            .font(Theme.display(34))
                            .foregroundStyle(.white)
                            .neon(Theme.red, intensity: 0.5)
                        Spacer()
                        Button { dismiss() } label: {
                            Image(systemName: "xmark")
                                .font(.headline.weight(.heavy))
                                .foregroundStyle(.white)
                                .frame(width: 40, height: 40)
                                .background(Color.white.opacity(0.1), in: .circle)
                        }
                        .accessibilityLabel("Close")
                    }
                    .padding(.top, 24)

                    if days.isEmpty {
                        Text("Clean record. For now.")
                            .font(.title3.weight(.bold))
                            .foregroundStyle(.white.opacity(0.6))
                            .frame(maxWidth: .infinity)
                            .padding(.top, 80)
                    }

                    ForEach(days, id: \.day) { day in
                        Section {
                            ForEach(Array(day.entries.enumerated()), id: \.element.id) { index, entry in
                                RapSheetCard(entry: entry, caseNumber: day.entries.count - index)
                            }
                        } header: {
                            Scoreboard(day: day.day, entries: day.entries)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 40)
            }
            .scrollIndicators(.hidden)
        }
        .presentationBackground(.black)
    }
}

private struct Scoreboard: View {
    var day: Date
    var entries: [HistoryEntry]

    var body: some View {
        let left = entries.filter { $0.choice == .left }.count
        HStack(spacing: 14) {
            Text(day.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)).uppercased())
                .font(Theme.display(15))
                .foregroundStyle(.white)
            Spacer()
            score("\(entries.count)", "OPENS", Theme.acid)
            score("\(left)", "LEFT", Theme.green)
            score("\(entries.count - left)", "IN", Theme.red)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.black.opacity(0.85), in: .rect(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.acid.opacity(0.4), lineWidth: 1))
    }

    private func score(_ value: String, _ label: String, _ color: Color) -> some View {
        VStack(spacing: 0) {
            Text(value).font(.system(.title3, design: .monospaced).weight(.black)).foregroundStyle(color)
            Text(label).font(.system(size: 8, weight: .heavy)).foregroundStyle(.white.opacity(0.6))
        }
    }
}

private struct RapSheetCard: View {
    var entry: HistoryEntry
    var caseNumber: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("EXHIBIT \(caseNumber)")
                    .font(.system(.caption, design: .monospaced).weight(.bold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Theme.acid, in: .rect(cornerRadius: 3))
                    .foregroundStyle(.black)
                Text(entry.date.formatted(date: .omitted, time: .shortened))
                    .font(.system(.caption, design: .monospaced).weight(.bold))
                    .foregroundStyle(.white.opacity(0.7))
                Spacer()
                Text(entry.appName.uppercased())
                    .font(.caption.weight(.heavy))
                    .tracking(1)
                    .foregroundStyle(entry.tier.color)
            }
            Text("“\(entry.roastText)”")
                .font(.body.weight(.semibold))
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Spacer()
                Stamp(choice: entry.choice)
            }
        }
        .padding(16)
        .background(Color(white: 0.07), in: .rect(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.08), lineWidth: 1))
    }
}

/// Ink stamp: double border + speckle mask so it looks pressed, not printed.
private struct Stamp: View {
    var choice: Choice

    var body: some View {
        let left = choice == .left
        let color = left ? Theme.green : Theme.red
        Text(left ? "LEFT 👏" : "WENT IN 💀")
            .font(Theme.display(16))
            .foregroundStyle(color)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(color, lineWidth: 2.5))
            .padding(3)
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(color.opacity(0.6), lineWidth: 1))
            .mask {
                Canvas { ctx, size in
                    ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.white))
                    ctx.blendMode = .destinationOut
                    for i in 0..<140 {
                        let r = 0.6 + noise(i &* 7) * 1.8
                        let rect = CGRect(x: noise(i &* 13) * size.width, y: noise(i &* 17 &+ 3) * size.height, width: r, height: r)
                        ctx.fill(Path(ellipseIn: rect), with: .color(.white))
                    }
                }
            }
            .rotationEffect(.degrees(left ? 4 : -8))
            .opacity(0.92)
    }
}
