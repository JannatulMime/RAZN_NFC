//
//  ServiceDetectorTests.swift
//  RAZN NFCTests
//

import XCTest
import UIKit

@testable import RAZN_NFC

final class ServiceDetectorTests: XCTestCase {

    override func tearDown() {
        ServiceBranding.mode = .iconAndName
        super.tearDown()
    }

    private func assertDetects(_ links: [String], _ expected: LinkService, file: StaticString = #filePath, line: UInt = #line) {
        for link in links {
            XCTAssertEqual(ServiceDetector.detect(link)?.id, expected.id, link, file: file, line: line)
        }
    }

    // MARK: - Services from the requirements

    func testInstagram() {
        assertDetects([
            "https://www.instagram.com/razn.it",
            "instagram.com/razn.it",
            "https://instagr.am/p/abc",
            "https://www.instagram.com/razn.it?igsh=MWZnbHd3ajR1bGh6NQ%3D%3D&utm_source=qr",
        ], ServiceDetector.instagram)
    }

    func testWhatsApp() {
        assertDetects([
            "https://wa.me/393666760704",
            "https://api.whatsapp.com/send?phone=393666760704",
            "https://chat.whatsapp.com/AbCdEf",
            "whatsapp://send?phone=393666760704",
        ], ServiceDetector.whatsapp)
    }

    func testTelegram() {
        assertDetects(["https://t.me/razn", "telegram.me/razn", "tg://resolve?domain=razn"], ServiceDetector.telegram)
    }

    func testLinkedIn() {
        assertDetects(["https://www.linkedin.com/in/razn", "https://lnkd.in/abc", "it.linkedin.com/company/razn"], ServiceDetector.linkedin)
    }

    func testSpotify() {
        assertDetects(["https://open.spotify.com/artist/123", "https://spotify.link/abc", "spotify:artist:123"], ServiceDetector.spotify)
    }

    func testYouTube() {
        assertDetects([
            "https://youtu.be/abc",
            "https://m.youtube.com/watch?v=1",
            "https://www.youtube.com/@razn",
            "https://music.youtube.com/watch?v=1",
        ], ServiceDetector.youtube)
    }

    // MARK: - Other common services

    func testSignal() {
        assertDetects(["https://signal.me/#p/+393666760704", "sgnl://signal.me/#p/+393666760704"], ServiceDetector.signal)
    }

    func testMessengerBeforeFacebook() {
        assertDetects(["https://m.me/razn"], ServiceDetector.messenger)
        assertDetects(["https://www.facebook.com/razn", "https://fb.me/razn"], ServiceDetector.facebook)
    }

    func testGoogleFamily() {
        assertDetects([
            "https://maps.app.goo.gl/abc",
            "https://www.google.com/maps/place/Razn",
            "https://www.google.it/maps/@45.1,9.2",
            "https://goo.gl/maps/abc",
        ], ServiceDetector.googleMaps)
        assertDetects(["https://meet.google.com/abc-defg-hij"], ServiceDetector.googleMeet)
        assertDetects([
            "https://g.page/r/abc/review",
            "https://search.google.com/local/writereview?placeid=abc",
        ], ServiceDetector.google)
    }

    func testCountryDomainsByLabel() {
        assertDetects(["https://www.tripadvisor.it/Restaurant_Review", "tripadvisor.co.uk/x"], ServiceDetector.tripadvisor)
        assertDetects(["https://www.amazon.it/dp/123", "https://amzn.to/abc"], ServiceDetector.amazon)
        assertDetects(["https://paypal.me/razn", "https://www.paypal.com/paypalme/razn"], ServiceDetector.paypal)
    }

    func testXDoesNotMatchLookalikeHosts() {
        assertDetects(["https://x.com/razn", "https://twitter.com/razn", "https://mobile.twitter.com/razn"], ServiceDetector.x)
        XCTAssertNil(ServiceDetector.detect("https://box.com/file"))
    }

    func testSchemesWithoutHost() {
        assertDetects(["mailto:hello@razn.it"], ServiceDetector.email)
        assertDetects(["tel:+393666760704"], ServiceDetector.phone)
    }

    // MARK: - Unknown → generic

    func testRaznIsRecognized() {
        assertDetects(["https://razn.it", "https://www.razn.it/start", "razn.it/pages/start"], ServiceDetector.razn)
    }

    func testUnknownLinksReturnNil() {
        XCTAssertNil(ServiceDetector.detect("https://example.it"))
        XCTAssertNil(ServiceDetector.detect("https://notrazn.it"))
        XCTAssertNil(ServiceDetector.detect("https://notinstagram.com/razn"))
        XCTAssertNil(ServiceDetector.detect("https://instagram.com.evil.io/razn"))
        XCTAssertNil(ServiceDetector.detect("hello"))
        XCTAssertNil(ServiceDetector.detect(""))
        XCTAssertNil(ServiceDetector.detect(nil))
    }

    // MARK: - Assets

    /// Every brand icon referenced by the detector must exist in the asset catalog.
    func testEveryBrandIconExistsInAssetCatalog() {
        for service in ServiceDetector.allServices {
            switch service.icon {
            case .asset(let name):
                XCTAssertNotNil(UIImage(named: name, in: Bundle.main, compatibleWith: nil), "Missing asset \(name)")
            case .symbol(let name):
                XCTAssertNotNil(UIImage(systemName: name), "Missing SF Symbol \(name)")
            }
        }
    }

    func testServiceIdsAreUnique() {
        let ids = ServiceDetector.allServices.map(\.id)
        XCTAssertEqual(ids.count, Set(ids).count)
    }
}
