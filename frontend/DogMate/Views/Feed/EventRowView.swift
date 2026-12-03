import SwiftUI

struct EventRowView: View {
    let event: BarkEvent
    let onSelectPhoto: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header Row: Icon + Title + Time + Confidence
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(event.isPacingEvent ? Color.dmWarning.opacity(0.12) : Color.dmPrimary.opacity(0.12))
                        .frame(width: 36, height: 36)
                    Image(systemName: event.isPacingEvent ? "door.left.hand.open" : "waveform.badge.exclamationmark")
                        .font(.system(size: 16))
                        .foregroundColor(event.isPacingEvent ? Color.dmWarning : Color.dmPrimary)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(event.eventTitle)
                        .font(DMFont.titleMD)
                        .foregroundColor(Color.dmInk)
                    Text(event.eventDetail)
                        .font(DMFont.caption)
                        .foregroundColor(Color.dmMuted)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 4) {
                    Text(formatRelativeTime(from: event.timestamp))
                        .font(DMFont.micro)
                        .foregroundColor(Color.dmMuted)

                    let badgeColor = event.isPacingEvent ? Color.dmWarning : Color.dmPrimary
                    Text("AI \(Int(event.confidence * 100))%")
                        .font(DMFont.micro)
                        .foregroundColor(badgeColor)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(badgeColor.opacity(0.1))
                        .clipShape(Capsule())
                }
            }

            // Thumbnail Image
            if let photoUrl = APIClient.shared.fullPhotoURL(from: event.imageUrl) {
                Button {
                    HapticManager.shared.selection()
                    onSelectPhoto()
                } label: {
                    ZStack(alignment: .bottomTrailing) {
                        AsyncImage(url: photoUrl) { phase in
                            switch phase {
                            case .empty:
                                Rectangle()
                                    .fill(Color.dmSurfaceStrong)
                                    .overlay(ProgressView())
                            case .success(let image):
                                image
                                    .resizable()
                                    .scaledToFill()
                            case .failure:
                                Rectangle()
                                    .fill(Color.dmSurfaceStrong)
                                    .overlay(
                                        Image(systemName: "photo")
                                            .foregroundColor(Color.dmMutedSoft)
                                    )
                            @unknown default:
                                EmptyView()
                            }
                        }
                        .frame(height: 180)
                        .clipped()
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                        // Zoom Hint Badge
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.up.left.and.arrow.down.right")
                                .font(.system(size: 10, weight: .semibold))
                            Text("확대 보기")
                                .font(DMFont.micro)
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.black.opacity(0.6))
                        .clipShape(Capsule())
                        .padding(8)
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .dmCard(padding: 14)
    }

    private func formatRelativeTime(from isoString: String) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        guard let date = formatter.date(from: isoString) ?? ISO8601DateFormatter().date(from: isoString) else {
            return "최근"
        }

        let seconds = Int(Date().timeIntervalSince(date))
        if seconds < 60 {
            return "방금 전"
        } else if seconds < 3600 {
            return "\(seconds / 60)분 전"
        } else if seconds < 86400 {
            return "\(seconds / 3600)시간 전"
        } else {
            let df = DateFormatter()
            df.dateFormat = "M/d HH:mm"
            return df.string(from: date)
        }
    }
}
