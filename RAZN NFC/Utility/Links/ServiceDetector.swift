//
//  ServiceDetector.swift
//  RAZN NFC
//
//  Recognizes the service behind a saved link (Instagram, WhatsApp, Telegram …)
//  so the quick button can show that service's name + black icon.
//  Unknown links return nil → the button keeps its generic category name/icon.
//

import Foundation

/// Icon shown on a quick button. Brand icons are monochrome template SVGs in
/// Assets.xcassets (`brand_*`), so they are tinted black like the SF Symbols.
enum ButtonIcon: Equatable {
    case symbol(String)
    case asset(String)
}

struct LinkService: Equatable, Identifiable {
    let id: String
    let name: String
    let icon: ButtonIcon
}

/// What the quick button shows once a recognized link is saved.
/// Change `ServiceBranding.mode` to switch behavior app-wide.
enum ServiceBranding {
    enum Mode {
        /// Button shows "Instagram" + Instagram icon. (Default, as requested.)
        case iconAndName
        /// Button keeps its category name ("Social") and only swaps the icon.
        case iconOnly
    }

    static var mode: Mode = .iconAndName
}

enum ServiceDetector {

    struct Rule {
        let service: LinkService
        /// Exact host or any subdomain of it (`instagram.com` matches `www.instagram.com`).
        var hosts: [String] = []
        /// Second-level label on any TLD (`tripadvisor` matches `tripadvisor.it`, `tripadvisor.co.uk`).
        var labels: [String] = []
        /// Custom URL schemes (`tg`, `whatsapp`).
        var schemes: [String] = []
        /// If set, the path must start with one of these (used for `google.com/maps`).
        var pathPrefixes: [String] = []
    }

    // MARK: - Services

    static let instagram = LinkService(id: "instagram", name: "Instagram", icon: .asset("brand_instagram"))
    static let whatsapp = LinkService(id: "whatsapp", name: "WhatsApp", icon: .asset("brand_whatsapp"))
    static let telegram = LinkService(id: "telegram", name: "Telegram", icon: .asset("brand_telegram"))
    static let signal = LinkService(id: "signal", name: "Signal", icon: .asset("brand_signal"))
    static let linkedin = LinkService(id: "linkedin", name: "LinkedIn", icon: .asset("brand_linkedin"))
    static let spotify = LinkService(id: "spotify", name: "Spotify", icon: .asset("brand_spotify"))
    static let youtube = LinkService(id: "youtube", name: "YouTube", icon: .asset("brand_youtube"))
    static let facebook = LinkService(id: "facebook", name: "Facebook", icon: .asset("brand_facebook"))
    static let messenger = LinkService(id: "messenger", name: "Messenger", icon: .asset("brand_messenger"))
    static let tiktok = LinkService(id: "tiktok", name: "TikTok", icon: .asset("brand_tiktok"))
    static let x = LinkService(id: "x", name: "X", icon: .asset("brand_x"))
    static let threads = LinkService(id: "threads", name: "Threads", icon: .asset("brand_threads"))
    static let snapchat = LinkService(id: "snapchat", name: "Snapchat", icon: .asset("brand_snapchat"))
    static let pinterest = LinkService(id: "pinterest", name: "Pinterest", icon: .asset("brand_pinterest"))
    static let paypal = LinkService(id: "paypal", name: "PayPal", icon: .asset("brand_paypal"))
    static let revolut = LinkService(id: "revolut", name: "Revolut", icon: .asset("brand_revolut"))
    static let googleMaps = LinkService(id: "googlemaps", name: "Maps", icon: .asset("brand_googlemaps"))
    static let googleMeet = LinkService(id: "googlemeet", name: "Meet", icon: .asset("brand_googlemeet"))
    static let google = LinkService(id: "google", name: "Google", icon: .asset("brand_google"))
    static let tripadvisor = LinkService(id: "tripadvisor", name: "Tripadvisor", icon: .asset("brand_tripadvisor"))
    static let trustpilot = LinkService(id: "trustpilot", name: "Trustpilot", icon: .asset("brand_trustpilot"))
    static let yelp = LinkService(id: "yelp", name: "Yelp", icon: .asset("brand_yelp"))
    static let github = LinkService(id: "github", name: "GitHub", icon: .asset("brand_github"))
    static let discord = LinkService(id: "discord", name: "Discord", icon: .asset("brand_discord"))
    static let twitch = LinkService(id: "twitch", name: "Twitch", icon: .asset("brand_twitch"))
    static let soundcloud = LinkService(id: "soundcloud", name: "SoundCloud", icon: .asset("brand_soundcloud"))
    static let appleMusic = LinkService(id: "applemusic", name: "Apple Music", icon: .asset("brand_applemusic"))
    static let viber = LinkService(id: "viber", name: "Viber", icon: .asset("brand_viber"))
    static let wechat = LinkService(id: "wechat", name: "WeChat", icon: .asset("brand_wechat"))
    static let line = LinkService(id: "line", name: "LINE", icon: .asset("brand_line"))
    static let calendly = LinkService(id: "calendly", name: "Calendly", icon: .asset("brand_calendly"))
    static let linktree = LinkService(id: "linktree", name: "Linktree", icon: .asset("brand_linktree"))
    static let vimeo = LinkService(id: "vimeo", name: "Vimeo", icon: .asset("brand_vimeo"))
    static let behance = LinkService(id: "behance", name: "Behance", icon: .asset("brand_behance"))
    static let dribbble = LinkService(id: "dribbble", name: "Dribbble", icon: .asset("brand_dribbble"))
    static let reddit = LinkService(id: "reddit", name: "Reddit", icon: .asset("brand_reddit"))
    static let tumblr = LinkService(id: "tumblr", name: "Tumblr", icon: .asset("brand_tumblr"))
    static let bluesky = LinkService(id: "bluesky", name: "Bluesky", icon: .asset("brand_bluesky"))
    static let airbnb = LinkService(id: "airbnb", name: "Airbnb", icon: .asset("brand_airbnb"))
    static let etsy = LinkService(id: "etsy", name: "Etsy", icon: .asset("brand_etsy"))
    static let amazon = LinkService(id: "amazon", name: "Amazon", icon: .asset("brand_amazon"))
    static let patreon = LinkService(id: "patreon", name: "Patreon", icon: .asset("brand_patreon"))
    static let kofi = LinkService(id: "kofi", name: "Ko-fi", icon: .asset("brand_kofi"))
    static let substack = LinkService(id: "substack", name: "Substack", icon: .asset("brand_substack"))
    static let medium = LinkService(id: "medium", name: "Medium", icon: .asset("brand_medium"))
    static let zoom = LinkService(id: "zoom", name: "Zoom", icon: .asset("brand_zoom"))
    static let razn = LinkService(id: "razn", name: "RAZN", icon: .asset("brand_razn"))
    static let email = LinkService(id: "email", name: "Email", icon: .symbol("envelope"))
    static let phone = LinkService(id: "phone", name: "Phone", icon: .symbol("phone"))
    static let sms = LinkService(id: "sms", name: "SMS", icon: .symbol("message"))

    /// Ordered: the first matching rule wins, so specific hosts come before broad ones.
    static let rules: [Rule] = [
        Rule(service: whatsapp, hosts: ["wa.me", "whatsapp.com", "whatsapp.net"], schemes: ["whatsapp"]),
        Rule(service: telegram, hosts: ["t.me", "telegram.me", "telegram.org", "telegram.dog"], schemes: ["tg"]),
        Rule(service: signal, hosts: ["signal.me", "signal.group", "signal.org"], schemes: ["sgnl"]),
        Rule(service: messenger, hosts: ["m.me", "messenger.com"], schemes: ["fb-messenger"]),
        Rule(service: instagram, hosts: ["instagram.com", "instagr.am", "ig.me"], schemes: ["instagram"]),
        Rule(service: facebook, hosts: ["facebook.com", "fb.com", "fb.me", "fb.watch"], schemes: ["fb"]),
        Rule(service: linkedin, hosts: ["linkedin.com", "lnkd.in"], schemes: ["linkedin"]),
        Rule(service: spotify, hosts: ["spotify.com", "spotify.link", "spoti.fi"], schemes: ["spotify"]),
        Rule(service: youtube, hosts: ["youtube.com", "youtu.be", "youtube-nocookie.com"], schemes: ["youtube"]),
        Rule(service: tiktok, hosts: ["tiktok.com"], schemes: ["tiktok", "snssdk1233"]),
        Rule(service: x, hosts: ["x.com", "twitter.com"], schemes: ["twitter"]),
        Rule(service: threads, hosts: ["threads.net", "threads.com"], schemes: ["barcelona"]),
        Rule(service: snapchat, hosts: ["snapchat.com"], schemes: ["snapchat"]),
        Rule(service: pinterest, hosts: ["pin.it"], labels: ["pinterest"]),
        Rule(service: paypal, hosts: ["paypal.me"], labels: ["paypal"]),
        Rule(service: revolut, hosts: ["revolut.me", "revolut.com"]),
        Rule(service: googleMaps, hosts: ["maps.google.com", "maps.app.goo.gl"], schemes: ["comgooglemaps"]),
        Rule(service: googleMaps, hosts: ["goo.gl"], pathPrefixes: ["/maps"]),
        Rule(service: googleMaps, labels: ["google"], pathPrefixes: ["/maps"]),
        Rule(service: googleMeet, hosts: ["meet.google.com"]),
        Rule(service: google, hosts: ["g.page", "g.co"], labels: ["google"]),
        Rule(service: tripadvisor, labels: ["tripadvisor"]),
        Rule(service: trustpilot, labels: ["trustpilot"]),
        Rule(service: yelp, labels: ["yelp"]),
        Rule(service: github, hosts: ["github.com", "github.io"]),
        Rule(service: discord, hosts: ["discord.gg", "discord.com", "discordapp.com"]),
        Rule(service: twitch, hosts: ["twitch.tv"]),
        Rule(service: soundcloud, hosts: ["soundcloud.com", "snd.sc"]),
        Rule(service: appleMusic, hosts: ["music.apple.com"]),
        Rule(service: viber, hosts: ["viber.com", "vb.me"], schemes: ["viber"]),
        Rule(service: wechat, hosts: ["wechat.com", "weixin.qq.com"], schemes: ["weixin"]),
        Rule(service: line, hosts: ["line.me", "lin.ee"], schemes: ["line"]),
        Rule(service: calendly, hosts: ["calendly.com"]),
        Rule(service: linktree, hosts: ["linktr.ee", "linktree.com"]),
        Rule(service: vimeo, hosts: ["vimeo.com"]),
        Rule(service: behance, hosts: ["behance.net"]),
        Rule(service: dribbble, hosts: ["dribbble.com"]),
        Rule(service: reddit, hosts: ["reddit.com", "redd.it"]),
        Rule(service: tumblr, hosts: ["tumblr.com"]),
        Rule(service: bluesky, hosts: ["bsky.app"]),
        Rule(service: airbnb, labels: ["airbnb"]),
        Rule(service: etsy, hosts: ["etsy.com", "etsy.me"]),
        Rule(service: amazon, hosts: ["amzn.to", "amzn.eu", "a.co"], labels: ["amazon"]),
        Rule(service: patreon, hosts: ["patreon.com"]),
        Rule(service: kofi, hosts: ["ko-fi.com"]),
        Rule(service: substack, hosts: ["substack.com"]),
        Rule(service: medium, hosts: ["medium.com"]),
        Rule(service: zoom, hosts: ["zoom.us", "zoom.com"]),
        Rule(service: razn, hosts: ["razn.it"]),
        Rule(service: email, schemes: ["mailto"]),
        Rule(service: phone, schemes: ["tel"]),
        Rule(service: sms, schemes: ["sms"]),
    ]

    /// Every service the detector can return (unique, rule order).
    static var allServices: [LinkService] {
        var seen = Set<String>()
        return rules.compactMap { seen.insert($0.service.id).inserted ? $0.service : nil }
    }

    // MARK: - Detection

    static func detect(_ link: String?) -> LinkService? {
        let normalized = LinkNormalizer.normalize(link)
        guard !normalized.isEmpty else { return nil }

        let scheme = LinkNormalizer.explicitScheme(of: normalized) ?? "https"
        let isWeb = scheme == "http" || scheme == "https"

        if !isWeb {
            return rules.first(where: { $0.schemes.contains(scheme) })?.service
        }

        guard let components = URLComponents(string: normalized),
              var host = components.host?.lowercased(), !host.isEmpty
        else { return nil }
        if host.hasSuffix(".") { host.removeLast() }
        let path = components.path.lowercased()

        return rules.first(where: { matches($0, host: host, path: path) })?.service
    }

    private static func matches(_ rule: Rule, host: String, path: String) -> Bool {
        let hostMatches = rule.hosts.contains { host == $0 || host.hasSuffix("." + $0) }
        let labelMatches: Bool = {
            guard !rule.labels.isEmpty else { return false }
            // Drop the final TLD label: `www.tripadvisor.co.uk` → [www, tripadvisor, co]
            let parts = host.split(separator: ".").map(String.init)
            guard parts.count >= 2 else { return false }
            return parts.dropLast().contains { rule.labels.contains($0) }
        }()
        guard hostMatches || labelMatches else { return false }
        guard !rule.pathPrefixes.isEmpty else { return true }
        return rule.pathPrefixes.contains { path.hasPrefix($0) }
    }
}
