import Foundation

// MARK: - Telemetry Data
struct Telemetry: Codable, Equatable {
    let temperature: Double
    let humidity: Double
    let lightLevel: Int
    let treatPercent: Int
    let measuredAt: String?

    enum CodingKeys: String, CodingKey {
        case temperature
        case humidity
        case lightLevel = "light_level"
        case treatPercent = "treat_percent"
        case measuredAt = "measured_at"
    }
}

// MARK: - Bark / Pacing Event
struct BarkEvent: Codable, Identifiable, Equatable {
    var id: Int?
    let timestamp: String
    let soundDb: Int
    let confidence: Double
    let imageUrl: String?
    let eventType: String?
    var isResolved: Bool?

    enum CodingKeys: String, CodingKey {
        case id
        case timestamp
        case soundDb = "sound_db"
        case confidence
        case imageUrl = "image_url"
        case eventType = "event_type"
        case isResolved = "is_resolved"
    }

    // Helper to determine event type (Vision AI & backend event_type 기반 분류)
    var isPacingEvent: Bool {
        if let eventType = eventType {
            return eventType == "doorway" || eventType == "pacing"
        }
        if let img = imageUrl, img.contains("door") || img.contains("pacing") {
            return true
        }
        return false
    }

    var eventTitle: String {
        isPacingEvent ? "현관문 서성임 감지" : "이상 짖음 감지"
    }

    var eventDetail: String {
        isPacingEvent ? "현관 앞 감지 · \(soundDb) dB" : "\(soundDb) dB 소음"
    }
}

// MARK: - Device Status Summary
struct DeviceStatus: Codable, Equatable {
    let deviceId: String
    let name: String
    let online: Bool
    let lastHeartbeat: String?
    let telemetry: Telemetry?
    let latestBarkEvent: BarkEvent?

    enum CodingKeys: String, CodingKey {
        case deviceId = "device_id"
        case name
        case online
        case lastHeartbeat = "last_heartbeat"
        case telemetry
        case latestBarkEvent = "latest_bark_event"
    }
}

// MARK: - Telemetry History Point
struct TelemetryPoint: Codable, Identifiable, Equatable {
    var id: String { "\(timestamp)_\(temperature)_\(lightLevel)_\(humidity)" }
    let timestamp: String
    let temperature: Double
    let humidity: Double
    let lightLevel: Int
    let treatPercent: Int

    enum CodingKeys: String, CodingKey {
        case timestamp
        case temperature
        case humidity
        case lightLevel = "light_level"
        case treatPercent = "treat_percent"
    }

    var date: Date {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = formatter.date(from: timestamp) { return d }
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: timestamp) ?? Date()
    }
}

// MARK: - API Action Responses
struct FeedResponse: Codable {
    let success: Bool
    let message: String
    let commandId: Int?

    enum CodingKeys: String, CodingKey {
        case success
        case message
        case commandId = "command_id"
    }
}

struct VoiceResponse: Codable {
    let success: Bool
    let message: String
    let commandId: Int?
    let voiceUrl: String?

    enum CodingKeys: String, CodingKey {
        case success
        case message
        case commandId = "command_id"
        case voiceUrl = "voice_url"
    }
}
