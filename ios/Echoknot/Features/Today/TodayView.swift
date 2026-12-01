import SwiftUI

struct TodayView: View {
    @Environment(LibraryStore.self) private var library
    @Environment(AIModel.self) private var ai
    @Environment(\.openCapture) private var openCapture

    private var streak: Int { Streak.days(for: library.knots) }

    /// The same knot all day, a different one tomorrow.
    private var knotOfTheDay: Knot? {
        let candidates = library.knots.filter { !$0.needsMeaning }
        guard !candidates.isEmpty else { return nil }
        let day = Calendar.current.ordinality(of: .day, in: .era, for: .now) ?? 0
        return candidates[day % candidates.count]
    }

    var body: some View {
        NavigationStack {
            Group {
                if library.knots.isEmpty {
                    ContentUnavailableView {
                        Label("No knots yet", systemImage: "character.book.closed")
                    } description: {
                        Text("Save a word the moment you meet it.")
                    } actions: {
                        Button("Capture a word", action: openCapture)
                            .buttonStyle(.primary)
                            .frame(maxWidth: 280)
                    }
                    .background(Palette.background.ignoresSafeArea())
                } else {
                    list
                }
            }
            .navigationTitle("Today")
            .navigationDestination(for: String.self) { id in
                KnotDetailView(knotID: id)
            }
        }
    }

    private var list: some View {
        List {
            if streak > 0 {
                Section {
                    Label {
                        Text("^[\(streak) day](inflect: true) in a row")
                    } icon: {
                        Image(systemName: "flame")
                            .foregroundStyle(.tint)
                    }
                    .font(.subheadline.weight(.medium))
                    .listRowBackground(Palette.surface)
                }
            }

            if let knot = knotOfTheDay {
                Section("Knot of the day") {
                    NavigationLink(value: knot.id) {
                        KnotCard(knot: knot)
                    }
                    .listRowBackground(Palette.surface)
                }
            }

            Section("Recent") {
                ForEach(library.knots.prefix(5)) { knot in
                    NavigationLink(value: knot.id) {
                        KnotRow(knot: knot, isFilling: ai.fillingKnotIDs.contains(knot.id))
                    }
                    .listRowBackground(Palette.surface)
                }
            }
        }
        .libraryBackground()
        .safeAreaInset(edge: .bottom) {
            BottomAction {
                Button(action: openCapture) {
                    Label("Capture a word", systemImage: "plus")
                }
                .buttonStyle(.primary)
            }
        }
    }
}

/// A knot with its example, for the knot of the day.
struct KnotCard: View {
    let knot: Knot

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(knot.displayWord)
                    .font(.system(.title, design: .serif).weight(.semibold))
                Spacer()
                if let partOfSpeech = knot.partOfSpeech {
                    PartOfSpeechLabel(partOfSpeech: partOfSpeech)
                }
            }
            Text(knot.translation)
                .font(.headline)
                .foregroundStyle(Palette.secondaryText)
            if let example = knot.example {
                Text(Highlight.attributed(example, terms: [knot.word]))
                    .font(.story)
                    .padding(.top, 4)
            }
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
    }
}
