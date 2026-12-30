import SwiftUI
import AVFoundation

struct VoiceRecorderView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var recorder: AVAudioRecorder?
    @State private var player: AVAudioPlayer?
    @State private var isRecording = false
    @State private var status = "Hazır"
    @State private var recordingURL: URL?

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Text(status)
                    .foregroundStyle(.secondary)

                HStack(spacing: 16) {
                    Button {
                        if isRecording { stopRecording() } else { startRecording() }
                    } label: {
                        Label(isRecording ? "Durdur" : "Kaydet", systemImage: isRecording ? "stop.fill" : "record.circle")
                    }
                    .buttonStyle(.borderedProminent)

                    Button {
                        playRecording()
                    } label: {
                        Label("Oynat", systemImage: "play.fill")
                    }
                    .disabled(recordingURL == nil)
                }

                Text("Not: Apple TTS, keydedilen ses dosyasını doğrudan konuşma sesi olarak kullanmaz. Bu altyapı ses örneği almak ve saklamak içindir. Konuşma için Personal Voice veya sistem sesleri kullanılır.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding()
            }
            .padding()
            .navigationTitle("Ses Kaydı")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Kapat") { dismiss() }
                }
            }
            .onAppear { prepareRecorder() }
        }
    }

    private func prepareRecorder() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playAndRecord, mode: .default, options: .defaultToSpeaker)
            try session.setActive(true)
        } catch {
            status = "Ses oturumu başlatılamadı."
            return
        }

        let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("customVoice.m4a")
        recordingURL = url

        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
            AVSampleRateKey: 44100,
            AVNumberOfChannelsKey: 1,
            AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
        ]

        do {
            recorder = try AVAudioRecorder(url: url, settings: settings)
            recorder?.prepareToRecord()
            status = "Hazır"
        } catch {
            status = "Kaydedici başlatılamadı."
        }
    }

    private func startRecording() {
        guard let recorder else { return }
        recorder.record()
        isRecording = true
        status = "Kaydediliyor..."
    }

    private func stopRecording() {
        recorder?.stop()
        isRecording = false
        status = "Kayıt tamamlandı."
    }

    private func playRecording() {
        guard let url = recordingURL else { return }
        do {
            player = try AVAudioPlayer(contentsOf: url)
            player?.play()
            status = "Oynatılıyor..."
        } catch {
            status = "Oynatılamadı."
        }
    }
}
