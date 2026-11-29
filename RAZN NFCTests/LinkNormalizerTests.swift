//
//  LinkNormalizerTests.swift
//  RAZN NFCTests
//

import XCTest

@testable import RAZN_NFC

final class LinkNormalizerTests: XCTestCase {

    func testEmptyInputNormalizesToEmpty() {
        XCTAssertEqual(LinkNormalizer.normalize(nil), "")
        XCTAssertEqual(LinkNormalizer.normalize(""), "")
        XCTAssertEqual(LinkNormalizer.normalize("   \n"), "")
    }

    func testBareDomainGetsHTTPS() {
        XCTAssertEqual(LinkNormalizer.normalize("instagram.com/razn.it"), "https://instagram.com/razn.it")
        XCTAssertEqual(LinkNormalizer.normalize("www.razn.it"), "https://www.razn.it")
        XCTAssertEqual(LinkNormalizer.normalize("  razn.it  "), "https://razn.it")
    }

    func testPortIsNotMistakenForScheme() {
        XCTAssertEqual(LinkNormalizer.normalize("example.com:8080/path"), "https://example.com:8080/path")
    }

    func testExistingWebSchemeIsKept() {
        XCTAssertEqual(LinkNormalizer.normalize("https://wa.me/393666760704"), "https://wa.me/393666760704")
        XCTAssertEqual(LinkNormalizer.normalize("http://razn.it"), "http://razn.it")
        XCTAssertEqual(LinkNormalizer.normalize("HTTPS://RAZN.IT"), "HTTPS://RAZN.IT")
    }

    /// Requirement: a pasted WhatsApp / Telegram / Signal (or any) link is saved without changes.
    func testAppSchemesAreKeptUnchanged() {
        let links = [
            "whatsapp://send?phone=393666760704",
            "tg://resolve?domain=razn",
            "sgnl://signal.me/#p/+393666760704",
            "mailto:hello@razn.it",
            "tel:+393666760704",
            "sms:+393666760704",
            "spotify:artist:123",
        ]
        for link in links {
            XCTAssertEqual(LinkNormalizer.normalize(link), link, link)
            XCTAssertNotNil(LinkNormalizer.explicitScheme(of: link), link)
        }
    }

    func testIsValidWebURL() {
        XCTAssertTrue(LinkNormalizer.isValidWebURL("razn.it"))
        XCTAssertTrue(LinkNormalizer.isValidWebURL("https://www.instagram.com/razn.it"))
        XCTAssertFalse(LinkNormalizer.isValidWebURL("hello"))
        XCTAssertFalse(LinkNormalizer.isValidWebURL(""))
        XCTAssertFalse(LinkNormalizer.isValidWebURL("tg://resolve?domain=razn"))
    }

    func testLooksLikeURL() {
        XCTAssertTrue(LinkNormalizer.looksLikeURL("https://wa.me/393666760704"))
        XCTAssertTrue(LinkNormalizer.looksLikeURL("wa.me/393666760704"))
        XCTAssertTrue(LinkNormalizer.looksLikeURL("t.me/razn"))
        XCTAssertTrue(LinkNormalizer.looksLikeURL("tg://resolve?domain=razn"))
        XCTAssertTrue(LinkNormalizer.looksLikeURL("razn.it"))

        XCTAssertFalse(LinkNormalizer.looksLikeURL("+39 366 676 0704"))
        XCTAssertFalse(LinkNormalizer.looksLikeURL("366-676-0704"))
        XCTAssertFalse(LinkNormalizer.looksLikeURL("366.676.0704"))
        XCTAssertFalse(LinkNormalizer.looksLikeURL("hello"))
        XCTAssertFalse(LinkNormalizer.looksLikeURL("hello world.com"))
        XCTAssertFalse(LinkNormalizer.looksLikeURL("1.5"))
        XCTAssertFalse(LinkNormalizer.looksLikeURL(""))
    }
}
