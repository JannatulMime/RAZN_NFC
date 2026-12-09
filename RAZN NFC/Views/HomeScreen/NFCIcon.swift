//
//  NFCIcon.swift
//  RAZN NFC
//

import Foundation
import SwiftUI

struct NFCIcon: Identifiable, Equatable {
    let id: UUID
    let type: NFCIconType
    var savedLink: String?

    init(id: UUID = UUID(), type: NFCIconType, savedLink: String? = nil) {
        self.id = id
        self.type = type
        self.savedLink = savedLink
    }

    var hasLink: Bool {
        guard let savedLink else { return false }
        return !savedLink.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Service recognized from the saved link (Instagram, WhatsApp …), nil if none/unknown.
    var detectedService: LinkService? {
        guard hasLink else { return nil }
        return ServiceDetector.detect(savedLink)
    }

    /// Name shown under the button. Empty for an empty slot (it only shows "+"),
    /// the service name for recognized links, otherwise the link's domain.
    var displayLabel: String {
        guard hasLink else { return "" }
        if let service = detectedService {
            return ServiceBranding.mode == .iconAndName ? service.name : ""
        }
        return Self.domainLabel(for: savedLink)
    }

    /// Icon shown on the button: "+" when empty, the service icon for recognized links,
    /// otherwise a generic link icon.
    var displayIcon: ButtonIcon {
        guard hasLink else { return .symbol("plus") }
        return detectedService?.icon ?? .symbol("link")
    }

    /// Spoken name of the button.
    var accessibilityName: String {
        guard hasLink else { return "Empty slot, add a link" }
        let label = displayLabel
        return label.isEmpty ? "Link" : label
    }

    /// Short name for analytics events.
    var analyticsCategory: String {
        detectedService?.name ?? "Link"
    }

    /// Longest name shown in full in the small slot; longer ones show `slotTruncatedLength` letters + `…`.
    static let slotMaxLength = 11
    static let slotTruncatedLength = 8

    /// Slot name for an unrecognized website: only the site name, no `www.` or extension,
    /// at most 11 letters, else 8 letters + `…` (the font never shrinks).
    /// `https://www.mysite.com/a/b` → `Mysite`, `internationalbusinessmachines.com` → `Internat…`.
    static func domainLabel(for link: String?) -> String {
        let trimmed = link?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let normalized = LinkNormalizer.normalize(trimmed)
        let name: String
        if let host = URLComponents(string: normalized)?.host?.lowercased(), !host.isEmpty {
            name = siteName(fromHost: host)
        } else {
            name = trimmed
        }
        return shortSlotName(name)
    }

    /// Second-level extensions that sit in front of a country code (`example.co.uk`).
    private static let secondLevelExtensions: Set<String> = ["co", "com", "org", "net", "gov", "edu", "ac", "ne", "or", "go"]

    /// `www.shop.example.co.uk` → `example`.
    static func siteName(fromHost host: String) -> String {
        var labels = host.split(separator: ".").map(String.init).filter { !$0.isEmpty }
        if labels.first == "www" { labels.removeFirst() }
        guard labels.count >= 2 else { return labels.first ?? host }
        labels.removeLast() // .com / .it / .uk …
        if labels.count >= 2, let last = labels.last, secondLevelExtensions.contains(last) {
            labels.removeLast() // .co of .co.uk
        }
        return labels.last ?? host
    }

    static func shortSlotName(_ name: String) -> String {
        guard let first = name.first else { return name }
        let capitalized = String(first).uppercased() + name.dropFirst()
        guard capitalized.count > slotMaxLength else { return capitalized }
        return String(capitalized.prefix(slotTruncatedLength)) + "…"
    }
}

struct NFCIcon_Previews: PreviewProvider {
    static var previews: some View {
        let icon = NFCIcon(type: .custom, savedLink: "https://example.com")
        return Text("\(icon.displayLabel) - Has Link: \(icon.hasLink ? "Yes" : "No")")
            .padding()
    }
}
