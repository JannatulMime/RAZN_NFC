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
    /// Phone-type buttons never brand, so this is always nil for them.
    var detectedService: LinkService? {
        guard hasLink, !type.keepsFixedBranding else { return nil }
        return ServiceDetector.detect(savedLink)
    }

    /// Name shown under the button: the service name for recognized links
    /// (when `ServiceBranding.mode == .iconAndName`), otherwise the category name.
    var displayLabel: String {
        guard let service = detectedService, ServiceBranding.mode == .iconAndName else {
            return type.label
        }
        return service.name
    }

    /// Icon shown on the button: the service icon for recognized links, otherwise the category icon.
    var displayIcon: ButtonIcon {
        detectedService?.icon ?? type.defaultIcon
    }
}

struct NFCIcon_Previews: PreviewProvider {
    static var previews: some View {
        let icon = NFCIcon(type: .custom, savedLink: "https://example.com")
        return Text("\(icon.displayLabel) - Has Link: \(icon.hasLink ? "Yes" : "No")")
            .padding()
    }
}
