import Foundation
import SwiftUI
import Combine

@MainActor
final class DogMateViewModel: ObservableObject {
    // MARK: - Published State
    @Published var deviceStatus: DeviceStatus?
    @Published var telemetry: Telemetry?
    @Published var isOnline: Bool = true
    @Published var lastHeartbeatText: String = "상태 확인 중..."
    
    // Treat Dispensing
    @Published var isDispensing: Bool = false
    @Published var isCooldown: Bool = false
    @Published var cooldownSeconds: Int = 0
    @Published var treatPercent: Int = 85
    
    // Events & History
    @Published var events: [BarkEvent] = []
    @Published var telemetryHistory: [TelemetryPoint] = []
    @Published var selectedPhotoEvent: BarkEvent? = nil
    @Published var dismissedAlertEventId: Int? = nil
    @Published var unreadEventCount: Int = 0
    
    // Active UI Feedback
    @Published var toastMessage: String? = nil
    @Published var selectedTab: Int = 0 // 0: Home, 1: Talk, 2: Feed, 3: Trend
    @Published var isRefreshing: Bool = false
    
    // Voice
    @Published var isUploadingVoice: Bool = false

    private let apiClient = APIClient.shared
    private var pollingTask: Task<Void, Never>?
    private var cooldownTimer: Timer?
    private var lastSeenEventId: Int? = nil
    private var hasInitializedEvents = false

    var hasTelemetry: Bool {
        telemetry != nil
    }

    init() {
        startPolling()
    }

    deinit {
        pollingTask?.cancel()
        cooldownTimer?.invalidate()
    }

    // MARK: - Polling (2s 실시간 시연 모드)
    func startPolling() {
        pollingTask?.cancel()
        pollingTask = Task { [weak self] in
            guard let self = self else { return }
            await self.loadInitialData()
            
            var cycleCount = 0
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 2_000_000_000) // 2초 주기 초고속 실시간 폴링
                if Task.isCancelled { break }
                await self.refreshStatus()
                cycleCount += 1
                // 피드 탭 열람 중이거나 6초마다 이상행동 피드 자동 갱신
                if self.selectedTab == 2 || cycleCount % 3 == 0 {
                    await self.refreshEvents()
                }
                // 3회(6초)마다 또는 차트 화면 열람 시 히스토리 차트 자동 갱신
                if self.selectedTab == 3 || cycleCount % 3 == 0 {
                    await self.refreshHistory()
                }
            }
        }
    }

    func loadInitialData() async {
        async let statusFetch: () = refreshStatus()
        async let eventsFetch: () = refreshEvents()
        async let historyFetch: () = refreshHistory()
        _ = await (statusFetch, eventsFetch, historyFetch)
    }

    // MARK: - Fetch Status
    func refreshStatus() async {
        do {
            let status = try await apiClient.fetchStatus()
            self.deviceStatus = status
            self.isOnline = status.online
            if let tel = status.telemetry {
                self.telemetry = tel
                self.treatPercent = tel.treatPercent
            }
            self.updateHeartbeatText(from: status.lastHeartbeat)
        } catch {
            print("Status fetch error: \(error)")
        }
    }

    // MARK: - Fetch Events
    func refreshEvents() async {
        do {
            let items = try await apiClient.fetchEvents(limit: 20)
            self.events = items
            let newestId = items.compactMap(\.id).max()
            if !hasInitializedEvents {
                hasInitializedEvents = true
                lastSeenEventId = newestId
                unreadEventCount = 0
            } else if selectedTab == 2 {
                lastSeenEventId = newestId ?? lastSeenEventId
                unreadEventCount = 0
            } else if let seenId = lastSeenEventId {
                unreadEventCount = items.filter { ($0.id ?? 0) > seenId }.count
            } else {
                unreadEventCount = items.count
            }
        } catch {
            print("Events fetch error: \(error)")
        }
    }

    func markEventsAsSeen() {
        lastSeenEventId = events.compactMap(\.id).max() ?? lastSeenEventId
        unreadEventCount = 0
    }

    func dismissRecentAlert() {
        if let id = deviceStatus?.latestBarkEvent?.id ?? events.first?.id {
            dismissedAlertEventId = id
        } else {
            dismissedAlertEventId = -1
        }
    }

    // MARK: - Fetch History
    func refreshHistory() async {
        do {
            let history = try await apiClient.fetchTelemetryHistory(limit: 30)
            self.telemetryHistory = history
        } catch {
            print("History fetch error: \(error)")
        }
    }

    // MARK: - Feed Treat (Optimistic UI + Cooldown)
    func dispenseTreat(amount: Int = 1) async {
        guard !isDispensing && !isCooldown else { return }
        
        HapticManager.shared.impact(style: .medium)
        isDispensing = true
        isCooldown = true
        cooldownSeconds = 2

        startCooldownTimer()

        do {
            let response = try await apiClient.feedTreat(amount: amount)
            if response.success {
                HapticManager.shared.notification(type: .success)
                showToast(message: "🍖 간식이 투출되었습니다!")
            }
        } catch {
            HapticManager.shared.notification(type: .error)
            showToast(message: "간식 투출 실패: \(error.localizedDescription)")
            // Re-fetch to restore true state
            await refreshStatus()
        }

        isDispensing = false
    }

    // MARK: - Send Voice Message
    func sendVoice(fileURL: URL) async {
        isUploadingVoice = true
        HapticManager.shared.impact(style: .light)

        do {
            let response = try await apiClient.uploadVoice(fileURL: fileURL)
            if response.success {
                HapticManager.shared.notification(type: .success)
                showToast(message: "🗣️ 키트 스피커로 목소리를 전달했습니다.")
            }
        } catch {
            HapticManager.shared.notification(type: .error)
            showToast(message: "음성 전송 실패: \(error.localizedDescription)")
        }

        // Clean up local temp file
        try? FileManager.default.removeItem(at: fileURL)
        isUploadingVoice = false
    }

    // MARK: - Helpers
    private func startCooldownTimer() {
        cooldownTimer?.invalidate()
        cooldownTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] timer in
            guard let self = self else { return }
            Task { @MainActor in
                if self.cooldownSeconds > 1 {
                    self.cooldownSeconds -= 1
                } else {
                    self.cooldownSeconds = 0
                    self.isCooldown = false
                    timer.invalidate()
                }
            }
        }
    }

    func showToast(message: String) {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) {
            self.toastMessage = message
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
            withAnimation(.easeOut(duration: 0.25)) {
                if self.toastMessage == message {
                    self.toastMessage = nil
                }
            }
        }
    }

    private func updateHeartbeatText(from isoString: String?) {
        guard let iso = isoString else {
            self.lastHeartbeatText = "상태 불명"
            return
        }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let date = formatter.date(from: iso) ?? ISO8601DateFormatter().date(from: iso)
        
        guard let d = date else {
            self.lastHeartbeatText = "방금 전 갱신됨"
            return
        }

        let secondsAgo = Int(Date().timeIntervalSince(d))
        if secondsAgo < 30 {
            self.lastHeartbeatText = "방금 전 갱신됨"
        } else if secondsAgo < 120 {
            self.lastHeartbeatText = "1분 전 갱신됨"
        } else {
            let outputFormatter = DateFormatter()
            outputFormatter.dateFormat = "HH:mm 갱신"
            self.lastHeartbeatText = outputFormatter.string(from: d)
        }
    }

    // Quick Alert Banner Check
    var hasRecentAlert: Bool {
        guard let event = deviceStatus?.latestBarkEvent else { return false }
        let checkId = event.id ?? events.first?.id ?? -1
        if dismissedAlertEventId == checkId { return false }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        guard let date = formatter.date(from: event.timestamp) ?? ISO8601DateFormatter().date(from: event.timestamp) else {
            return false
        }
        // Event within 2 hours
        return Date().timeIntervalSince(date) < 7200
    }
}
