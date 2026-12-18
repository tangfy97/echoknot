import SwiftUI

/// A story to read, like a page of a book: the text at reading size with its words marked, the
/// translation to reveal, the knot mark at the end. A marked word opens a glance at its knot; the
/// player sits at the bottom.
struct StoryReaderView: View {
    let echoID: String

    @Environment(LibraryStore.self) private var library
    @Environment(AccountModel.self) private var account
    @Environment(\.showPaywall) private var showPaywall
    @Environment(\.dismiss) private var dismiss
    @State private var showTranslation = false
    @State private var confirmDelete = false
    @State private var glance: GlancedKnot?
    @State private var wordFrames = WordFrames()
    /// After a free listen in the device's voice: the same story in a natural voice is one tap away.
    @State private var offersNaturalVoice = false
    private var speaker: Speaker { .shared }

    var body: some View {
        Group {
            if let echo = library.echoes.first(where: { $0.id == echoID }) {
                page(echo)
            } else {
                ContentUnavailableView("This story was deleted", systemImage: "trash")
                    .emptyStateStyle()
                    .background(Color.paper.ignoresSafeArea())
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }

    private func page(_ echo: Echo) -> some View {
        let isPlaying = speaker.isSpeaking(echo.id)
        return ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                let links = links(echo)
                Highlight.text(echo.story, terms: echo.words, spoken: isPlaying ? speaker.spokenRange : nil, links: links)
                    .markedWords(frames: wordFrames) { glance = GlancedKnot(id: $0) }
                    .font(.reading)
                    .foregroundStyle(Color.ink)
                    .lineSpacing(9)
                    .tint(Color.highlightInk)
                    .fixedSize(horizontal: false, vertical: true)
                    .environment(\.openURL, OpenURLAction { url in
                        guard let id = Highlight.knotID(from: url), library.knot(id: id) != nil else { return .discarded }
                        glance = GlancedKnot(id: id)
                        return .handled
                    })
                    // VoiceOver reads the story as one passage; each marked word is an action on it.
                    .accessibilityActions {
                        ForEach(links.sorted { $0.key < $1.key }, id: \.value) { word, id in
                            Button(word) { glance = GlancedKnot(id: id) }
                        }
                    }

                if !echo.translation.isEmpty {
                    DisclosureGroup("Translation", isExpanded: $showTranslation) {
                        Text(echo.translation)
                            .font(.body)
                            .foregroundStyle(Color.muted)
                            .lineSpacing(4)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, 8)
                    }
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Color.muted)
                    .disclosureGroupStyle(QuietDisclosureStyle())
                }

                if offersNaturalVoice && !account.allows(.listen) {
                    Button { showPaywall(.listen) } label: {
                        HStack(spacing: 8) {
                            Label("Hear it in a natural voice", systemImage: "waveform")
                            PremiumLockBadge()
                        }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.clay)
                        .frame(minHeight: 44)
                    }
                    .buttonStyle(.borderless)
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }

                // The end of the story, as a book marks it; the date sits under it like a colophon.
                VStack(spacing: 10) {
                    KnotMark(height: 22)
                    Text(echo.createdAt.formatted(date: .long, time: .omitted))
                        .font(.footnote)
                        .foregroundStyle(Color.muted)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 8)

                PracticeRow(echo: echo)
                    .padding(.horizontal, Metrics.margin)
                    .padding(.vertical, 14)
                    .contentGroup()
            }
            .animation(FlowMotion.change, value: offersNaturalVoice)
            .padding(.horizontal, Metrics.margin + 4)
            .padding(.top, 12)
            .padding(.bottom, 32)
            .frame(maxWidth: Metrics.readableWidth)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(Color.paper.ignoresSafeArea())
        .floatingBar { PlayerBar(echo: echo) }
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    library.setFavorite(!echo.isFavorite, echoID: echo.id)
                } label: {
                    Label(echo.isFavorite ? "Unfavorite" : "Favorite", systemImage: echo.isFavorite ? "heart.fill" : "heart")
                }
                .sensoryFeedback(.selection, trigger: echo.isFavorite)
                Menu {
                    ShareLink(item: echo.translation.isEmpty ? echo.story : "\(echo.story)\n\n\(echo.translation)") {
                        Label("Share", systemImage: "square.and.arrow.up")
                    }
                    Button(role: .destructive) {
                        confirmDelete = true
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }
                } label: {
                    Label("More", systemImage: "ellipsis")
                }
            }
        }
        .confirmationDialog("Delete this story?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete story", role: .destructive) {
                speaker.stop()
                library.deleteEchoes(ids: [echo.id])
                dismiss()
            }
        }
        .sheet(item: $glance) { glanced in
            KnotGlance(knotID: glanced.id)
        }
        .onChange(of: isPlaying) { wasPlaying, playing in
            guard wasPlaying, !playing, !account.allows(.listen) else { return }
            offersNaturalVoice = true
        }
        .onDisappear { if speaker.isSpeaking(echo.id) { speaker.stop() } }
    }

    /// Each marked word links to the knot the story was written from.
    private func links(_ echo: Echo) -> [String: String] {
        var links: [String: String] = [:]
        for (word, id) in zip(echo.words, echo.knotIDs) where library.knot(id: id) != nil {
            links[word.trimmingCharacters(in: .whitespacesAndNewlines)] = id
        }
        return links
    }
}

private struct GlancedKnot: Identifiable {
    let id: String
}

/// The player under a story: Listen or Pause, and while it plays, its speed and Stop.
private struct PlayerBar: View {
    let echo: Echo
    private var speaker: Speaker { .shared }

    var body: some View {
        let isPlaying = speaker.isSpeaking(echo.id)
        GlassControls {
            HStack(spacing: 12) {
                Button {
                    speaker.toggle(echo.story, language: echo.language, id: echo.id)
                } label: {
                    ListenLabel(
                        title: isPlaying && !speaker.isPaused && !speaker.isPreparing ? "Pause" : "Listen",
                        systemImage: isPlaying && !speaker.isPaused ? "pause.fill" : "play.fill",
                        isLoading: isPlaying && speaker.isPreparing
                    )
                    .font(.body.weight(.semibold))
                    .frame(maxWidth: .infinity)
                }
                .primaryAction()
                .controlSize(.large)

                if isPlaying {
                    Group {
                        Button {
                            speaker.isSlow.toggle()
                            speaker.speak(echo.story, language: echo.language, id: echo.id)
                        } label: {
                            Label(speaker.isSlow ? "Normal speed" : "Slow", systemImage: speaker.isSlow ? "hare" : "tortoise")
                        }
                        Button { speaker.stop() } label: {
                            Label("Stop", systemImage: "stop.fill")
                        }
                    }
                    .labelStyle(.iconOnly)
                    .secondaryAction()
                    .buttonBorderShape(.circle)
                    .controlSize(.large)
                    .transition(.opacity.combined(with: .scale(scale: 0.9)))
                }
            }
            .animation(FlowMotion.change, value: isPlaying)
        }
        .padding(.horizontal, Metrics.margin)
        .padding(.vertical, 12)
    }
}

/// A knot seen from inside a story: enough to understand the word without leaving the page.
private struct KnotGlance: View {
    let knotID: String

    @Environment(LibraryStore.self) private var library
    /// The glance's own height, so the sheet opens just as tall as the word needs.
    @State private var fittedHeight: CGFloat?

    var body: some View {
        NavigationStack {
            Group {
                if let knot = library.knot(id: knotID) {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 8) {
                                    Text(knot.displayWord)
                                        .font(.knotTitle)
                                        .foregroundStyle(Color.ink)
                                        .fixedSize(horizontal: false, vertical: true)
                                    SpeakButton(text: knot.word, language: knot.language, id: "glance:\(knot.id)")
                                }
                                if let partOfSpeech = knot.partOfSpeech {
                                    PartOfSpeechLabel(partOfSpeech: partOfSpeech)
                                }
                            }
                            Text(knot.translation)
                                .font(.title3)
                                .foregroundStyle(Color.ink)
                                .fixedSize(horizontal: false, vertical: true)
                            if let example = knot.example?.nilIfEmpty {
                                VStack(alignment: .leading, spacing: 6) {
                                    Highlight.text(example, terms: [knot.word])
                                        .markedWords()
                                        .font(.story)
                                        .foregroundStyle(Color.ink)
                                        .lineSpacing(4)
                                    if let translation = knot.exampleTranslation, !translation.isEmpty {
                                        Text(translation)
                                            .font(.subheadline)
                                            .foregroundStyle(Color.muted)
                                    }
                                }
                                .padding(.top, 8)
                            }
                            NavigationLink {
                                KnotDetailView(knotID: knot.id)
                            } label: {
                                Text("Open word")
                                    .frame(maxWidth: .infinity)
                            }
                            .secondaryAction()
                            .controlSize(.large)
                            .padding(.top, 16)
                        }
                        .padding(Metrics.margin)
                        // Clear of the drag indicator.
                        .padding(.top, 12)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { fittedHeight = $0 }
                    }
                } else {
                    ContentUnavailableView("This knot was deleted", systemImage: "trash")
                        .emptyStateStyle()
                }
            }
            .paperBackground()
            .toolbar(.hidden, for: .navigationBar)
        }
        .presentationDetents(fittedHeight.map { [.height($0), .large] } ?? [.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Color.paper)
    }
}
