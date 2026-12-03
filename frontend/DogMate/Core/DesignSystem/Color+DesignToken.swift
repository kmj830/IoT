import SwiftUI
import UIKit

extension Color {
    init(hex: String) {
        let components = Self.rgba(from: hex)
        self.init(
            .sRGB,
            red: components.r,
            green: components.g,
            blue: components.b,
            opacity: components.a
        )
    }

    init(lightHex: String, darkHex: String) {
        let light = Self.rgba(from: lightHex)
        let dark = Self.rgba(from: darkHex)
        self.init(uiColor: UIColor { traitCollection in
            let c = traitCollection.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: c.r, green: c.g, blue: c.b, alpha: c.a)
        })
    }

    private static func rgba(from hex: String) -> (r: Double, g: Double, b: Double, a: Double) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }
        return (Double(r) / 255, Double(g) / 255, Double(b) / 255, Double(a) / 255)
    }

    // MARK: - Adaptive Light / Dark Design Tokens

    // Primary / Brand
    static let dmPrimary = Color(lightHex: "#ff385c", darkHex: "#ff4d6d")
    static let dmPrimaryActive = Color(lightHex: "#e00b41", darkHex: "#ff385c")
    static let dmPrimaryDisabled = Color(lightHex: "#ffd1da", darkHex: "#4a232c")
    static let dmPrimaryError = Color(lightHex: "#c13515", darkHex: "#ff6b4a")

    // Text & Ink
    static let dmInk = Color(lightHex: "#222222", darkHex: "#f5f5f7")
    static let dmBody = Color(lightHex: "#3f3f3f", darkHex: "#c7c7cc")
    static let dmMuted = Color(lightHex: "#6a6a6a", darkHex: "#98989f")
    static let dmMutedSoft = Color(lightHex: "#929292", darkHex: "#6e6e73")

    // Canvas & Surface
    static let dmCanvas = Color(lightHex: "#ffffff", darkHex: "#111214")
    static let dmSurfaceSoft = Color(lightHex: "#f7f7f7", darkHex: "#0b0c0e")
    static let dmSurfaceCard = Color(lightHex: "#ffffff", darkHex: "#181a1f")
    static let dmSurfaceStrong = Color(lightHex: "#f2f2f2", darkHex: "#24272e")
    static let dmToastSurface = Color(lightHex: "#222222", darkHex: "#2a2d35")

    // Borders & Hairlines
    static let dmHairline = Color(lightHex: "#dddddd", darkHex: "#2c3038")
    static let dmHairlineSoft = Color(lightHex: "#ebebeb", darkHex: "#22252c")
    static let dmBorderStrong = Color(lightHex: "#c1c1c1", darkHex: "#3a3f4b")

    // Status & Accent
    static let dmOnline = Color(lightHex: "#27ae60", darkHex: "#32d778")
    static let dmOffline = Color(lightHex: "#929292", darkHex: "#8e8e93")
    static let dmWarning = Color(lightHex: "#f39c12", darkHex: "#ffb340")
    static let dmAccentOrange = Color(lightHex: "#ff793f", darkHex: "#ff8f5c")
    static let dmTemp = Color(lightHex: "#ff793f", darkHex: "#ff8f5c")
    static let dmHumidity = Color(lightHex: "#3498db", darkHex: "#4da6ff")
    static let dmLight = Color(lightHex: "#e5a900", darkHex: "#ffd147")
}
