import SwiftUI

struct DMCardModifier: ViewModifier {
    var padding: CGFloat = 16
    
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(Color.dmSurfaceCard)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.dmHairline, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.04), radius: 6, x: 0, y: 2)
    }
}

struct DMPrimaryButtonStyle: ButtonStyle {
    var isEnabled: Bool = true
    
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(DMFont.titleMD)
            .foregroundColor(.white.opacity(isEnabled ? 1.0 : 0.78))
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background(
                Capsule()
                    .fill(
                        !isEnabled ? Color.dmPrimaryDisabled :
                        configuration.isPressed ? Color.dmPrimaryActive : Color.dmPrimary
                    )
            )
            .scaleEffect(configuration.isPressed && isEnabled ? 0.98 : 1.0)
            .animation(.easeInOut(duration: 0.15), value: configuration.isPressed)
    }
}

struct DMSecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(DMFont.titleMD)
            .foregroundColor(Color.dmInk)
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .background(
                Capsule()
                    .fill(configuration.isPressed ? Color.dmSurfaceStrong : Color.dmSurfaceCard)
            )
            .overlay(
                Capsule()
                    .stroke(Color.dmHairline, lineWidth: 1)
            )
            .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
            .animation(.easeInOut(duration: 0.15), value: configuration.isPressed)
    }
}

extension View {
    func dmCard(padding: CGFloat = 16) -> some View {
        self.modifier(DMCardModifier(padding: padding))
    }
}
