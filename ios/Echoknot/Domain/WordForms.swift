import Foundation

extension Knot {
    /// The word and the forms its grammar lists, to find it in running text: a story written from
    /// "uitnodigen" says "nodigt … uit".
    var textForms: [String] {
        var forms = [word]
        func add(_ form: String) {
            let form = form.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !form.isEmpty, !forms.contains(where: { $0.caseInsensitiveCompare(form) == .orderedSame }) else { return }
            forms.append(form)
        }
        guard let grammar else { return forms }
        for field in WordGrammarField.allCases {
            // "liep, liepen", "liep / liepen", "(de) fietsen"
            for part in grammar.value(for: field).components(separatedBy: CharacterSet(charactersIn: ",;/()")) {
                let tokens = part.split(whereSeparator: \.isWhitespace).map(String.init)
                if tokens.count > 1 {
                    // "heeft gelopen", "nodigt uit", "de fietsen": the part that is this word.
                    tokens.filter { $0.count > 3 && Self.shareAStem($0, word) }.forEach(add)
                    // A separable verb's plural drops its first part too: "wij nodigen … uit".
                    if let last = tokens.last?.lowercased(), word.lowercased().hasPrefix(last), word.count > last.count + 3 {
                        add(String(word.dropFirst(last.count)))
                    }
                }
                add(tokens.joined(separator: " "))
            }
        }
        return forms
    }

    /// Whether two words have three letters in a row in common.
    private static func shareAStem(_ lhs: String, _ rhs: String) -> Bool {
        let a = Array(lhs.lowercased()), b = rhs.lowercased()
        guard a.count >= 3 else { return false }
        return (0...(a.count - 3)).contains { b.contains(String(a[$0..<($0 + 3)])) }
    }
}

extension Echo {
    /// Each form of the story's words, with the knot it belongs to while that's still saved. The
    /// words as they were when the story was written come first.
    @MainActor
    func linkedForms(in library: LibraryStore) -> [String: String] {
        let pairs = zip(words, knotIDs).filter { library.knot(id: $0.1) != nil }
        var links: [String: String] = [:]
        for (word, id) in pairs {
            links[word.trimmingCharacters(in: .whitespacesAndNewlines)] = id
        }
        for (_, id) in pairs {
            for form in library.knot(id: id)?.textForms ?? [] where links[form] == nil { links[form] = id }
        }
        return links
    }

    /// Everything to mark in the story.
    @MainActor
    func textForms(in library: LibraryStore) -> [String] {
        words + linkedForms(in: library).keys
    }
}
