import SwiftUI
import Charts

enum SensorMetricType: String, Identifiable, CaseIterable {
    case temperature = "temperature"
    case humidity = "humidity"
    case light = "light"
    case treat = "treat"
    case connection = "connection"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .temperature: return "실내 온도 분석"
        case .humidity: return "실내 습도 분석"
        case .light: return "실내 조도 분석"
        case .treat: return "간식 잔여량 & 급여 내역"
        case .connection: return "키트 하드웨어 상태"
        }
    }

    var iconName: String {
        switch self {
        case .temperature: return "thermometer.medium"
        case .humidity: return "humidity.fill"
        case .light: return "sun.max.fill"
        case .treat: return "gift.fill"
        case .connection: return "antenna.radiowaves.left.and.right"
        }
    }

    var themeColor: Color {
        switch self {
        case .temperature: return Color.dmTemp
        case .humidity: return Color.dmHumidity
        case .light: return Color.dmLight
        case .treat: return Color.dmPrimary
        case .connection: return Color.dmOnline
        }
    }
}

struct SensorDetailSheetView: View {
    let metric: SensorMetricType
    @ObservedObject var viewModel: DogMateViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    // MARK: - 1. Top Value Hero Card
                    heroCardSection

                    // Quick Treat Test Action if in Treat Mode
                    if metric == .treat {
                        Button {
                            Task {
                                await viewModel.dispenseTreat(amount: 1)
                            }
                        } label: {
                            HStack(spacing: 8) {
                                if viewModel.isDispensing {
                                    ProgressView().tint(.white)
                                } else {
                                    Image(systemName: "gift.fill")
                                }
                                Text(viewModel.isCooldown ? "간식 투출 중 (\(viewModel.cooldownSeconds)초)..." : "🍖 간식 1개 원격 주기")
                            }
                        }
                        .buttonStyle(DMPrimaryButtonStyle(isEnabled: !viewModel.isCooldown && viewModel.isOnline))
                        .disabled(viewModel.isCooldown || !viewModel.isOnline)
                    }

                    // MARK: - 2. Focused Chart or Connection Checklist Section
                    if metric == .connection {
                        connectionChecklistSection
                    } else {
                        chartSection
                    }

                    // MARK: - 3. Dog Care Veterinary Insight
                    dogCareInsightSection

                    // MARK: - 4. Stats Summary Grid
                    statsGridSection

                    // MARK: - 5. Navigate to Full Trend Tab
                    Button {
                        HapticManager.shared.selection()
                        dismiss()
                        viewModel.selectedTab = 3 // Switch to Trend tab
                    } label: {
                        HStack(spacing: 6) {
                            Text("실시간 전체 통계 보러가기")
                            Image(systemName: "arrow.right")
                        }
                    }
                    .buttonStyle(DMSecondaryButtonStyle())
                    .padding(.top, 4)
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 32)
            }
            .background(Color.dmSurfaceSoft.ignoresSafeArea())
            .navigationTitle(metric.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("닫기") {
                        dismiss()
                    }
                    .font(DMFont.titleMD)
                    .foregroundColor(Color.dmPrimary)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    // MARK: - Hero Card
    private var heroCardSection: some View {
        HStack(spacing: 16) {
            if metric == .treat {
                AnimatedTreatJarView(
                    percent: viewModel.treatPercent,
                    isDispensing: viewModel.isDispensing,
                    width: 66,
                    height: 84,
                    showBoneDrop: true
                )
            } else {
                ZStack {
                    Circle()
                        .fill(metric.themeColor.opacity(0.14))
                        .frame(width: 56, height: 56)
                    Image(systemName: metric.iconName)
                        .font(.system(size: 26, weight: .semibold))
                        .foregroundColor(metric.themeColor)
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(currentValueString)
                    .font(DMFont.displayXL)
                    .foregroundColor(Color.dmInk)

                HStack(spacing: 6) {
                    Circle()
                        .fill(metric.themeColor)
                        .frame(width: 8, height: 8)
                    Text(statusMessageString)
                        .font(DMFont.caption)
                        .foregroundColor(Color.dmBody)
                }
            }

            Spacer()
        }
        .dmCard()
    }

    // MARK: - Focused Chart
    private var chartSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("실시간 변화 추이")
                    .font(DMFont.titleMD)
                    .foregroundColor(Color.dmInk)
                Spacer()
                Text("최근 측정 이력")
                    .font(DMFont.caption)
                    .foregroundColor(Color.dmMuted)
            }

            if viewModel.telemetryHistory.isEmpty {
                VStack(spacing: 8) {
                    ProgressView()
                    Text("시계열 데이터 로딩 중...")
                        .font(DMFont.caption)
                        .foregroundColor(Color.dmMuted)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 180)
            } else {
                Chart {
                    ForEach(viewModel.telemetryHistory) { point in
                        switch metric {
                        case .temperature:
                            LineMark(
                                x: .value("시각", point.date),
                                y: .value("온도", point.temperature)
                            )
                            .foregroundStyle(metric.themeColor)
                            .lineStyle(StrokeStyle(lineWidth: 2.5))

                            PointMark(
                                x: .value("시각", point.date),
                                y: .value("온도", point.temperature)
                            )
                            .foregroundStyle(metric.themeColor)
                            .symbolSize(22)

                        case .humidity:
                            LineMark(
                                x: .value("시각", point.date),
                                y: .value("습도", point.humidity)
                            )
                            .foregroundStyle(metric.themeColor)
                            .lineStyle(StrokeStyle(lineWidth: 2.5))

                            PointMark(
                                x: .value("시각", point.date),
                                y: .value("습도", point.humidity)
                            )
                            .foregroundStyle(metric.themeColor)
                            .symbolSize(22)

                        case .light:
                            AreaMark(
                                x: .value("시각", point.date),
                                y: .value("조도", point.lightLevel)
                            )
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [metric.themeColor.opacity(0.35), metric.themeColor.opacity(0.05)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )

                            LineMark(
                                x: .value("시각", point.date),
                                y: .value("조도", point.lightLevel)
                            )
                            .foregroundStyle(metric.themeColor)
                            .lineStyle(StrokeStyle(lineWidth: 2.5))

                        case .treat:
                            LineMark(
                                x: .value("시각", point.date),
                                y: .value("간식", point.treatPercent)
                            )
                            .foregroundStyle(metric.themeColor)
                            .lineStyle(StrokeStyle(lineWidth: 2.5))

                            PointMark(
                                x: .value("시각", point.date),
                                y: .value("간식", point.treatPercent)
                            )
                            .foregroundStyle(metric.themeColor)
                            .symbolSize(22)

                        case .connection:
                            LineMark(
                                x: .value("시각", point.date),
                                y: .value("온라인", 1)
                            )
                            .foregroundStyle(metric.themeColor)
                        }
                    }
                }
                .frame(height: 180)
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 4)) { value in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [2, 2]))
                            .foregroundStyle(Color.dmHairline)
                        AxisValueLabel(format: .dateTime.hour().minute())
                            .font(DMFont.micro)
                            .foregroundStyle(Color.dmMuted)
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .leading) { value in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                            .foregroundStyle(Color.dmHairlineSoft)
                        AxisValueLabel()
                            .font(DMFont.micro)
                            .foregroundStyle(Color.dmMuted)
                    }
                }
            }
        }
        .dmCard()
    }

    // MARK: - Dog Care Insight
    private var dogCareInsightSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "pawprint.fill")
                    .font(.system(size: 14))
                    .foregroundColor(Color.dmPrimary)
                Text("반려견 안심 케어 팁")
                    .font(DMFont.titleMD)
                    .foregroundColor(Color.dmInk)
            }

            Text(dogCareAdviceText)
                .font(DMFont.bodyMD)
                .foregroundColor(Color.dmBody)
                .lineSpacing(4)
        }
        .dmCard()
    }

    // MARK: - Hardware Checklist (for .connection metric)
    private var connectionChecklistSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("하드웨어 · AI 모듈 구성")
                .font(DMFont.titleMD)
                .foregroundColor(Color.dmInk)

            checklistRow(icon: "cpu", title: "엣지 컨트롤러", value: "Raspberry Pi 3B + GrovePi+")
            checklistRow(icon: "waveform.and.mic", title: "1·2차 짖음 감지", value: "사운드 센서(65dB) → YAMNet TFLite")
            checklistRow(icon: "camera.viewfinder", title: "현관문 객체 인식", value: "SSD MobileNet (ROI 40%+)")
            checklistRow(icon: "network", title: "실시간 통신 주기", value: "센서 10초 · 원격 제어 2초")
        }
        .dmCard()
    }

    private func checklistRow(icon: String, title: String, value: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(Color.dmOnline)
                .frame(width: 24)
            Text(title)
                .font(DMFont.caption)
                .foregroundColor(Color.dmMuted)
            Spacer()
            Text(value)
                .font(DMFont.caption)
                .foregroundColor(Color.dmInk)
                .multilineTextAlignment(.trailing)
        }
        .padding(.vertical, 2)
    }

    // MARK: - Stats Summary Grid
    private var statsGridSection: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            detailStatTile(title: "최근 최고치", value: maxStatValue)
            detailStatTile(title: "최근 최저치", value: minStatValue)
            detailStatTile(title: "권장 적정 기준", value: recommendedStandard)
            detailStatTile(title: "최근 갱신 시각", value: viewModel.lastHeartbeatText)
        }
    }

    private func detailStatTile(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(DMFont.micro)
                .foregroundColor(Color.dmMuted)
            Text(value)
                .font(DMFont.titleMD)
                .foregroundColor(Color.dmInk)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color.dmSurfaceCard)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(Color.dmHairline, lineWidth: 1)
        )
    }

    // MARK: - Computed Properties
    private var currentValueString: String {
        switch metric {
        case .temperature:
            return viewModel.telemetry.map { String(format: "%.1f°C", $0.temperature) } ?? "--°C"
        case .humidity:
            return viewModel.telemetry.map { String(format: "%.0f%%", $0.humidity) } ?? "--%"
        case .light:
            return viewModel.telemetry.map { "\($0.lightLevel) Lux" } ?? "-- Lux"
        case .treat:
            return viewModel.hasTelemetry ? "\(viewModel.treatPercent)%" : "--%"
        case .connection:
            return viewModel.isOnline ? "정상 연결" : "연결 끊김"
        }
    }

    private var statusMessageString: String {
        switch metric {
        case .temperature:
            let temp = viewModel.telemetry?.temperature ?? 24.5
            return temp > 28 ? "온도가 높습니다. 쿨매트 가동 필요" : temp < 18 ? "온도가 낮습니다. 보온 필요" : "반려견 쾌적 온도 범위 (18~26°C)"
        case .humidity:
            let hum = viewModel.telemetry?.humidity ?? 53.0
            return hum > 70 ? "실내가 습합니다. 제습 권장" : hum < 35 ? "실내가 건조합니다. 가습 권장" : "적정 실내 습도 (40~60%)"
        case .light:
            let lux = viewModel.telemetry?.lightLevel ?? 340
            return lux < 150 ? "야간 모드 (조명 어두움)" : "주간 자연광 유지 중"
        case .treat:
            return viewModel.treatPercent <= 20 ? "간식이 부족합니다. 보충해 주세요." : "서보모터 정량 투출 대기 중"
        case .connection:
            return viewModel.isOnline ? "라즈베리파이 3B 통신 양호" : "네트워크 연결 점검 필요"
        }
    }

    private var dogCareAdviceText: String {
        switch metric {
        case .temperature:
            return "반려견은 땀샘이 발바닥에만 있어 사람보다 체온 조절 능력이 취약합니다. 26°C 이상에서는 헐떡임(팬팅)과 스트레스가 증가하므로 실내 온도를 20~24°C로 시원하게 유지해 주는 것이 분리불안 완화에 가장 효과적입니다."
        case .humidity:
            return "건조한 공기(습도 35% 미만)는 반려견의 비강 점막을 마르게 하여 호흡기 질환과 피부 가려움증을 유발할 수 있습니다. 40~60%의 적정 습도를 유지하면 반려견이 편안하게 휴식을 취할 수 있습니다."
        case .light:
            return "충분한 주간 조도(100~500 Lux)는 멜라토닌 분비와 서카디언 리듬을 안정시켜 분리불안 증상을 경감시킵니다. 외출 시에는 커튼을 열어 자연광을 받게 하거나 은은한 간접 조명을 켜두는 것이 좋습니다."
        case .treat:
            return "원격 간식 급여는 분리불안 완화를 위한 훌륭한 긍정 강화 보상입니다. 단, 잦은 급여보다는 반려견이 차분하게 머무를 때 칭찬 음성과 함께 1~2개씩 투출하는 것이 행동 교정에 효과적입니다."
        case .connection:
            return "키트가 실시간으로 백엔드 서버(ngrok 터널링)와 연결되어 있습니다. 10초 주기로 센서 데이터를 수집하고, 짖음 감지 시 즉시 현장 AI 분석과 캡처 사진·푸시 알림을 전송합니다."
        }
    }

    private var maxStatValue: String {
        switch metric {
        case .temperature:
            let m = viewModel.telemetryHistory.map(\.temperature).max() ?? 24.5
            return String(format: "%.1f°C", m)
        case .humidity:
            let m = viewModel.telemetryHistory.map(\.humidity).max() ?? 53.0
            return String(format: "%.0f%%", m)
        case .light:
            let m = viewModel.telemetryHistory.map(\.lightLevel).max() ?? 340
            return "\(m) Lux"
        case .treat:
            return "\(viewModel.treatPercent)%"
        case .connection:
            return "100% 정상"
        }
    }

    private var minStatValue: String {
        switch metric {
        case .temperature:
            let m = viewModel.telemetryHistory.map(\.temperature).min() ?? 24.5
            return String(format: "%.1f°C", m)
        case .humidity:
            let m = viewModel.telemetryHistory.map(\.humidity).min() ?? 53.0
            return String(format: "%.0f%%", m)
        case .light:
            let m = viewModel.telemetryHistory.map(\.lightLevel).min() ?? 340
            return "\(m) Lux"
        case .treat:
            return "\(viewModel.treatPercent)%"
        case .connection:
            return "온라인 유지"
        }
    }

    private var recommendedStandard: String {
        switch metric {
        case .temperature: return "18°C ~ 26°C"
        case .humidity: return "40% ~ 60%"
        case .light: return "100 ~ 500 Lux"
        case .treat: return "20% 이상 유지"
        case .connection: return "하트비트 정상"
        }
    }
}
