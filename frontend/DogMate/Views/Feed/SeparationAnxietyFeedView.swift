import SwiftUI

struct SeparationAnxietyFeedView: View {
    @ObservedObject var viewModel: DogMateViewModel
    @State private var filterType: FilterType = .all

    enum FilterType: String, CaseIterable {
        case all = "전체"
        case bark = "짖음 경보"
        case pacing = "현관문 서성임"
    }

    private var filteredEvents: [BarkEvent] {
        switch filterType {
        case .all:
            return viewModel.events
        case .bark:
            return viewModel.events.filter { !$0.isPacingEvent }
        case .pacing:
            return viewModel.events.filter { $0.isPacingEvent }
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    // MARK: - Filter Pills
                    filterPillsSection

                    // MARK: - Event List
                    if filteredEvents.isEmpty {
                        emptyStateSection
                    } else {
                        LazyVStack(spacing: 14) {
                            ForEach(filteredEvents) { event in
                                EventRowView(event: event) {
                                    viewModel.selectedPhotoEvent = event
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
            .background(Color.dmSurfaceSoft.ignoresSafeArea())
            .navigationTitle("이상행동 피드")
            .navigationBarTitleDisplayMode(.inline)
            .refreshable {
                await viewModel.refreshEvents()
            }
        }
    }

    private func count(for type: FilterType) -> Int {
        switch type {
        case .all: return viewModel.events.count
        case .bark: return viewModel.events.filter { !$0.isPacingEvent }.count
        case .pacing: return viewModel.events.filter { $0.isPacingEvent }.count
        }
    }

    // MARK: - Filter Pills
    private var filterPillsSection: some View {
        HStack(spacing: 8) {
            ForEach(FilterType.allCases, id: \.self) { type in
                Button {
                    HapticManager.shared.selection()
                    filterType = type
                } label: {
                    Text("\(type.rawValue) \(count(for: type))")
                        .font(DMFont.caption)
                        .foregroundColor(filterType == type ? .white : Color.dmInk)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(
                            Capsule()
                                .fill(filterType == type ? Color.dmPrimary : Color.dmSurfaceCard)
                        )
                        .overlay(
                            Capsule()
                                .stroke(filterType == type ? Color.clear : Color.dmHairline, lineWidth: 1)
                        )
                }
            }
            Spacer()
        }
    }

    // MARK: - Empty State
    private var emptyStateSection: some View {
        VStack(spacing: 12) {
            Image(systemName: "checkmark.shield.fill")
                .font(.system(size: 44))
                .foregroundColor(Color.dmOnline)
                .padding(.top, 40)

            Text("감지된 이상행동이 없습니다.")
                .font(DMFont.titleMD)
                .foregroundColor(Color.dmInk)

            Text("반려견이 편안하게 휴식하고 있습니다.")
                .font(DMFont.caption)
                .foregroundColor(Color.dmMuted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }
}
