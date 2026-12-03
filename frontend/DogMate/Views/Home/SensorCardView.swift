import SwiftUI

struct SensorCardView: View {
    let title: String
    let iconName: String
    let iconColor: Color
    let valueText: String
    let statusText: String
    let isWarning: Bool
    var onTap: (() -> Void)? = nil

    var body: some View {
        Button {
            HapticManager.shared.selection()
            onTap?()
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    ZStack {
                        Circle()
                            .fill(iconColor.opacity(0.12))
                            .frame(width: 36, height: 36)
                        Image(systemName: iconName)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(iconColor)
                    }
                    Spacer()
                    if isWarning {
                        Text("주의")
                            .font(DMFont.micro)
                            .foregroundColor(Color.dmPrimary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.dmPrimary.opacity(0.1))
                            .clipShape(Capsule())
                    } else {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(Color.dmMutedSoft)
                    }
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(valueText)
                        .font(DMFont.displaySM)
                        .foregroundColor(Color.dmInk)
                    Text(title)
                        .font(DMFont.caption)
                        .foregroundColor(Color.dmMuted)
                }

                HStack {
                    Text(statusText)
                        .font(DMFont.micro)
                        .foregroundColor(isWarning ? Color.dmPrimary : Color.dmBody)
                        .lineLimit(1)
                    Spacer()
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .dmCard(padding: 14)
        }
        .buttonStyle(.plain)
    }
}
