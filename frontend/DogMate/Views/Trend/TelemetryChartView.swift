import SwiftUI
import Charts

struct TelemetryChartView: View {
    let history: [TelemetryPoint]
    let chartTab: Int // 0: Temp & Humidity, 1: Light & Treat

    var body: some View {
        if history.isEmpty {
            VStack(spacing: 8) {
                ProgressView()
                Text("시계열 데이터 로딩 중...")
                    .font(DMFont.caption)
                    .foregroundColor(Color.dmMuted)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 220)
            .dmCard()
        } else if chartTab == 0 {
            VStack(spacing: 14) {
                metricChartCard(
                    title: "실내 온도 추이",
                    unit: "°C",
                    color: Color.dmTemp
                ) {
                    Chart {
                        ForEach(history) { point in
                            AreaMark(
                                x: .value("시각", point.date),
                                y: .value("온도", point.temperature)
                            )
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [Color.dmTemp.opacity(0.25), Color.dmTemp.opacity(0.02)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )

                            LineMark(
                                x: .value("시각", point.date),
                                y: .value("온도", point.temperature)
                            )
                            .foregroundStyle(Color.dmTemp)
                            .lineStyle(StrokeStyle(lineWidth: 2.5))

                            PointMark(
                                x: .value("시각", point.date),
                                y: .value("온도", point.temperature)
                            )
                            .foregroundStyle(Color.dmTemp)
                            .symbolSize(16)
                        }
                    }
                    .chartYScale(domain: .automatic(includesZero: false))
                }

                metricChartCard(
                    title: "실내 습도 추이",
                    unit: "%",
                    color: Color.dmHumidity
                ) {
                    Chart {
                        ForEach(history) { point in
                            AreaMark(
                                x: .value("시각", point.date),
                                y: .value("습도", point.humidity)
                            )
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [Color.dmHumidity.opacity(0.25), Color.dmHumidity.opacity(0.02)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )

                            LineMark(
                                x: .value("시각", point.date),
                                y: .value("습도", point.humidity)
                            )
                            .foregroundStyle(Color.dmHumidity)
                            .lineStyle(StrokeStyle(lineWidth: 2.5))

                            PointMark(
                                x: .value("시각", point.date),
                                y: .value("습도", point.humidity)
                            )
                            .foregroundStyle(Color.dmHumidity)
                            .symbolSize(16)
                        }
                    }
                    .chartYScale(domain: 0...100)
                }
            }
        } else {
            VStack(spacing: 14) {
                metricChartCard(
                    title: "실내 조도 추이",
                    unit: "Lux",
                    color: Color.dmLight
                ) {
                    Chart {
                        ForEach(history) { point in
                            AreaMark(
                                x: .value("시각", point.date),
                                y: .value("조도", point.lightLevel)
                            )
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [Color.dmLight.opacity(0.3), Color.dmLight.opacity(0.03)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )

                            LineMark(
                                x: .value("시각", point.date),
                                y: .value("조도", point.lightLevel)
                            )
                            .foregroundStyle(Color.dmLight)
                            .lineStyle(StrokeStyle(lineWidth: 2.5))
                        }
                    }
                }

                metricChartCard(
                    title: "간식 잔여량 추이",
                    unit: "%",
                    color: Color.dmPrimary
                ) {
                    Chart {
                        ForEach(history) { point in
                            LineMark(
                                x: .value("시각", point.date),
                                y: .value("간식", point.treatPercent)
                            )
                            .foregroundStyle(Color.dmPrimary)
                            .lineStyle(StrokeStyle(lineWidth: 2.5))

                            PointMark(
                                x: .value("시각", point.date),
                                y: .value("간식", point.treatPercent)
                            )
                            .foregroundStyle(Color.dmPrimary)
                            .symbolSize(16)
                        }
                    }
                    .chartYScale(domain: 0...100)
                }
            }
        }
    }

    @ViewBuilder
    private func metricChartCard<Content: View>(
        title: String,
        unit: String,
        color: Color,
        @ViewBuilder chart: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 6) {
                    Circle()
                        .fill(color)
                        .frame(width: 8, height: 8)
                    Text(title)
                        .font(DMFont.titleMD)
                        .foregroundColor(Color.dmInk)
                }
                Spacer()
                Text("단위: \(unit)")
                    .font(DMFont.micro)
                    .foregroundColor(Color.dmMuted)
            }

            chart()
                .frame(height: 150)
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [2, 2]))
                            .foregroundStyle(Color.dmHairline)
                        AxisValueLabel(format: .dateTime.hour().minute())
                            .font(DMFont.micro)
                            .foregroundStyle(Color.dmMuted)
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .leading) { _ in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                            .foregroundStyle(Color.dmHairlineSoft)
                        AxisValueLabel()
                            .font(DMFont.micro)
                            .foregroundStyle(Color.dmMuted)
                    }
                }
        }
        .dmCard()
    }
}
