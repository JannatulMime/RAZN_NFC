//
//  NFCLinkDisplayFormatter.swift
//  RAZN NFC
//
//  Display-only labels for stored NFC link URLs. Never mutates the source string.
//  Format: `Platform • identifier`, or just `Platform` when the link only carries a
//  technical ID (share codes, numeric IDs …). The • is part of the RAZN visual identity.
//
//  The platform comes from `ServiceDetector`, so the main field always names the same
//  service as the slot. Only the identifier is ever shortened.
//

import Foundation

enum NFCLinkDisplayFormatter {
    /// Upper bound for the composed text. The field shortens it further to its real width,
    /// always cutting the identifier, never the platform.
    static let maxLength = 30
    static let separator = " • "

    /// How an identifier is shortened when it does not fit.
    enum Truncation: Equatable {
        /// `@razvan…iricia`
        case middle
        /// `Razvan Chiri…` (names read from the start)
        case tail
        /// `@razvan…1708` (handles keep their last 4 characters)
        case keepEnd
    }

    struct Parts: Equatable {
        let platform: String
        let identifier: String?
        var truncation: Truncation = .middle
    }

    /// Returns a cleaner viewing label for a raw URL string without changing the value.
    static func displayLabel(for raw: String) -> String {
        compose(parts(for: raw))
    }

    /// Platform and identifier, separately, so the UI can shorten only the identifier.
    static func parts(for raw: String) -> Parts {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return Parts(platform: "", identifier: nil) }

        // `tel:+393666760704` → `+393666760704`
        if trimmed.lowercased().hasPrefix("tel:") {
            return Parts(platform: String(trimmed.dropFirst(4)), identifier: nil)
        }

        guard let url = URL(string: normalizedForParsing(trimmed)),
              let host = url.host?.lowercased(),
              !host.isEmpty else {
            return Parts(platform: trimmed, identifier: nil)
        }

        let pathSegments = url.path
            .split(separator: "/", omittingEmptySubsequences: true)
            .map(String.init)
        let queryItems = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems

        if matchesHost(host, suffixes: ["apps.apple.com", "itunes.apple.com"]) {
            return Parts(
                platform: "App Store",
                identifier: appStoreIdentifier(pathSegments: pathSegments, queryItems: queryItems)
            )
        }

        guard let service = ServiceDetector.detect(trimmed) else {
            return Parts(platform: stripWWW(host), identifier: websiteIdentifier(from: pathSegments))
        }

        switch service.id {
        case ServiceDetector.instagram.id:
            return Parts(platform: "IG", identifier: atHandle(firstMeaningfulSegment(pathSegments)))
        case ServiceDetector.whatsapp.id:
            return Parts(platform: "WhatsApp", identifier: whatsAppIdentifier(pathSegments: pathSegments, queryItems: queryItems))
        case ServiceDetector.tiktok.id:
            return Parts(platform: "TikTok", identifier: tikTokIdentifier(pathSegments: pathSegments))
        case ServiceDetector.telegram.id:
            return Parts(platform: "Telegram", identifier: atHandle(firstMeaningfulSegment(pathSegments)))
        case ServiceDetector.linkedin.id:
            return Parts(platform: "LinkedIn", identifier: linkedInIdentifier(pathSegments: pathSegments), truncation: .tail)
        case ServiceDetector.paypal.id:
            return Parts(platform: "PayPal", identifier: payPalIdentifier(host: host, pathSegments: pathSegments))
        case ServiceDetector.youtube.id:
            let identifier = youTubeIdentifier(host: host, pathSegments: pathSegments, queryItems: queryItems)
            return Parts(
                platform: "YouTube",
                identifier: identifier,
                truncation: identifier?.hasPrefix("@") == true ? .keepEnd : .middle
            )
        case ServiceDetector.x.id:
            return Parts(platform: "X", identifier: atHandle(firstMeaningfulSegment(pathSegments, skipping: xSkippedSegments)))
        case ServiceDetector.facebook.id:
            return Parts(platform: "Facebook", identifier: facebookIdentifier(pathSegments: pathSegments))
        case ServiceDetector.spotify.id:
            return Parts(platform: "Spotify", identifier: spotifyIdentifier(pathSegments: pathSegments))
        case ServiceDetector.revolut.id:
            return Parts(platform: "Revolut", identifier: revolutIdentifier(host: host, pathSegments: pathSegments))
        case ServiceDetector.google.id, ServiceDetector.googleMaps.id:
            return googleParts(service: service, url: url, pathSegments: pathSegments)
        case ServiceDetector.snapchat.id:
            return Parts(platform: "Snapchat", identifier: snapchatIdentifier(pathSegments: pathSegments))
        case ServiceDetector.razn.id:
            return Parts(platform: "RAZN", identifier: raznIdentifier(host: host, pathSegments: pathSegments))
        default:
            // Other recognized services: their name + a readable page name, never a raw ID.
            let identifier = websiteIdentifier(from: pathSegments)
            return Parts(platform: service.name, identifier: identifier.flatMap { looksTechnicalID($0) ? nil : $0 })
        }
    }

    // MARK: - Compose / truncate

    /// `platform • identifier`, capped at `maxLength`. Only the identifier is shortened.
    static func compose(_ parts: Parts) -> String {
        compose(platform: parts.platform, identifier: parts.identifier, truncation: parts.truncation)
    }

    static func compose(platform: String, identifier: String?, truncation: Truncation = .middle) -> String {
        let platformPart = truncateMiddle(platform, maxLength: maxLength)
        guard let identifier, !identifier.isEmpty else {
            return platformPart
        }

        let full = platformPart + separator + identifier
        if full.count <= maxLength {
            return full
        }

        let budget = maxLength - platformPart.count - separator.count
        guard budget > 0 else {
            return platformPart
        }

        return platformPart + separator + truncate(identifier, maxLength: budget, mode: truncation)
    }

    static func truncate(_ string: String, maxLength: Int, mode: Truncation) -> String {
        guard maxLength > 0 else { return "" }
        guard string.count > maxLength else { return string }
        switch mode {
        case .middle:
            return truncateMiddle(string, maxLength: maxLength)
        case .tail:
            return String(string.prefix(maxLength - 1)) + "…"
        case .keepEnd:
            let tail = min(4, max(0, maxLength - 2))
            let head = maxLength - 1 - tail
            guard head > 0 else { return truncateMiddle(string, maxLength: maxLength) }
            return String(string.prefix(head)) + "…" + String(string.suffix(tail))
        }
    }

    /// Keeps the start and end of `string`, inserting `…` in the middle when over `maxLength`.
    static func truncateMiddle(_ string: String, maxLength: Int) -> String {
        guard maxLength > 0 else { return "" }
        guard string.count > maxLength else { return string }

        let ellipsis = "…"
        if maxLength == 1 {
            return ellipsis
        }

        let available = maxLength - ellipsis.count
        guard available > 0 else { return ellipsis }

        let headCount = (available + 1) / 2
        let tailCount = available - headCount
        let start = String(string.prefix(headCount))
        let end = tailCount > 0 ? String(string.suffix(tailCount)) : ""
        return start + ellipsis + end
    }

    // MARK: - Technical IDs

    /// True for codes that mean nothing to a person: `192dHKbm9x`, `A7WGgiVe`, `100064512345678`,
    /// `2855b9413`. Usernames like `razn.it`, `razvanchiricia1708` or `jane_doe` are kept.
    static func looksTechnicalID(_ raw: String) -> Bool {
        let value = raw.hasPrefix("@") ? String(raw.dropFirst()) : raw
        guard !value.isEmpty else { return true }
        let letters = value.filter(\.isLetter)
        let digits = value.filter(\.isNumber)
        if letters.isEmpty { return true }
        let hasSeparator = value.contains { $0 == "." || $0 == "-" || $0 == "_" }
        let hasUpper = value.contains(where: \.isUppercase)
        let hasLower = value.contains(where: \.isLowercase)
        // Random share codes mix upper case, lower case and digits.
        if hasUpper, hasLower, !digits.isEmpty, !hasSeparator { return true }
        // Mostly digits.
        if value.count >= 6, Double(digits.count) / Double(value.count) >= 0.4 { return true }
        return false
    }

    // MARK: - Platform identifiers

    private static let xSkippedSegments: Set<String> = ["i", "intent", "share", "home", "explore", "search"]
    /// Facebook paths that only lead to a post, share code or numeric profile → show just "Facebook".
    private static let facebookTechnicalSegments: Set<String> = [
        "share", "sharer", "sharer.php", "p", "r", "v", "reel", "reels", "watch", "story.php",
        "permalink.php", "photo.php", "photo", "photos", "videos", "events", "groups", "profile.php",
        "posts", "l.php", "login", "home.php", "media", "hashtag", "stories",
    ]
    private static let genericSkippedSegments: Set<String> = [
        "p", "reel", "reels", "stories", "share", "s", "video", "channel", "c", "user", "u", "@"
    ]
    private static let websiteSkippedSegments: Set<String> = [
        "pages", "page", "p", "index", "index.html", "index.htm", "www", "home"
    ]
    private static let spotifyTypes: [String: String] = [
        "track": "Track", "album": "Album", "playlist": "Playlist", "artist": "Artist",
    ]

    private static func whatsAppIdentifier(pathSegments: [String], queryItems: [URLQueryItem]?) -> String? {
        let phoneDigits: String
        if let phoneQuery = queryItems?.first(where: { $0.name.lowercased() == "phone" })?.value {
            phoneDigits = phoneQuery.filter(\.isNumber)
        } else {
            phoneDigits = (pathSegments.first ?? "").filter(\.isNumber)
        }
        guard !phoneDigits.isEmpty else { return nil }
        return "••••\(phoneDigits.suffix(4))"
    }

    private static func tikTokIdentifier(pathSegments: [String]) -> String? {
        guard let first = pathSegments.first, !first.isEmpty else { return nil }
        if first.hasPrefix("@") { return first }
        if first.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "_" || $0 == "." })
            && first.count >= 2
            && first.contains(where: \.isLetter) {
            return "@\(first)"
        }
        return first
    }

    /// `in/razvan-chiricia-2855b9413` → `Razvan Chiricia` (LinkedIn's trailing ID is dropped).
    private static func linkedInIdentifier(pathSegments: [String]) -> String? {
        guard let first = pathSegments.first?.lowercased() else { return nil }
        let slug: String
        if ["in", "company", "school", "showcase", "pub"].contains(first), let next = pathSegments.dropFirst().first {
            slug = next
        } else if ["posts", "feed", "pulse", "events", "jobs"].contains(first) {
            return nil
        } else {
            slug = pathSegments[0]
        }

        var words = (slug.removingPercentEncoding ?? slug)
            .split(separator: "-", omittingEmptySubsequences: true)
            .map(String.init)
        while words.count > 1, let last = words.last,
              looksTechnicalID(last) || (last.contains(where: \.isNumber) && last.count >= 5) {
            words.removeLast()
        }
        let cleaned = words.joined(separator: "-")
        guard !cleaned.isEmpty, !looksTechnicalID(cleaned) else { return nil }
        return readablePathText(cleaned)
    }

    private static func payPalIdentifier(host: String, pathSegments: [String]) -> String? {
        if host.hasSuffix("paypal.me"), let username = pathSegments.first {
            return username
        }
        if let paypalmeIndex = pathSegments.firstIndex(where: { $0.lowercased() == "paypalme" }),
           paypalmeIndex + 1 < pathSegments.count {
            return pathSegments[paypalmeIndex + 1]
        }
        return firstMeaningfulSegment(pathSegments, skipping: ["donate", "cgi-bin", "webapps"])
    }

    /// `@handle` (query like `?si=` is ignored), video IDs for watch / shorts / youtu.be.
    private static func youTubeIdentifier(
        host: String,
        pathSegments: [String],
        queryItems: [URLQueryItem]?
    ) -> String? {
        if host.hasSuffix("youtu.be"), let id = pathSegments.first {
            return id
        }
        if let first = pathSegments.first {
            if first.hasPrefix("@") {
                return ensureAtPrefix(first.removingPercentEncoding ?? first)
            }
            let lower = first.lowercased()
            if lower == "channel" || lower == "c" || lower == "user",
               let slug = pathSegments.dropFirst().first {
                return slug
            }
            if lower == "watch",
               let videoID = queryItems?.first(where: { $0.name == "v" })?.value,
               !videoID.isEmpty {
                return videoID
            }
            if lower == "shorts", let id = pathSegments.dropFirst().first {
                return id
            }
        }
        return firstMeaningfulSegment(pathSegments)
    }

    /// Readable page/user name, or nil (→ just "Facebook") for share codes and numeric IDs.
    private static func facebookIdentifier(pathSegments: [String]) -> String? {
        guard let first = pathSegments.first else { return nil }
        let lower = first.lowercased()
        if lower == "people", pathSegments.count >= 2 {
            let name = readablePathText(pathSegments[1])
            return looksTechnicalID(name) ? nil : name
        }
        if lower == "pg", pathSegments.count >= 2 {
            return looksTechnicalID(pathSegments[1]) ? nil : pathSegments[1]
        }
        if facebookTechnicalSegments.contains(lower) || looksTechnicalID(first) {
            return nil
        }
        return first
    }

    /// `/track/…` → `Track`, `/intl-it/album/…` → `Album`. Unknown → nil (just "Spotify").
    private static func spotifyIdentifier(pathSegments: [String]) -> String? {
        for segment in pathSegments {
            if let type = spotifyTypes[segment.lowercased()] { return type }
        }
        return nil
    }

    /// `revolut.me/razpayment` → `razpayment` (as written, no @).
    private static func revolutIdentifier(host: String, pathSegments: [String]) -> String? {
        guard host == "revolut.me" || host.hasSuffix(".revolut.me"),
              var username = pathSegments.first
        else { return nil }
        if username.hasPrefix("@") { username.removeFirst() }
        guard !username.isEmpty, !looksTechnicalID(username) else { return nil }
        return username
    }

    /// Review links → `Google • Review`; other Google links → `Google`; Maps → `Maps` (+ place name).
    private static func googleParts(service: LinkService, url: URL, pathSegments: [String]) -> Parts {
        let pathAndQuery = (url.path + "?" + (url.query ?? "")).lowercased()
        if pathAndQuery.contains("review") {
            return Parts(platform: "Google", identifier: "Review")
        }
        guard service.id == ServiceDetector.googleMaps.id else {
            return Parts(platform: "Google", identifier: nil)
        }
        // google.com/maps/place/Colosseo/@41.89,12.49,17z → "Maps • Colosseo"
        if let placeIndex = pathSegments.firstIndex(where: { $0.lowercased() == "place" }),
           placeIndex + 1 < pathSegments.count {
            let name = readablePathText(pathSegments[placeIndex + 1].replacingOccurrences(of: "+", with: " "))
            if !looksTechnicalID(name) {
                return Parts(platform: service.name, identifier: name, truncation: .tail)
            }
        }
        return Parts(platform: service.name, identifier: nil)
    }

    /// `add/username` → `@username`; `t/A7WGgiVe` and other share codes → nil (just "Snapchat").
    private static func snapchatIdentifier(pathSegments: [String]) -> String? {
        guard let first = pathSegments.first else { return nil }
        if first.lowercased() == "add", let username = pathSegments.dropFirst().first, !username.isEmpty {
            return ensureAtPrefix(username)
        }
        if first.hasPrefix("@"), first.count > 1 {
            return first
        }
        return nil
    }

    /// Homepage → `razn.it`; `/start` → `Start`; other pages → readable page name.
    private static func raznIdentifier(host: String, pathSegments: [String]) -> String? {
        guard let page = websiteIdentifier(from: pathSegments) else {
            return stripWWW(host)
        }
        return looksTechnicalID(page) ? nil : page
    }

    private static func appStoreIdentifier(
        pathSegments: [String],
        queryItems: [URLQueryItem]?
    ) -> String? {
        let lowered = pathSegments.map { $0.lowercased() }
        let action = queryItems?.first(where: { $0.name.lowercased() == "action" })?.value?.lowercased()
        if action == "write-review"
            || lowered.contains(where: { $0.contains("review") || $0 == "write-review" }) {
            return "Review"
        }
        // apps.apple.com/app/name/id123 → prefer the app name slug
        if let appIndex = lowered.firstIndex(of: "app"),
           appIndex + 1 < pathSegments.count {
            let candidate = pathSegments[appIndex + 1]
            if !candidate.lowercased().hasPrefix("id") {
                return readablePathText(candidate)
            }
        }
        if let last = pathSegments.last, !last.lowercased().hasPrefix("id") {
            return readablePathText(last)
        }
        return nil
    }

    private static func websiteIdentifier(from pathSegments: [String]) -> String? {
        let meaningful = pathSegments.filter { segment in
            let lower = segment.lowercased()
            return !Self.websiteSkippedSegments.contains(lower)
        }
        guard let last = meaningful.last, !last.isEmpty else { return nil }
        return readablePathText(last)
    }

    // MARK: - Parsing utilities

    /// Mirrors `NFCViewModel.normalizeURLInput` for parse-only use.
    private static func normalizedForParsing(_ raw: String) -> String {
        let lowercased = raw.lowercased()
        if lowercased.hasPrefix("http://") ||
            lowercased.hasPrefix("https://") ||
            lowercased.hasPrefix("www.") {
            if lowercased.hasPrefix("www.") {
                return "https://\(raw)"
            }
            return raw
        }
        return "https://\(raw)"
    }

    private static func matchesHost(_ host: String, suffixes: [String]) -> Bool {
        suffixes.contains { suffix in
            host == suffix || host.hasSuffix(".\(suffix)")
        }
    }

    private static func stripWWW(_ host: String) -> String {
        if host.hasPrefix("www.") {
            return String(host.dropFirst(4))
        }
        return host
    }

    private static func firstMeaningfulSegment(
        _ pathSegments: [String],
        skipping extra: Set<String> = []
    ) -> String? {
        let skipped = Self.genericSkippedSegments.union(extra)
        return pathSegments.first { segment in
            let lower = segment.lowercased()
            return !skipped.contains(lower)
        }
    }

    private static func atHandle(_ handle: String?) -> String? {
        guard let handle, !handle.isEmpty else { return nil }
        return ensureAtPrefix(handle)
    }

    private static func ensureAtPrefix(_ handle: String) -> String {
        if handle.hasPrefix("@") { return handle }
        return "@\(handle)"
    }

    /// Percent-decodes, turns `-` / `_` into spaces, and title-cases words.
    private static func readablePathText(_ raw: String) -> String {
        let decoded = raw.removingPercentEncoding ?? raw
        let separators = CharacterSet(charactersIn: "-_")
        let words = decoded
            .components(separatedBy: separators)
            .filter { !$0.isEmpty }
        guard !words.isEmpty else { return decoded }
        return words
            .map { word in
                guard let first = word.first else { return word }
                return String(first).uppercased() + word.dropFirst().lowercased()
            }
            .joined(separator: " ")
    }
}
