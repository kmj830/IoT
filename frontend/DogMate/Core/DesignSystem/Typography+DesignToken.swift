import SwiftUI

struct DMFont {
    // DESIGN.md specifies 400~600 restrained weights instead of heavy 700+ enterprise styles
    static let displayXL = Font.system(size: 28, weight: .semibold, design: .default)
    static let displayLG = Font.system(size: 22, weight: .medium, design: .default)
    static let displaySM = Font.system(size: 20, weight: .semibold, design: .default)
    static let titleLG = Font.system(size: 18, weight: .semibold, design: .default)
    static let titleMD = Font.system(size: 16, weight: .semibold, design: .default)
    static let bodyLG = Font.system(size: 15, weight: .regular, design: .default)
    static let bodyMD = Font.system(size: 14, weight: .regular, design: .default)
    static let caption = Font.system(size: 12, weight: .medium, design: .default)
    static let micro = Font.system(size: 11, weight: .medium, design: .default)
}
