import SwiftUI

struct AnimatedTreatJarView: View {
    let percent: Int
    var isDispensing: Bool = false
    var width: CGFloat = 64
    var height: CGFloat = 80
    var showBoneDrop: Bool = true

    @State private var wavePhase: Double = 0
    @State private var fallingBoneOffset: CGFloat = 0
    @State private var fallingBoneOpacity: Double = 0

    private var fillHeightRatio: CGFloat {
        max(0.08, min(1.0, CGFloat(percent) / 100.0))
    }

    private var isLow: Bool {
        percent <= 20
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            // MARK: - 1. Glass Container & Liquid/Treat Fill
            VStack(spacing: 0) {
                // Wooden / Metal Lid
                lidView

                // Glass Body
                ZStack(alignment: .bottom) {
                    // Glass Background
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.dmSurfaceStrong.opacity(0.6))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(Color.dmHairline, lineWidth: 1.5)
                        )

                    // Treat Fill Layer with Wave
                    GeometryReader { geo in
                        let fillH = geo.size.height * fillHeightRatio
                        VStack {
                            Spacer()
                            ZStack(alignment: .top) {
                                // Animated Wave Crest
                                WaveShape(phase: wavePhase, amplitude: 3)
                                    .fill(
                                        LinearGradient(
                                            colors: isLow ?
                                                [Color.dmPrimary.opacity(0.9), Color.dmPrimary] :
                                                [Color(hex: "#ff9f43"), Color(hex: "#ee5253")],
                                            startPoint: .top,
                                            endPoint: .bottom
                                        )
                                    )
                                    .frame(height: 8)
                                    .offset(y: -4)

                                // Main Fill Body
                                Rectangle()
                                    .fill(
                                        LinearGradient(
                                            colors: isLow ?
                                                [Color.dmPrimary, Color(hex: "#c13515")] :
                                                [Color(hex: "#ff9f43"), Color(hex: "#ee5253")],
                                            startPoint: .top,
                                            endPoint: .bottom
                                        )
                                    )
                                    .frame(height: fillH)
                                    .overlay(
                                        // Floating Treat Bones Pattern Inside Jar
                                        kibblesPatternView(fillHeight: fillH)
                                    )
                            }
                            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                            .animation(.spring(response: 0.6, dampingFraction: 0.75), value: percent)
                        }
                    }

                    // Glass Reflection Highlight
                    HStack {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(
                                LinearGradient(
                                    colors: [Color.white.opacity(0.6), Color.white.opacity(0.0)],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: 4)
                            .padding(.leading, 4)
                            .padding(.vertical, 6)
                        Spacer()
                    }
                }
                .frame(width: width, height: height)
            }

            // MARK: - 2. Dropping Bone Animation on Dispense
            if showBoneDrop {
                Image(systemName: "bone.fill")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(Color(hex: "#ff9f43"))
                    .shadow(color: Color.black.opacity(0.2), radius: 3, x: 0, y: 2)
                    .offset(y: fallingBoneOffset)
                    .opacity(fallingBoneOpacity)
            }
        }
        .onAppear {
            withAnimation(.linear(duration: 2.5).repeatForever(autoreverses: false)) {
                wavePhase = .pi * 2
            }
        }
        .onChange(of: isDispensing) { _, dispensing in
            if dispensing {
                triggerBoneDropAnimation()
            }
        }
    }

    // MARK: - Lid
    private var lidView: some View {
        VStack(spacing: 1) {
            // Lid Knob
            Capsule()
                .fill(Color(hex: "#b33939"))
                .frame(width: width * 0.35, height: 4)

            // Lid Cap
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(hex: "#d1ccc0"), Color(hex: "#84817a")],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: width * 0.85, height: 6)
        }
    }

    // MARK: - Kibble/Bone Icons Inside Jar
    private func kibblesPatternView(fillHeight: CGFloat) -> some View {
        VStack(spacing: 6) {
            Spacer()
            if fillHeight > 25 {
                HStack(spacing: 6) {
                    Image(systemName: "bone.fill")
                        .font(.system(size: 8))
                        .foregroundColor(.white.opacity(0.75))
                        .rotationEffect(.degrees(15))
                    Image(systemName: "pawprint.fill")
                        .font(.system(size: 7))
                        .foregroundColor(.white.opacity(0.6))
                }
            }
            if fillHeight > 45 {
                HStack(spacing: 8) {
                    Image(systemName: "pawprint.fill")
                        .font(.system(size: 8))
                        .foregroundColor(.white.opacity(0.6))
                    Image(systemName: "bone.fill")
                        .font(.system(size: 9))
                        .foregroundColor(.white.opacity(0.85))
                        .rotationEffect(.degrees(-20))
                }
            }
            Spacer().frame(height: 6)
        }
    }

    // MARK: - Drop Bone Animation
    private func triggerBoneDropAnimation() {
        fallingBoneOffset = -10
        fallingBoneOpacity = 1.0

        withAnimation(.interpolatingSpring(stiffness: 140, damping: 10)) {
            fallingBoneOffset = height + 18
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            withAnimation(.easeOut(duration: 0.3)) {
                fallingBoneOpacity = 0.0
            }
        }
    }
}

// MARK: - Wave Shape for Fluid Top Surface
struct WaveShape: Shape {
    var phase: Double
    var amplitude: CGFloat = 3

    var animatableData: Double {
        get { phase }
        set { phase = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let midY = rect.height / 2
        let width = rect.width

        path.move(to: CGPoint(x: 0, y: midY))

        for x in stride(from: 0, through: width, by: 2) {
            let relativeX = x / width
            let sine = sin(relativeX * .pi * 2 + phase)
            let y = midY + CGFloat(sine) * amplitude
            path.addLine(to: CGPoint(x: x, y: y))
        }

        path.addLine(to: CGPoint(x: width, y: rect.height))
        path.addLine(to: CGPoint(x: 0, y: rect.height))
        path.closeSubpath()

        return path
    }
}
