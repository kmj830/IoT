import Foundation
import AVFoundation
import Combine

@MainActor
final class AudioRecorderManager: NSObject, ObservableObject, AVAudioRecorderDelegate {
    @Published var isRecording = false
    @Published var audioPower: Float = 0.0 // 0.0 to 1.0 for visualizer
    @Published var recordDuration: TimeInterval = 0.0
    @Published var errorMessage: String?

    var maxDuration: TimeInterval = 10.0
    var onMaxDurationReached: ((URL) -> Void)?

    private var audioRecorder: AVAudioRecorder?
    private var meterTimer: Timer?
    private var durationTimer: Timer?
    private(set) var currentAudioFileURL: URL?

    override init() {
        super.init()
    }

    func requestPermission() async -> Bool {
        if #available(iOS 17.0, *) {
            switch AVAudioApplication.shared.recordPermission {
            case .granted:
                return true
            case .denied:
                self.errorMessage = "마이크 사용 권한이 거부되었습니다. 설정에서 허용해주세요."
                return false
            case .undetermined:
                return await AVAudioApplication.requestRecordPermission()
            @unknown default:
                return false
            }
        } else {
            let session = AVAudioSession.sharedInstance()
            switch session.recordPermission {
            case .granted:
                return true
            case .denied:
                self.errorMessage = "마이크 사용 권한이 거부되었습니다. 설정에서 허용해주세요."
                return false
            case .undetermined:
                return await withCheckedContinuation { continuation in
                    session.requestRecordPermission { granted in
                        continuation.resume(returning: granted)
                    }
                }
            @unknown default:
                return false
            }
        }
    }

    func startRecording() {
        let audioSession = AVAudioSession.sharedInstance()
        do {
            // Configure audio session safely
            do {
                try audioSession.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetoothHFP])
            } catch {
                // Fallback for simulators or restricted environments
                try audioSession.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
            }
            try audioSession.setActive(true)

            let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            let fileURL = documents.appendingPathComponent("dogmate_voice_\(UUID().uuidString).wav")
            self.currentAudioFileURL = fileURL

            let settings: [String: Any] = [
                AVFormatIDKey: Int(kAudioFormatLinearPCM),
                AVSampleRateKey: 16000.0,
                AVNumberOfChannelsKey: 1,
                AVLinearPCMBitDepthKey: 16,
                AVLinearPCMIsBigEndianKey: false,
                AVLinearPCMIsFloatKey: false
            ]

            let recorder = try AVAudioRecorder(url: fileURL, settings: settings)
            recorder.delegate = self
            recorder.isMeteringEnabled = true
            
            let success = recorder.record()
            guard success else {
                self.errorMessage = "오디오 녹음을 시작할 수 없습니다."
                return
            }

            self.audioRecorder = recorder
            self.isRecording = true
            self.recordDuration = 0.0

            startTimers()
        } catch {
            self.errorMessage = "녹음 시작 실패: \(error.localizedDescription)"
            print("AudioRecorderManager Error: \(error)")
        }
    }

    func stopRecording() -> URL? {
        stopTimers()
        audioRecorder?.stop()
        isRecording = false
        audioPower = 0.0
        return currentAudioFileURL
    }

    func cancelRecording() {
        stopTimers()
        audioRecorder?.stop()
        if let url = currentAudioFileURL {
            try? FileManager.default.removeItem(at: url)
        }
        isRecording = false
        audioPower = 0.0
        currentAudioFileURL = nil
    }

    private func startTimers() {
        meterTimer?.invalidate()
        meterTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            Task { @MainActor in
                guard let recorder = self.audioRecorder, recorder.isRecording else { return }
                recorder.updateMeters()
                let power = recorder.averagePower(forChannel: 0) // -160 to 0 dB
                // Normalize -60dB ~ 0dB to 0.0 ~ 1.0
                let normalized = max(0.0, min(1.0, (power + 60.0) / 60.0))
                self.audioPower = normalized
            }
        }

        durationTimer?.invalidate()
        durationTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            Task { @MainActor in
                guard let recorder = self.audioRecorder, recorder.isRecording else { return }
                self.recordDuration = recorder.currentTime
                if self.recordDuration >= self.maxDuration {
                    if let url = self.stopRecording() {
                        self.onMaxDurationReached?(url)
                    }
                }
            }
        }
    }

    private func stopTimers() {
        meterTimer?.invalidate()
        meterTimer = nil
        durationTimer?.invalidate()
        durationTimer = nil
    }
}
