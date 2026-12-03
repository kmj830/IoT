import SwiftUI

struct HomeDashboardView: View {
    @ObservedObject var viewModel: DogMateViewModel
    @State private var selectedMetric: SensorMetricType? = nil

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    // MARK: - 1. Device Header
                    headerSection

                    // MARK: - 2. Recent Alert Quick Banner
                    if viewModel.hasRecentAlert, let event = viewModel.deviceStatus?.latestBarkEvent {
                        recentAlertBanner(event: event)
                    }

                    // MARK: - 3. Sensor Cards Grid (Interactive)
                    sensorGridSection

                    // MARK: - 4. Treat Gauge Card (Interactive)
                    TreatGaugeCardView(
                        percent: viewModel.treatPercent,
                        isLoaded: viewModel.hasTelemetry,
                        isDispensing: viewModel.isDispensing
                    ) {
                        selectedMetric = .treat
                    }

                    // MARK: - 5. Primary Action: Dispense Treat
                    dispenseActionSection

                    // MARK: - 6. Secondary Action: Push to Talk Shortcut
                    Button {
                        HapticManager.shared.selection()
                        viewModel.selectedTab = 1
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "waveform")
                                .font(.system(size: 16, weight: .semibold))
                            Text("원격 목소리 들려주기 (Push-to-Talk)")
                        }
                    }
                    .buttonStyle(DMSecondaryButtonStyle())
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
            .background(Color.dmSurfaceSoft.ignoresSafeArea())
            .navigationTitle("멍메이트")
            .navigationBarTitleDisplayMode(.inline)
            .refreshable {
                await viewModel.loadInitialData()
            }
            // MARK: - Detail Sheet on Sensor Tap
            .sheet(item: $selectedMetric) { metric in
                SensorDetailSheetView(metric: metric, viewModel: viewModel)
            }
        }
    }

    // MARK: - Header
    private var headerSection: some View {
        Button {
            HapticManager.shared.selection()
            selectedMetric = .connection
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(Color.dmPrimary.opacity(0.12))
                        .frame(width: 48, height: 48)
                    Image(systemName: "pawprint.fill")
                        .font(.system(size: 22))
                        .foregroundColor(Color.dmPrimary)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(viewModel.deviceStatus?.name ?? "우리집 멍메이트 키트")
                        .font(DMFont.titleLG)
                        .foregroundColor(Color.dmInk)

                    HStack(spacing: 6) {
                        Circle()
                            .fill(viewModel.isOnline ? Color.dmOnline : Color.dmOffline)
                            .frame(width: 8, height: 8)
                        Text(viewModel.isOnline ? "온라인" : "오프라인")
                            .font(DMFont.caption)
                            .foregroundColor(viewModel.isOnline ? Color.dmOnline : Color.dmOffline)
                        Text("•")
                            .font(DMFont.caption)
                            .foregroundColor(Color.dmMutedSoft)
                        Text(viewModel.lastHeartbeatText)
                            .font(DMFont.caption)
                            .foregroundColor(Color.dmMuted)
                    }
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

    // MARK: - Recent Alert Banner
    private func recentAlertBanner(event: BarkEvent) -> some View {
        HStack(spacing: 12) {
            Button {
                HapticManager.shared.selection()
                viewModel.selectedPhotoEvent = event
            } label: {
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill((event.isPacingEvent ? Color.dmWarning : Color.dmPrimary).opacity(0.15))
                            .frame(width: 36, height: 36)
                        Image(systemName: event.isPacingEvent ? "door.left.hand.open" : "bell.badge.fill")
                            .font(.system(size: 16))
                            .foregroundColor(event.isPacingEvent ? Color.dmWarning : Color.dmPrimary)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(event.eventTitle) · \(relativeAlertTime(from: event.timestamp))")
                            .font(DMFont.titleMD)
                            .foregroundColor(Color.dmInk)
                            .lineLimit(1)
                        Text("\(event.eventDetail) • 탭하여 현장 사진 확인")
                            .font(DMFont.caption)
                            .foregroundColor(Color.dmBody)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 4)
                }
            }
            .buttonStyle(.plain)

            Button {
                HapticManager.shared.selection()
                withAnimation(.easeOut(duration: 0.2)) {
                    viewModel.dismissRecentAlert()
                }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(Color.dmMuted)
                    .frame(width: 28, height: 28)
                    .background(Color.dmSurfaceCard.opacity(0.85))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("알림 닫기")
        }
        .padding(14)
        .background((event.isPacingEvent ? Color.dmWarning : Color.dmPrimary).opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke((event.isPacingEvent ? Color.dmWarning : Color.dmPrimary).opacity(0.22), lineWidth: 1)
        )
    }

    private func relativeAlertTime(from isoString: String) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        guard let date = formatter.date(from: isoString) ?? ISO8601DateFormatter().date(from: isoString) else {
            return "최근"
        }
        let seconds = Int(Date().timeIntervalSince(date))
        if seconds < 60 { return "방금 전" }
        if seconds < 3600 { return "\(seconds / 60)분 전" }
        return "\(seconds / 3600)시간 전"
    }

    // MARK: - Sensor Grid
    private var sensorGridSection: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 14) {
            let tel = viewModel.telemetry
            let tempText = tel.map { String(format: "%.1f°C", $0.temperature) } ?? "--°C"
            let tempStatus = tel.map {
                $0.temperature > 28 ? "온도 높음" : $0.temperature < 18 ? "온도 낮음" : "쾌적함 (18~28°C)"
            } ?? "수신 대기 중"
            let tempWarn = tel.map { $0.temperature > 28 || $0.temperature < 18 } ?? false

            let humText = tel.map { String(format: "%.0f%%", $0.humidity) } ?? "--%"
            let humStatus = tel.map {
                $0.humidity > 70 ? "습함" : $0.humidity < 35 ? "건조함" : "적정 습도 유지"
            } ?? "수신 대기 중"
            let humWarn = tel.map { $0.humidity > 70 || $0.humidity < 35 } ?? false

            let lightText = tel.map { "\($0.lightLevel) Lux" } ?? "-- Lux"
            let lightStatus = tel.map {
                $0.lightLevel < 150 ? "어두움 (야간 모드)" : "밝음 (주간)"
            } ?? "수신 대기 중"

            SensorCardView(
                title: "실내 온도",
                iconName: "thermometer.medium",
                iconColor: Color.dmTemp,
                valueText: tempText,
                statusText: tempStatus,
                isWarning: tempWarn,
                onTap: {
                    selectedMetric = .temperature
                }
            )

            SensorCardView(
                title: "실내 습도",
                iconName: "humidity.fill",
                iconColor: Color.dmHumidity,
                valueText: humText,
                statusText: humStatus,
                isWarning: humWarn,
                onTap: {
                    selectedMetric = .humidity
                }
            )

            SensorCardView(
                title: "실내 조도",
                iconName: "sun.max.fill",
                iconColor: Color.dmLight,
                valueText: lightText,
                statusText: lightStatus,
                isWarning: false,
                onTap: {
                    selectedMetric = .light
                }
            )

            SensorCardView(
                title: "키트 연결",
                iconName: "antenna.radiowaves.left.and.right",
                iconColor: viewModel.isOnline ? Color.dmOnline : Color.dmOffline,
                valueText: viewModel.isOnline ? "정상 연결" : "신호 미수신",
                statusText: "라즈베리파이 3B",
                isWarning: !viewModel.isOnline,
                onTap: {
                    selectedMetric = .connection
                }
            )
        }
    }

    // MARK: - Dispense Action Section
    private var dispenseActionSection: some View {
        Button {
            Task {
                await viewModel.dispenseTreat(amount: 1)
            }
        } label: {
            HStack(spacing: 10) {
                if viewModel.isDispensing {
                    ProgressView()
                        .tint(.white)
                } else {
                    Image(systemName: "gift.fill")
                        .font(.system(size: 18))
                }

                if viewModel.isCooldown {
                    Text("간식 투출 중 (\(viewModel.cooldownSeconds)초)...")
                } else {
                    Text("🍖 간식 1개 원격 주기")
                }
            }
        }
        .buttonStyle(DMPrimaryButtonStyle(isEnabled: !viewModel.isCooldown && viewModel.isOnline))
        .disabled(viewModel.isCooldown || !viewModel.isOnline)
    }
}
