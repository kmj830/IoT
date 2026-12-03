import Foundation

enum NetworkError: LocalizedError {
    case invalidURL
    case serverError(statusCode: Int, message: String)
    case decodingError(Error)
    case uploadFailed

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "유효하지 않은 서버 URL입니다."
        case .serverError(let code, let msg):
            return "서버 오류 (\(code)): \(msg)"
        case .decodingError(let err):
            return "데이터 해석 오류: \(err.localizedDescription)"
        case .uploadFailed:
            return "음성 파일 전송에 실패했습니다."
        }
    }
}

final class APIClient {
    static let shared = APIClient()
    
    let baseURL = "https://acetone-suffocate-uncombed.ngrok-free.dev"
    let defaultDeviceId = "dogmate-rpi3b-01"
    
    private let session: URLSession

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 15
        config.timeoutIntervalForResource = 30
        config.httpAdditionalHeaders = ["ngrok-skip-browser-warning": "true"]
        self.session = URLSession(configuration: config)
    }

    // Helper to resolve full photo URL
    func fullPhotoURL(from path: String?) -> URL? {
        guard let path = path, !path.isEmpty else { return nil }
        if path.hasPrefix("http") {
            return URL(string: path)
        }
        let cleanPath = path.hasPrefix("/") ? String(path.dropFirst()) : path
        return URL(string: "\(baseURL)/\(cleanPath)")
    }

    // MARK: - 1. Get Status Summary
    func fetchStatus(deviceId: String? = nil) async throws -> DeviceStatus {
        let devId = deviceId ?? defaultDeviceId
        guard let url = URL(string: "\(baseURL)/api/v1/app/status?device_id=\(devId)") else {
            throw NetworkError.invalidURL
        }

        let (data, response) = try await session.data(from: url)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw NetworkError.serverError(statusCode: 0, message: "응답 없음")
        }

        guard (200...299).contains(httpResponse.statusCode) else {
            let msg = String(data: data, encoding: .utf8) ?? "오류 발생"
            throw NetworkError.serverError(statusCode: httpResponse.statusCode, message: msg)
        }

        do {
            let decoder = JSONDecoder()
            return try decoder.decode(DeviceStatus.self, from: data)
        } catch {
            throw NetworkError.decodingError(error)
        }
    }

    // MARK: - 2. Feed Treat Command
    func feedTreat(deviceId: String? = nil, amount: Int = 1) async throws -> FeedResponse {
        let devId = deviceId ?? defaultDeviceId
        guard let url = URL(string: "\(baseURL)/api/v1/app/feed") else {
            throw NetworkError.invalidURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body: [String: Any] = [
            "device_id": devId,
            "amount": amount
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw NetworkError.serverError(statusCode: 0, message: "응답 없음")
        }

        guard (200...299).contains(httpResponse.statusCode) else {
            let msg = String(data: data, encoding: .utf8) ?? "오류 발생"
            throw NetworkError.serverError(statusCode: httpResponse.statusCode, message: msg)
        }

        return try JSONDecoder().decode(FeedResponse.self, from: data)
    }

    // MARK: - 3. Upload Push-to-Talk Voice Message
    func uploadVoice(fileURL: URL, deviceId: String? = nil) async throws -> VoiceResponse {
        let devId = deviceId ?? defaultDeviceId
        guard let url = URL(string: "\(baseURL)/api/v1/app/voice") else {
            throw NetworkError.invalidURL
        }

        let boundary = "Boundary-\(UUID().uuidString)"
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        var body = Data()
        // device_id field
        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"device_id\"\r\n\r\n".data(using: .utf8)!)
        body.append("\(devId)\r\n".data(using: .utf8)!)

        // voice file field
        let audioData = try Data(contentsOf: fileURL)
        let filename = fileURL.lastPathComponent.isEmpty ? "voice.wav" : fileURL.lastPathComponent
        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"voice\"; filename=\"\(filename)\"\r\n".data(using: .utf8)!)
        body.append("Content-Type: audio/wav\r\n\r\n".data(using: .utf8)!)
        body.append(audioData)
        body.append("\r\n".data(using: .utf8)!)

        body.append("--\(boundary)--\r\n".data(using: .utf8)!)
        request.httpBody = body

        let (data, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw NetworkError.serverError(statusCode: 0, message: "응답 없음")
        }

        guard (200...299).contains(httpResponse.statusCode) else {
            let msg = String(data: data, encoding: .utf8) ?? "오류 발생"
            throw NetworkError.serverError(statusCode: httpResponse.statusCode, message: msg)
        }

        return try JSONDecoder().decode(VoiceResponse.self, from: data)
    }

    // MARK: - 4. Fetch Event Feed History
    func fetchEvents(deviceId: String? = nil, limit: Int = 20) async throws -> [BarkEvent] {
        let devId = deviceId ?? defaultDeviceId
        guard let url = URL(string: "\(baseURL)/api/v1/app/events?device_id=\(devId)&limit=\(limit)") else {
            throw NetworkError.invalidURL
        }

        let (data, response) = try await session.data(from: url)
        guard let httpResponse = response as? HTTPURLResponse, (200...299).contains(httpResponse.statusCode) else {
            return []
        }

        return try JSONDecoder().decode([BarkEvent].self, from: data)
    }

    // MARK: - 5. Fetch Telemetry History (24h)
    func fetchTelemetryHistory(deviceId: String? = nil, limit: Int = 30) async throws -> [TelemetryPoint] {
        let devId = deviceId ?? defaultDeviceId
        guard let url = URL(string: "\(baseURL)/api/v1/app/telemetry/history?device_id=\(devId)&limit=\(limit)") else {
            throw NetworkError.invalidURL
        }

        let (data, response) = try await session.data(from: url)
        guard let httpResponse = response as? HTTPURLResponse, (200...299).contains(httpResponse.statusCode) else {
            return []
        }

        let decoder = JSONDecoder()
        decoder.nonConformingFloatDecodingStrategy = .convertFromString(positiveInfinity: "+Infinity", negativeInfinity: "-Infinity", nan: "NaN")
        return try decoder.decode([TelemetryPoint].self, from: data)
    }
}
