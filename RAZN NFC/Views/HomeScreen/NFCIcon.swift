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

    /// `https://www.mysite.com/a/b` → `mysite.com`. Falls back to the trimmed text.
    static func domainLabel(for link: String?) -> String {
        let trimmed = link?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let normalized = LinkNormalizer.normalize(trimmed)
        if var host = URLComponents(string: normalized)?.host?.lowercased(), !host.isEmpty {
            if host.hasPrefix("www.") { host.removeFirst(4) }
            return host
        }
        return trimmed
    }
}

struct NFCIcon_Previews: PreviewProvider {
    static var previews: some View {
        let icon = NFCIcon(type: .custom, savedLink: "https://example.com")
        return Text("\(icon.displayLabel) - Has Link: \(icon.hasLink ? "Yes" : "No")")
            .padding()
    }
}
