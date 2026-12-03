import SwiftUI

struct TreatGaugeCardView: View {
    let percent: Int
    var isLoaded: Bool = true
    var isDispensing: Bool = false
    var onTap: (() -> Void)? = nil

    private var isLow: Bool {
        isLoaded && percent <= 20
    }

    var body: some View {
        Button {
            HapticManager.shared.selection()
            onTap?()
        } label: {
            HStack(spacing: 16) {
                // MARK: - Animated Treat Jar Container
                AnimatedTreatJarView(
                    percent: isLoaded ? percent : 0,
                    isDispensing: isDispensing,
                    width: 54,
                    height: 68,
                    showBoneDrop: true
                )

                // MARK: - Info Text & Percent
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text("간식통 잔여량")
                            .font(DMFont.titleMD)
                            .foregroundColor(Color.dmInk)

                        if isLow {
                            Text("보충 필요")
                                .font(DMFont.micro)
                                .foregroundColor(Color.dmPrimary)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.dmPrimary.opacity(0.1))
                                .clipShape(Capsule())
                        }
                    }

                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(isLoaded ? "\(percent)" : "--")
                            .font(DMFont.displayLG)
                            .fontWeight(.bold)
                            .foregroundColor(isLow ? Color.dmPrimary : Color.dmInk)
                            .contentTransition(.numericText())

                        Text("%")
                            .font(DMFont.titleMD)
                            .foregroundColor(Color.dmMuted)

                        Text("•")
                            .font(DMFont.caption)
                            .foregroundColor(Color.dmMutedSoft)

                        Text(!isLoaded ? "측정 대기 중" : isLow ? "간식 보충 권장" : "정량 보관 중")
                            .font(DMFont.caption)
                            .foregroundColor(isLow ? Color.dmPrimary : Color.dmBody)
                    }

                    Text(!isLoaded ? "센서 데이터를 불러오고 있습니다..." : isLow ? "간식이 얼마 남지 않았습니다. 통을 채워주세요." : "서보모터로 1회 정량 자동 투출 대기 중")
                        .font(DMFont.micro)
                        .foregroundColor(Color.dmMuted)
                        .lineLimit(1)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Color.dmMutedSoft)
            }
            .dmCard()
        }
        .buttonStyle(.plain)
    }
}
