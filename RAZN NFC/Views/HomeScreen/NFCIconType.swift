//
//  NFCIconType.swift
//  RAZN NFC
//

import SwiftUI

/// The 8 quick-button slots. Slots have no fixed name or logo: an empty slot shows only "+"
/// and a filled slot takes the look of the saved link's service.
/// Raw values are persistence keys (`nfc_link_<rawValue>`), so they must not change
/// (they predate the neutral slots, e.g. `.chat` was "Phone").
enum NFCIconType: String, CaseIterable, Identifiable, Codable {
    case social
    case chat
    case business
    case review
    case custom
    case pay
    case website
    case link

    var id: String { rawValue }

    static let displayOrder: [NFCIconType] = [
        .social, .chat, .business, .review,
        .custom, .pay, .website, .link
    ]
}
