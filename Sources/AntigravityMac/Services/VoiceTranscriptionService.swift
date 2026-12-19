import Foundation
import AVFoundation
import Speech

/// Native macOS 12 live voice transcription using Apple Speech framework + AVAudioEngine.
@MainActor
final class VoiceTranscriptionService: ObservableObject {
    @Published var isRecording: Bool = false
    @Published var liveText: String = ""
    @Published var statusError: String?

    private var audioEngine = AVAudioEngine()
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var speechRecognizer: SFSpeechRecognizer?

    func toggleRecording(onTranscript: @escaping (String) -> Void) {
        if isRecording {
            stopRecording()
        } else {
            startRecording(onTranscript: onTranscript)
        }
    }

    func startRecording(onTranscript: @escaping (String) -> Void) {
        statusError = nil
        SFSpeechRecognizer.requestAuthorization { [weak self] authStatus in
            Task { @MainActor [weak self] in
                guard let self = self else { return }
                switch authStatus {
                case .authorized:
                    self.beginAudioSession(onTranscript: onTranscript)
                case .denied:
                    self.statusError = "语音识别权限被拒绝，请在「系统偏好设置 → 安全性与隐私 → 语音识别」中允许 Antigravity。"
                case .restricted, .notDetermined:
                    self.statusError = "当前无法启用语音识别权限。"
                @unknown default:
                    self.statusError = "未知语音权限状态。"
                }
            }
        }
    }

    private func beginAudioSession(onTranscript: @escaping (String) -> Void) {
        stopRecording()

        let preferredLocale = Locale(identifier: "zh-CN")
        speechRecognizer = SFSpeechRecognizer(locale: preferredLocale) ?? SFSpeechRecognizer()
        guard let recognizer = speechRecognizer, recognizer.isAvailable else {
            statusError = "当前系统语音识别服务不可用。"
            return
        }

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        self.recognitionRequest = request

        audioEngine = AVAudioEngine()
        let inputNode = audioEngine.inputNode
        let format = inputNode.outputFormat(forBus: 0)
        inputNode.removeTap(onBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            request.append(buffer)
        }

        audioEngine.prepare()
        do {
            try audioEngine.start()
            isRecording = true
            liveText = ""
        } catch {
            statusError = "无法启动麦克风录音：\(error.localizedDescription)"
            stopRecording()
            return
        }

        recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
            Task { @MainActor [weak self] in
                guard let self = self else { return }
                if let result = result {
                    let transcript = result.bestTranscription.formattedString
                    self.liveText = transcript
                    onTranscript(transcript)
                }
                if error != nil || (result?.isFinal == true) {
                    self.stopRecording()
                }
            }
        }
    }

    func stopRecording() {
        if audioEngine.isRunning {
            audioEngine.stop()
            audioEngine.inputNode.removeTap(onBus: 0)
        }
        recognitionRequest?.endAudio()
        recognitionRequest = nil
        recognitionTask?.cancel()
        recognitionTask = nil
        isRecording = false
    }
}
