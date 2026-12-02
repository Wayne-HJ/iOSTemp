import AVFoundation
import SwiftUI

struct VoiceRecordingSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.appPalette) private var palette
    @State private var recorder: AVAudioRecorder?
    @State private var askingPermission = false
    @State private var error: AppError?
    let onRecorded: (MediaDraft) -> Void

    var body: some View {
        AppSheet(title: "Record voice message") {
            VStack(spacing: 16) {
                Image(systemName: recorder == nil ? "waveform" : "mic.circle.fill")
                    .font(.system(size: 54))
                    .foregroundStyle(recorder == nil ? palette.accent : palette.danger)
                    .accessibilityHidden(true)
                if let recorder {
                    Text("Recording…").foregroundStyle(palette.secondaryText)
                    Button("Stop and attach") { finish(recorder) }
                        .buttonStyle(.borderedProminent)
                } else if askingPermission {
                    ProgressView()
                } else {
                    Button("Start recording") { Task { await start() } }
                        .buttonStyle(.borderedProminent)
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } actions: {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }.disabled(askingPermission)
            }
        }
        .interactiveDismissDisabled(askingPermission)
        .presentationDetents([.medium])
        .appErrorAlert($error)
        .onDisappear {
            if let recorder { discard(recorder) }
        }
    }

    @MainActor
    private func start() async {
        guard !askingPermission, recorder == nil else { return }
        askingPermission = true
        defer { askingPermission = false }
        guard await AVAudioApplication.requestRecordPermission() else {
            error = .recordingDenied
            return
        }
        let session = AVAudioSession.sharedInstance()
        let url = URL.temporaryDirectory.appending(path: "Voice-\(UUID().uuidString).m4a")
        do {
            try session.setCategory(.playAndRecord, mode: .default, options: .defaultToSpeaker)
            try session.setActive(true)
            let audioRecorder = try AVAudioRecorder(url: url, settings: [
                AVFormatIDKey: kAudioFormatMPEG4AAC,
                AVSampleRateKey: 44_100,
                AVNumberOfChannelsKey: 1,
                AVEncoderAudioQualityKey: AVAudioQuality.medium.rawValue
            ])
            guard audioRecorder.record() else { throw AppError.recordingFailed }
            recorder = audioRecorder
        } catch {
            try? FileManager.default.removeItem(at: url)
            try? session.setActive(false, options: .notifyOthersOnDeactivation)
            self.error = .recordingFailed
        }
    }

    private func finish(_ recording: AVAudioRecorder) {
        recording.stop()
        defer { discard(recording) }
        do {
            let draft = try MediaDraft.stage(recording.url, kind: .audio)
            onRecorded(draft)
            dismiss()
        } catch {
            self.error = error as? AppError ?? .recordingFailed
        }
    }

    private func discard(_ recording: AVAudioRecorder) {
        if recording.isRecording { recording.stop() }
        try? FileManager.default.removeItem(at: recording.url)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        recorder = nil
    }
}
