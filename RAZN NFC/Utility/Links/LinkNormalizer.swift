//
//  LinkNormalizer.swift
//  RAZN NFC
//
//  Single source of truth for turning user input into an openable / writable link.
//  Previously duplicated in `NFCViewModel` and `InputSectionView`.
//

import Foundation

enum LinkNormalizer {

    /// Schemes that are written without `//` (e.g. `mailto:hello@razn.it`).
    static let opaqueSchemes: Set<String> = [
        "mailto", "tel", "sms", "facetime", "facetime-audio", "geo", "whatsapp", "tg", "sgnl", "viber", "spotify"
    ]

    /// Returns the scheme (lowercased) when the input explicitly starts with one,
    /// e.g. `https://`, `whatsapp://`, `tg://`, `mailto:`. Returns nil for `example.com`
    /// and for `example.com:8080/path` (a port is not a scheme).
    static func explicitScheme(of input: String) -> String? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let colon = trimmed.firstIndex(of: ":") else { return nil }
        let candidate = String(trimmed[trimmed.startIndex..<colon])
        guard let first = candidate.unicodeScalars.first,
              CharacterSet.letters.contains(first),
              candidate.unicodeScalars.allSatisfy({ schemeCharacters.contains($0) })
        else { return nil }

        let lower = candidate.lowercased()
        let rest = trimmed[trimmed.index(after: colon)...]
        if rest.hasPrefix("//") { return lower }
        if opaqueSchemes.contains(lower) { return lower }
        return nil
    }

    /// Normalizes a saved / typed link so it can be opened or written:
    /// - empty → ""
    /// - keeps any explicit scheme untouched (`https://`, `whatsapp://`, `tg://`, `mailto:` …)
    /// - otherwise prefixes `https://` (`instagram.com/razn.it` → `https://instagram.com/razn.it`)
    static func normalize(_ input: String?) -> String {
        let trimmed = input?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !trimmed.isEmpty else { return "" }
        if explicitScheme(of: trimmed) != nil { return trimmed }
        return "https://\(trimmed)"
    }

    /// True when the input is (or becomes, after normalizing) a http(s) URL with a host.
    static func isValidWebURL(_ input: String?) -> Bool {
        let normalized = normalize(input)
        guard !normalized.isEmpty,
              let url = URL(string: normalized),
              let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme),
              let host = url.host, !host.isEmpty, host.contains(".")
        else { return false }
        return true
    }

    /// Heuristic used by the smart Messages field: does this text look like a link
    /// (as opposed to a phone number)?
    /// - any explicit scheme → yes (`https://wa.me/…`, `tg://resolve?domain=…`, `sgnl://…`)
    /// - no whitespace, contains a letter and a dot between two non-dot characters → yes
    ///   (`wa.me/39366…`, `t.me/razn`, `signal.me/#p/…`)
    /// - digits / spaces / dashes only → no (that is a phone number)
    static func looksLikeURL(_ input: String) -> Bool {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        if explicitScheme(of: trimmed) != nil { return true }
        guard trimmed.rangeOfCharacter(from: .whitespacesAndNewlines) == nil else { return false }
        guard trimmed.rangeOfCharacter(from: .letters) != nil else { return false }

        let hostPart = trimmed.split(separator: "/", maxSplits: 1, omittingEmptySubsequences: false).first.map(String.init) ?? trimmed
        let labels = hostPart.split(separator: ".", omittingEmptySubsequences: false)
        guard labels.count >= 2, labels.allSatisfy({ !$0.isEmpty }) else { return false }
        // The last label (TLD) must contain a letter: `1.5` is not a domain.
        guard let tld = labels.last, tld.rangeOfCharacter(from: .letters) != nil else { return false }
        return true
    }

    private static let schemeCharacters: CharacterSet = {
        var set = CharacterSet.alphanumerics
        set.insert(charactersIn: "+-.")
        return set
    }()
}
