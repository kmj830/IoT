import SwiftUI

struct PushToTalkView: View {
    @ObservedObject var viewModel: DogMateViewModel
    @StateObject private var audioManager = AudioRecorderManager()
    
    @State private var treatAmount: Int = 1
    @State private var isHolding = false
    @State private var isCancellingHold = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    // MARK: - 1. Status & Guidance
                    VStack(spacing: 4) {
                        if !viewModel.isOnline {
                            Text("키트가 오프라인 상태입니다")
                                .font(DMFont.titleMD)
                                .foregroundColor(Color.dmOffline)
                            Text("라즈베리파이 연결 후 음성 전송을 이용할 수 있습니다.")
                                .font(DMFont.caption)
                                .foregroundColor(Color.dmMuted)
                        } else if audioManager.isRecording {
                            Text(isCancellingHold ? "놓으면 녹음이 취소됩니다" : "목소리를 듣고 있어요...")
                                .font(DMFont.titleLG)
                                .foregroundColor(isCancellingHold ? Color.dmPrimaryError : Color.dmPrimary)

                            Text(String(format: "%02d:%02d / 00:10 · 위로 밀어 취소", Int(audioManager.recordDuration) / 60, Int(audioManager.recordDuration) % 60))
                                .font(DMFont.titleMD)
                                .foregroundColor(Color.dmMuted)
                        } else if viewModel.isUploadingVoice {
                            HStack(spacing: 8) {
                                ProgressView()
                                Text("스피커로 전송 중...")
                                    .font(DMFont.titleMD)
                                    .foregroundColor(Color.dmBody)
                            }
                        } else {
                            Text("버튼을 누른 채로 말씀하세요")
                                .font(DMFont.titleMD)
                                .foregroundColor(Color.dmInk)
                        }
                    }
                    .padding(.top, 12)

                    // MARK: - 2. Realtime Audio Waveform
                    AudioWaveformView(power: audioManager.audioPower, isRecording: audioManager.isRecording)
                        .frame(height: 36)

                    // MARK: - 3. Microphone Button
                    microphoneButtonSection

                    // MARK: - 4. Treat Multi-Dispense Section
                    treatSection
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 28)
            }
            .background(Color.dmSurfaceSoft.ignoresSafeArea())
            .navigationTitle("원격 소통 & 케어")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                audioManager.onMaxDurationReached = { url in
                    Task {
                        viewModel.showToast(message: "최대 녹음 시간(10초)에 도달해 자동 전송합니다.")
                        await viewModel.sendVoice(fileURL: url)
                    }
                }
            }
        }
    }

    // MARK: - Mic Button
    private var microphoneButtonSection: some View {
        ZStack {
            // Pulsing Background Circles
            if audioManager.isRecording {
                Circle()
                    .fill((isCancellingHold ? Color.dmPrimaryError : Color.dmPrimary).opacity(0.15))
                    .frame(width: 170 + CGFloat(audioManager.audioPower * 40), height: 170 + CGFloat(audioManager.audioPower * 40))
                    .animation(.easeOut(duration: 0.1), value: audioManager.audioPower)

                Circle()
                    .fill((isCancellingHold ? Color.dmPrimaryError : Color.dmPrimary).opacity(0.25))
                    .frame(width: 140 + CGFloat(audioManager.audioPower * 20), height: 140 + CGFloat(audioManager.audioPower * 20))
                    .animation(.easeOut(duration: 0.1), value: audioManager.audioPower)
            }

            // Main Mic Orb Button
            Circle()
                .fill(
                    !viewModel.isOnline ? Color.dmOffline.opacity(0.45) :
                    isCancellingHold ? Color.dmPrimaryError :
                    audioManager.isRecording ? Color.dmPrimaryActive : Color.dmPrimary
                )
                .frame(width: 110, height: 110)
                .shadow(color: (viewModel.isOnline ? Color.dmPrimary : Color.clear).opacity(0.35), radius: 14, x: 0, y: 6)
                .overlay(
                    Image(systemName: isCancellingHold ? "xmark" : audioManager.isRecording ? "waveform.badge.mic" : "mic.fill")
                        .font(.system(size: 42, weight: .medium))
                        .foregroundColor(.white)
                )
                // Hold to Talk Gesture (with drag-up to cancel)
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            guard viewModel.isOnline, !viewModel.isUploadingVoice else { return }
                            if !isHolding {
                                isHolding = true
                                isCancellingHold = false
                                startRecordingAction()
                            } else {
                                let shouldCancel = value.translation.height < -60
                                if shouldCancel != isCancellingHold {
                                    HapticManager.shared.selection()
                                    isCancellingHold = shouldCancel
                                }
                            }
                        }
                        .onEnded { _ in
                            guard isHolding else { return }
                            isHolding = false
                            if isCancellingHold {
                                isCancellingHold = false
                                audioManager.cancelRecording()
                                viewModel.showToast(message: "녹음이 취소되었습니다.")
                            } else {
                                stopAndSendRecordingAction()
                            }
                        }
                )
        }
        .frame(height: 190)
    }

    // MARK: - Multi-Treat Dispense Section
    private var treatSection: some View {
        VStack(spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("원격 간식 함께 주기")
                        .font(DMFont.titleMD)
                        .foregroundColor(Color.dmInk)
                    Text("목소리를 들려준 후 보상 간식을 투출하세요.")
                        .font(DMFont.caption)
                        .foregroundColor(Color.dmMuted)
                }
                Spacer()
            }

            HStack(spacing: 12) {
                ForEach([1, 2], id: \.self) { count in
                    Button {
                        HapticManager.shared.selection()
                        treatAmount = count
                    } label: {
                        Text("\(count)개 투출")
                            .font(DMFont.titleMD)
                            .foregroundColor(treatAmount == count ? .white : Color.dmInk)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(
                                Capsule()
                                    .fill(treatAmount == count ? Color.dmPrimary : Color.dmSurfaceStrong)
                            )
                            .overlay(
                                Capsule()
                                    .stroke(treatAmount == count ? Color.clear : Color.dmHairline, lineWidth: 1)
                            )
                    }
                }
            }

            Button {
                Task {
                    await viewModel.dispenseTreat(amount: treatAmount)
                }
            } label: {
                HStack(spacing: 8) {
                    if viewModel.isDispensing {
                        ProgressView()
                            .tint(.white)
                    } else {
                        Image(systemName: "gift.fill")
                    }
                    Text(viewModel.isCooldown ? "투출 중..." : "🍖 선택한 간식 (\(treatAmount)개) 즉시 주기")
                }
            }
            .buttonStyle(DMPrimaryButtonStyle(isEnabled: !viewModel.isCooldown && viewModel.isOnline))
            .disabled(viewModel.isCooldown || !viewModel.isOnline)
        }
        .dmCard()
    }

    // MARK: - Actions
    private func startRecordingAction() {
        Task {
            let granted = await audioManager.requestPermission()
            if granted {
                HapticManager.shared.impact(style: .heavy)
                audioManager.startRecording()
            } else {
                isHolding = false
                viewModel.showToast(message: "마이크 권한이 필요합니다. 설정에서 허용해주세요.")
            }
        }
    }

    private func stopAndSendRecordingAction() {
        let duration = audioManager.recordDuration
        if duration < 0.6 {
            audioManager.cancelRecording()
            viewModel.showToast(message: "0.6초 이상 길게 말씀해 주세요.")
            return
        }
        HapticManager.shared.impact(style: .medium)
        if let fileURL = audioManager.stopRecording() {
            Task {
                await viewModel.sendVoice(fileURL: fileURL)
            }
        }
    }
}
