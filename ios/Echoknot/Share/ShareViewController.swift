import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// The share sheet's Echoknot: text shared from another app becomes a knot. A single word goes
/// straight into the field; from a sentence, tap the word to keep, and the sentence is kept as
/// where you met it. The app adds the knot the next time it opens.
@objc(ShareViewController)
final class ShareViewController: UIViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(Color.paper)
        Task { @MainActor [weak self] in
            guard let self else { return }
            let text = await sharedText()
            let host = UIHostingController(rootView: ShareView(text: SharedText(text)) { [weak self] capture in
                self?.finish(with: capture)
            })
            addChild(host)
            host.view.frame = view.bounds
            host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            view.addSubview(host.view)
            host.didMove(toParent: self)
        }
    }

    private func sharedText() async -> String {
        let items = extensionContext?.inputItems.compactMap { $0 as? NSExtensionItem } ?? []
        for provider in items.flatMap({ $0.attachments ?? [] }) where provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) {
            if let text = try? await provider.loadItem(forTypeIdentifier: UTType.plainText.identifier) as? String {
                return text
            }
        }
        return items.compactMap { $0.attributedContentText?.string }.first ?? ""
    }

    private func finish(with capture: SharedCapture?) {
        guard let capture else {
            extensionContext?.cancelRequest(withError: CocoaError(.userCancelled))
            return
        }
        try? ShareInbox.append(capture)
        extensionContext?.completeRequest(returningItems: nil)
    }
}

struct ShareView: View {
    let text: SharedText
    let done: (SharedCapture?) -> Void

    @State private var word = ""
    @State private var picked: SharedText.Token?
    @FocusState private var fieldFocused: Bool

    private var trimmed: String { word.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Word")
                            .font(.subheadline)
                            .foregroundStyle(Color.muted)
                        TextField("Word", text: $word, prompt: Text(verbatim: ""))
                            .font(.knotWord)
                            .foregroundStyle(Color.ink)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .submitLabel(.done)
                            .focused($fieldFocused)
                            .onSubmit(save)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                            .background(Color.card, in: .rect(cornerRadius: 12))
                    }
                    if text.singleWord == nil, !text.tokens.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Where you met it")
                                .font(.subheadline)
                                .foregroundStyle(Color.muted)
                            FlowLayout(spacing: 4) {
                                ForEach(text.tokens) { token in
                                    TokenButton(token: token, isPicked: picked == token) {
                                        picked = token
                                        word = token.word
                                    }
                                }
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.card, in: .rect(cornerRadius: 12))
                        }
                    }
                }
                .padding(20)
            }
            .background(Color.paper)
            .navigationTitle("New knot")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { done(nil) }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .disabled(trimmed.isEmpty)
                }
            }
        }
        .tint(Color.clay)
        .onAppear {
            if let single = text.singleWord {
                word = single
            } else if text.tokens.isEmpty {
                fieldFocused = true
            }
        }
        .onChange(of: word) {
            // Typing over a picked word keeps the sentence only while the word is still in it.
            if let picked, !picked.sentence.localizedCaseInsensitiveContains(trimmed) { self.picked = nil }
        }
    }

    private func save() {
        guard !trimmed.isEmpty else { return }
        let context = picked?.sentence ?? text.tokens.first { $0.word.localizedCaseInsensitiveCompare(trimmed) == .orderedSame }?.sentence
        done(SharedCapture(word: trimmed, context: text.singleWord == nil ? context : nil))
    }
}

/// One word of the shared sentence; tapping it makes it the knot's word.
private struct TokenButton: View {
    let token: SharedText.Token
    let isPicked: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(token.word)
                .font(.story)
                .foregroundStyle(isPicked ? Color.onAccent : Color.ink)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(isPicked ? Color.clay : Color.clear, in: .rect(cornerRadius: 6))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isPicked ? .isSelected : [])
    }
}
