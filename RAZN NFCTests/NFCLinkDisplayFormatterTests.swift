//
//  NFCLinkDisplayFormatterTests.swift
//  RAZN NFCTests
//

import XCTest
@testable import RAZN_NFC

final class NFCLinkDisplayFormatterTests: XCTestCase {

    // MARK: - Social platforms

    func testInstagramUsesShortBrandAndFitsBudget() {
        XCTAssertEqual(
            NFCLinkDisplayFormatter.displayLabel(for: "https://www.instagram.com/razn.official/"),
            "IG • @razn.official"
        )
        XCTAssertEqual(
            NFCLinkDisplayFormatter.displayLabel(for: "instagram.com/cool_user"),
            "IG • @cool_user"
        )
        XCTAssertEqual(
            NFCLinkDisplayFormatter.displayLabel(for: "https://www.instagram.com/razvanchiricia"),
            "IG • @razvanchiricia"
        )
        assertWithinLimit(NFCLinkDisplayFormatter.displayLabel(for: "https://www.instagram.com/razvanchiricia"))
    }

    func testWhatsAppMasksPhoneKeepingLastFour() {
        XCTAssertEqual(
            NFCLinkDisplayFormatter.displayLabel(for: "https://wa.me/15551234567"),
            "WhatsApp • ••••4567"
        )
        XCTAssertEqual(
            NFCLinkDisplayFormatter.displayLabel(for: "https://api.whatsapp.com/send?phone=491761234567"),
            "WhatsApp • ••••4567"
        )
        XCTAssertEqual(
            NFCLinkDisplayFormatter.displayLabel(for: "https://wa.me/393331230704"),
            "WhatsApp • ••••0704"
        )
    }

    func testTikTokUsername() {
        XCTAssertEqual(
            NFCLinkDisplayFormatter.displayLabel(for: "https://www.tiktok.com/@creator"),
            "TikTok • @creator"
        )
        XCTAssertEqual(
            NFCLinkDisplayFormatter.displayLabel(for: "https://www.tiktok.com/creator"),
            "TikTok • @creator"
        )
    }

    func testTelegramUsernameFitsOrMiddleTruncates() {
        XCTAssertEqual(
            NFCLinkDisplayFormatter.displayLabel(for: "https://t.me/razn_support"),
            "Telegram • @razn_support"
        )
        XCTAssertEqual(
            NFCLinkDisplayFormatter.displayLabel(for: "https://t.me/razvanchiricia"),
            "Telegram • @razvanchiricia"
        )
        // Over the cap → middle-truncate the handle only.
        XCTAssertEqual(
            NFCLinkDisplayFormatter.displayLabel(for: "https://t.me/razvanchiricia_official_it"),
            "Telegram • @razvanch…ficial_it"
        )
        assertWithinLimit(NFCLinkDisplayFormatter.displayLabel(for: "https://t.me/razvanchiricia"))
    }

    func testLinkedInReadableName() {
        XCTAssertEqual(
            NFCLinkDisplayFormatter.displayLabel(for: "https://www.linkedin.com/in/jane-doe"),
            "LinkedIn • Jane Doe"
        )
        XCTAssertEqual(
            NFCLinkDisplayFormatter.displayLabel(for: "https://www.linkedin.com/company/razn"),
            "LinkedIn • Razn"
        )
        XCTAssertEqual(
            NFCLinkDisplayFormatter.displayLabel(for: "https://www.linkedin.com/in/razvan-chiricia"),
            "LinkedIn • Razvan Chiricia"
        )
        assertWithinLimit(
            NFCLinkDisplayFormatter.displayLabel(for: "https://www.linkedin.com/in/razvan-chiricia")
        )
    }

    func testPayPalUsername() {
        XCTAssertEqual(
            NFCLinkDisplayFormatter.displayLabel(for: "https://paypal.me/razn"),
            "PayPal • razn"
        )
    }

    func testYouTubeHandleAndWatch() {
        XCTAssertEqual(
            NFCLinkDisplayFormatter.displayLabel(for: "https://www.youtube.com/@raznchannel"),
            "YouTube • @raznchannel"
        )
        XCTAssertEqual(
            NFCLinkDisplayFormatter.displayLabel(for: "https://www.youtube.com/watch?v=dQw4w9WgXcQ"),
            "YouTube • dQw4w9WgXcQ"
        )
        XCTAssertEqual(
            NFCLinkDisplayFormatter.displayLabel(for: "https://youtu.be/dQw4w9WgXcQ"),
            "YouTube • dQw4w9WgXcQ"
        )
    }

    func testXTwitterUsername() {
        XCTAssertEqual(
            NFCLinkDisplayFormatter.displayLabel(for: "https://x.com/razn_app"),
            "X • @razn_app"
        )
        XCTAssertEqual(
            NFCLinkDisplayFormatter.displayLabel(for: "https://twitter.com/razn_app"),
            "X • @razn_app"
        )
    }

    func testFacebookPage() {
        XCTAssertEqual(
            NFCLinkDisplayFormatter.displayLabel(for: "https://www.facebook.com/razn.page"),
            "Facebook • razn.page"
        )
    }

    func testAppStoreReview() {
        XCTAssertEqual(
            NFCLinkDisplayFormatter.displayLabel(
                for: "https://apps.apple.com/app/id6749680572?action=write-review"
            ),
            "App Store • Review"
        )
        XCTAssertEqual(
            NFCLinkDisplayFormatter.displayLabel(
                for: "https://apps.apple.com/us/app/razn/id6749680572"
            ),
            "App Store • Razn"
        )
    }

    // MARK: - Feedback 7.0 (#2–#9)

    func testFacebookTechnicalLinksShowOnlyFacebook() {
        let technical = [
            "https://www.facebook.com/share/192dHKbm9x/?mibextid=wwXIfr",
            "https://facebook.com/profile.php?id=100064512345678",
            "https://www.facebook.com/100064512345678",
            "https://www.facebook.com/reel/123456789012345",
            "https://fb.watch/AbC12dEf3/",
        ]
        for link in technical {
            XCTAssertEqual(NFCLinkDisplayFormatter.displayLabel(for: link), "Facebook", link)
        }
        XCTAssertEqual(NFCLinkDisplayFormatter.displayLabel(for: "https://facebook.com/razn.it"), "Facebook • razn.it")
    }

    func testSpotifyShowsContentTypeNotID() {
        let cases: [(String, String)] = [
            ("https://open.spotify.com/track/4uLU6hMCjMI75M1A2tKUQC?si=abc", "Spotify • Track"),
            ("https://open.spotify.com/intl-it/album/1ATL5GLyefJaxhQzSPVrLX", "Spotify • Album"),
            ("https://open.spotify.com/playlist/37i9dQZF1DXcBWIGoYBM5M", "Spotify • Playlist"),
            ("https://open.spotify.com/artist/0OdUWJ0sBjDrqHygGUXeCF", "Spotify • Artist"),
            ("https://spotify.link/AbCdEf123", "Spotify"),
        ]
        for (link, expected) in cases {
            XCTAssertEqual(NFCLinkDisplayFormatter.displayLabel(for: link), expected, link)
        }
    }

    func testRevolutUsernameAsWritten() {
        XCTAssertEqual(NFCLinkDisplayFormatter.displayLabel(for: "https://revolut.me/razpayment"), "Revolut • razpayment")
        XCTAssertEqual(NFCLinkDisplayFormatter.displayLabel(for: "revolut.me/@razpayment"), "Revolut • razpayment")
        XCTAssertEqual(NFCLinkDisplayFormatter.displayLabel(for: "https://www.revolut.com/it-IT/"), "Revolut")
    }

    func testGoogleReview() {
        let links = [
            "https://g.page/r/CRz1aBcDeFgHEBM/review",
            "https://search.google.com/local/writereview?placeid=ChIJxyz",
            "https://www.google.com/maps/place/Razn/@41.9,12.5,17z/data=!4m8!3m7!9m1!1b1?entry=ttu&review=1",
        ]
        for link in links {
            XCTAssertEqual(NFCLinkDisplayFormatter.displayLabel(for: link), "Google • Review", link)
        }
    }

    func testRaznStartPage() {
        XCTAssertEqual(NFCLinkDisplayFormatter.displayLabel(for: "https://razn.it/start"), "RAZN • Start")
        XCTAssertEqual(NFCLinkDisplayFormatter.displayLabel(for: "https://www.razn.it/"), "RAZN • razn.it")
    }

    func testLinkedInDropsTrailingID() {
        XCTAssertEqual(
            NFCLinkDisplayFormatter.displayLabel(for: "https://www.linkedin.com/in/razvan-chiricia-2855b9413"),
            "LinkedIn • Razvan Chiricia"
        )
        XCTAssertEqual(
            NFCLinkDisplayFormatter.parts(for: "https://www.linkedin.com/in/razvan-chiricia-2855b9413").truncation,
            .tail
        )
    }

    func testYouTubeHandleWithoutQueryAndKeepsLastFour() {
        XCTAssertEqual(
            NFCLinkDisplayFormatter.parts(for: "https://youtube.com/@razvanchiricia1708?si=AbCdEf").identifier,
            "@razvanchiricia1708"
        )
        XCTAssertEqual(
            NFCLinkDisplayFormatter.truncate("@razvanchiricia1708", maxLength: 12, mode: .keepEnd),
            "@razvan…1708"
        )
        let label = NFCLinkDisplayFormatter.displayLabel(for: "https://youtube.com/@razvanchiricia1708?si=AbCdEf")
        XCTAssertTrue(label.hasPrefix("YouTube • @razvan"), label)
        XCTAssertTrue(label.hasSuffix("1708"), label)
        assertWithinLimit(label)
    }

    func testSnapchat() {
        XCTAssertEqual(NFCLinkDisplayFormatter.displayLabel(for: "https://snapchat.com/add/razn.it"), "Snapchat • @razn.it")
        XCTAssertEqual(NFCLinkDisplayFormatter.displayLabel(for: "https://snapchat.com/t/A7WGgiVe"), "Snapchat")
    }

    func testTechnicalIDHeuristic() {
        for id in ["192dHKbm9x", "A7WGgiVe", "100064512345678", "2855b9413"] {
            XCTAssertTrue(NFCLinkDisplayFormatter.looksTechnicalID(id), id)
        }
        for name in ["razn.it", "razvanchiricia1708", "jane_doe", "razpayment", "Start"] {
            XCTAssertFalse(NFCLinkDisplayFormatter.looksTechnicalID(name), name)
        }
    }

    // MARK: - Websites (path-aware)

    func testRaznItPagesAreDistinguishable() {
        XCTAssertEqual(
            NFCLinkDisplayFormatter.displayLabel(for: "https://razn.it/pages/start"),
            "RAZN • Start"
        )
        XCTAssertEqual(
            NFCLinkDisplayFormatter.displayLabel(for: "https://razn.it/pages/il-centimetro-rosso-di-vlad"),
            "RAZN • Il Centimet…sso Di Vlad"
        )
        XCTAssertEqual(
            NFCLinkDisplayFormatter.displayLabel(for: "https://razn.it"),
            "RAZN • razn.it"
        )
        assertWithinLimit(
            NFCLinkDisplayFormatter.displayLabel(for: "https://razn.it/pages/il-centimetro-rosso-di-vlad")
        )
    }

    func testGenericDomainWithPath() {
        XCTAssertEqual(
            NFCLinkDisplayFormatter.displayLabel(for: "https://www.example.com/path?q=1"),
            "example.com • Path"
        )
        XCTAssertEqual(
            NFCLinkDisplayFormatter.displayLabel(for: "https://docs.apple.com/ios"),
            "docs.apple.com • Ios"
        )
    }

    // MARK: - Budget helpers

    func testComposeNeverExceedsMaxLength() {
        let label = NFCLinkDisplayFormatter.compose(
            platform: "Telegram",
            identifier: "@very_long_username_here_and_more"
        )
        XCTAssertEqual(label.count, NFCLinkDisplayFormatter.maxLength)
        XCTAssertTrue(label.hasPrefix("Telegram • "))
        XCTAssertTrue(label.contains("…"))
    }

    func testMiddleEllipsisKeepsStartAndEnd() {
        XCTAssertEqual(
            NFCLinkDisplayFormatter.truncateMiddle("@razvanchiricia", maxLength: 14),
            "@razvan…iricia"
        )
        XCTAssertEqual(
            NFCLinkDisplayFormatter.truncateMiddle("Il Centimetro Rosso Di Vlad", maxLength: 15),
            "Il Cent…Di Vlad"
        )
    }

    func testEmptyAndUnparseableReturnOriginal() {
        XCTAssertEqual(NFCLinkDisplayFormatter.displayLabel(for: "tel:+393666760704"), "+393666760704")
        XCTAssertEqual(NFCLinkDisplayFormatter.displayLabel(for: ""), "")
        XCTAssertEqual(NFCLinkDisplayFormatter.displayLabel(for: "   "), "")
        XCTAssertEqual(NFCLinkDisplayFormatter.displayLabel(for: "not a url"), "not a url")
    }

    func testFormatterDoesNotMutateSource() {
        var source = "https://www.instagram.com/razn/"
        let before = source
        _ = NFCLinkDisplayFormatter.displayLabel(for: source)
        XCTAssertEqual(source, before)
        XCTAssertEqual(source, "https://www.instagram.com/razn/")
    }

    // MARK: - Helpers

    private func assertWithinLimit(_ label: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertLessThanOrEqual(
            label.count,
            NFCLinkDisplayFormatter.maxLength,
            "Label exceeded \(NFCLinkDisplayFormatter.maxLength) chars: \(label)",
            file: file,
            line: line
        )
    }
}
