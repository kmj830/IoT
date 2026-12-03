import SwiftUI

struct AudioWaveformView: View {
    let power: Float // 0.0 to 1.0
    let isRecording: Bool

    // 5 vertical animated wave bars
    private let barCount = 7

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<barCount, id: \.self) { index in
                let factor = barHeightFactor(for: index)
                let height: CGFloat = isRecording ? max(8, CGFloat(power) * 54 * factor) : 8
                
                Capsule()
                    .fill(isRecording ? Color.dmPrimary : Color.dmHairline)
                    .frame(width: 4, height: height)
                    .animation(.easeInOut(duration: 0.08), value: height)
            }
        }
        .frame(height: 60)
    }

    private func barHeightFactor(for index: Int) -> CGFloat {
        // Bell-curve shape for natural sound wave
        switch index {
        case 0, 6: return 0.4
        case 1, 5: return 0.7
        case 2, 4: return 0.9
        case 3: return 1.2
        default: return 0.5
        }
    }
}
