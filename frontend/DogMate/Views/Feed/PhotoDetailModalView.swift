import SwiftUI

struct PhotoDetailModalView: View {
    let event: BarkEvent
    let onDismiss: () -> Void

    @State private var currentScale: CGFloat = 1.0
    @State private var lastScale: CGFloat = 1.0
    @State private var currentOffset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            // MARK: - Pinch-to-Zoom & Pan Image
            if let photoUrl = APIClient.shared.fullPhotoURL(from: event.imageUrl) {
                AsyncImage(url: photoUrl) { phase in
                    switch phase {
                    case .empty:
                        ProgressView().tint(.white)
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFit()
                            .scaleEffect(currentScale)
                            .offset(currentOffset)
                            .gesture(
                                SimultaneousGesture(
                                    MagnificationGesture()
                                        .onChanged { value in
                                            currentScale = min(4.0, max(0.8, lastScale * value))
                                        }
                                        .onEnded { _ in
                                            withAnimation(.spring()) {
                                                if currentScale <= 1.0 {
                                                    currentScale = 1.0
                                                    lastScale = 1.0
                                                    currentOffset = .zero
                                                    lastOffset = .zero
                                                } else {
                                                    lastScale = currentScale
                                                }
                                            }
                                        },
                                    DragGesture()
                                        .onChanged { value in
                                            guard currentScale > 1.0 else { return }
                                            currentOffset = CGSize(
                                                width: lastOffset.width + value.translation.width,
                                                height: lastOffset.height + value.translation.height
                                            )
                                        }
                                        .onEnded { _ in
                                            lastOffset = currentOffset
                                        }
                                )
                            )
                            .onTapGesture(count: 2) {
                                withAnimation(.spring()) {
                                    if currentScale > 1.0 {
                                        currentScale = 1.0
                                        lastScale = 1.0
                                        currentOffset = .zero
                                        lastOffset = .zero
                                    } else {
                                        currentScale = 2.0
                                        lastScale = 2.0
                                    }
                                }
                            }
                    case .failure:
                        VStack(spacing: 8) {
                            Image(systemName: "photo")
                                .font(.system(size: 40))
                                .foregroundColor(.white.opacity(0.4))
                            Text("사진을 불러올 수 없습니다.")
                                .font(DMFont.caption)
                                .foregroundColor(.white.opacity(0.6))
                        }
                    @unknown default:
                        EmptyView()
                    }
                }
            }

            // MARK: - Overlay Controls
            VStack {
                // Top Bar
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(event.eventTitle)
                            .font(DMFont.titleMD)
                            .foregroundColor(.white)
                        Text("\(event.eventDetail) · \(formattedTimestamp(from: event.timestamp))")
                            .font(DMFont.caption)
                            .foregroundColor(.white.opacity(0.8))
                    }

                    Spacer()

                    Button {
                        onDismiss()
                    } label: {
                        Circle()
                            .fill(Color.white.opacity(0.2))
                            .frame(width: 36, height: 36)
                            .overlay(
                                Image(systemName: "xmark")
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundColor(.white)
                            )
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)

                Spacer()

                // Bottom Info Pill
                HStack {
                    Image(systemName: "sparkles")
                        .foregroundColor(Color.dmPrimary)
                    Text("AI 판정 신뢰도: \(Int(event.confidence * 100))%")
                        .font(DMFont.caption)
                        .foregroundColor(.white)
                    Spacer()
                    Text("두 번 탭·드래그로 확대/이동")
                        .font(DMFont.micro)
                        .foregroundColor(.white.opacity(0.6))
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(.ultraThinMaterial)
                .clipShape(Capsule())
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
        }
        .preferredColorScheme(.dark)
    }

    private func formattedTimestamp(from isoString: String) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        guard let date = formatter.date(from: isoString) ?? ISO8601DateFormatter().date(from: isoString) else {
            return "방금 전"
        }
        let df = DateFormatter()
        df.dateFormat = "M/d HH:mm:ss"
        return df.string(from: date)
    }
}
