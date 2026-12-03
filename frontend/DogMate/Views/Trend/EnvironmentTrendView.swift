import SwiftUI

struct EnvironmentTrendView: View {
    @ObservedObject var viewModel: DogMateViewModel
    @State private var chartTab: Int = 0

    // Computed summary statistics
    private var maxTemp: Double {
        viewModel.telemetryHistory.map(\.temperature).max() ?? (viewModel.telemetry?.temperature ?? 24.5)
    }

    private var minTemp: Double {
        viewModel.telemetryHistory.map(\.temperature).min() ?? (viewModel.telemetry?.temperature ?? 24.5)
    }

    private var avgHumidity: Double {
        let values = viewModel.telemetryHistory.map(\.humidity)
        guard !values.isEmpty else { return viewModel.telemetry?.humidity ?? 53.0 }
        return values.reduce(0, +) / Double(values.count)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    // MARK: - 1. Chart Segmented Tab
                    Picker("차트 선택", selection: $chartTab) {
                        Text("🌡️ 온·습도 추이").tag(0)
                        Text("☀️ 조도 및 🍖 간식").tag(1)
                    }
                    .pickerStyle(.segmented)
                    .padding(.top, 8)

                    // MARK: - 2. Time-series Chart
                    TelemetryChartView(history: viewModel.telemetryHistory, chartTab: chartTab)

                    // MARK: - 3. Summary Insight Cards Grid
                    VStack(alignment: .leading, spacing: 12) {
                        Text("실내 환경 인사이트")
                            .font(DMFont.titleMD)
                            .foregroundColor(Color.dmInk)
                            .padding(.horizontal, 4)

                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 14) {
                            insightCard(
                                title: "최고 / 최저 온도",
                                value: String(format: "%.1f° / %.1f°", maxTemp, minTemp),
                                subtext: "일교차 \(String(format: "%.1f°", maxTemp - minTemp))",
                                icon: "thermometer.sun.fill",
                                color: Color.dmTemp
                            )

                            insightCard(
                                title: "평균 습도",
                                value: String(format: "%.0f%%", avgHumidity),
                                subtext: "권장 40~60%",
                                icon: "humidity.fill",
                                color: Color.dmHumidity
                            )

                            insightCard(
                                title: "오늘 이상행동",
                                value: "\(viewModel.events.count)회 감지",
                                subtext: "짖음 및 현관문 서성임",
                                icon: "bell.badge.fill",
                                color: Color.dmPrimary
                            )

                            insightCard(
                                title: "현재 간식 잔여",
                                value: viewModel.hasTelemetry ? "\(viewModel.treatPercent)%" : "--%",
                                subtext: !viewModel.hasTelemetry ? "수신 대기 중" : viewModel.treatPercent < 20 ? "보충 필요" : "충분함",
                                icon: "gift.fill",
                                color: Color.dmAccentOrange
                            )
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 28)
            }
            .background(Color.dmSurfaceSoft.ignoresSafeArea())
            .navigationTitle("실시간 환경 통계")
            .navigationBarTitleDisplayMode(.inline)
            .refreshable {
                await viewModel.refreshHistory()
            }
        }
    }

    private func insightCard(title: String, value: String, subtext: String, icon: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Circle()
                    .fill(color.opacity(0.12))
                    .frame(width: 32, height: 32)
                    .overlay(
                        Image(systemName: icon)
                            .font(.system(size: 14))
                            .foregroundColor(color)
                    )
                Spacer()
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(value)
                    .font(DMFont.titleMD)
                    .foregroundColor(Color.dmInk)
                Text(title)
                    .font(DMFont.caption)
                    .foregroundColor(Color.dmMuted)
                Text(subtext)
                    .font(DMFont.micro)
                    .foregroundColor(Color.dmBody)
            }
        }
        .dmCard(padding: 12)
    }
}
