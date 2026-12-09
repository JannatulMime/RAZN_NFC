//
//  ButtonIconView.swift
//  RAZN NFC
//
//  Renders a quick-button icon (SF Symbol or monochrome brand SVG) at the same
//  visual size and tinted with the same color, so brand icons stay black and
//  consistent with the rest of the grid.
//

import SwiftUI

struct ButtonIconView: View {
    let icon: ButtonIcon
    /// Point size of the SF Symbol; brand glyphs are drawn slightly smaller to match its optical size.
    let size: CGFloat
    var color: Color = .black

    var body: some View {
        switch icon {
        case .symbol(let name):
            Image(systemName: name)
                .font(.system(size: size, weight: .regular))
                .foregroundStyle(color)
        case .asset(let name):
            // Wordmarks (RAZN) are wide: give them more width at a smaller height so they stay legible.
            let isWide = Self.wideAssets.contains(name)
            Image(name)
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(width: size * (isWide ? 1.7 : 0.92), height: size * (isWide ? 0.7 : 0.92))
                .foregroundStyle(color)
        }
    }

    private static let wideAssets: Set<String> = ["brand_razn"]
}

struct ButtonIconView_Previews: PreviewProvider {
    static var previews: some View {
        HStack(spacing: 16) {
            ButtonIconView(icon: .symbol("hand.thumbsup"), size: 24)
            ButtonIconView(icon: .asset("brand_instagram"), size: 24)
            ButtonIconView(icon: .asset("brand_whatsapp"), size: 24)
            ButtonIconView(icon: .asset("brand_spotify"), size: 24)
        }
        .padding()
        .background(Color.white)
    }
}
