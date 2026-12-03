import SwiftUI

struct ContentView: View {
    @StateObject private var viewModel = DogMateViewModel()

    var body: some View {
        ZStack(alignment: .top) {
            TabView(selection: $viewModel.selectedTab) {
                HomeDashboardView(viewModel: viewModel)
                    .tabItem {
                        Label("홈", systemImage: "house.fill")
                    }
                    .tag(0)

                PushToTalkView(viewModel: viewModel)
                    .tabItem {
                        Label("원격소통", systemImage: "waveform")
                    }
                    .tag(1)

                SeparationAnxietyFeedView(viewModel: viewModel)
                    .tabItem {
                        Label("이상행동", systemImage: "photo.stack.fill")
                    }
                    .badge(viewModel.unreadEventCount)
                    .tag(2)

                EnvironmentTrendView(viewModel: viewModel)
                    .tabItem {
                        Label("환경통계", systemImage: "chart.xyaxis.line")
                    }
                    .tag(3)
            }
            .tint(Color.dmPrimary) // Rausch brand voltage CTA
            .onChange(of: viewModel.selectedTab) { _, newTab in
                if newTab == 2 {
                    viewModel.markEventsAsSeen()
                }
            }
            .fullScreenCover(item: $viewModel.selectedPhotoEvent) { event in
                PhotoDetailModalView(event: event) {
                    viewModel.selectedPhotoEvent = nil
                }
            }

            // MARK: - Global Toast Banner
            if let toast = viewModel.toastMessage {
                HStack(spacing: 8) {
                    Text(toast)
                        .font(DMFont.bodyMD)
                        .foregroundColor(.white)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
                .background(Color.dmToastSurface.opacity(0.95))
                .clipShape(Capsule())
                .overlay(
                    Capsule()
                        .stroke(Color.dmHairline.opacity(0.35), lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(0.18), radius: 10, x: 0, y: 4)
                .padding(.top, 8)
                .transition(.move(edge: .top).combined(with: .opacity))
                .zIndex(99)
            }
        }
    }
}
