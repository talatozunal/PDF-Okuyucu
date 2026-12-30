import SwiftUI

struct OCRResultView: View {
    @Binding var text: String
    let isRunning: Bool
    @Environment(\.dismiss) private var dismiss

    @State private var highlightedRange: NSRange?

    var body: some View {
        NavigationStack {
            Group {
                if isRunning {
                    VStack(spacing: 12) {
                        ProgressView()
                        Text("Metin tanınıyor...")
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView {
                        Text(highlightedText)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding()
                    }
                }
            }
            .navigationTitle(UserDefaults.standard.string(forKey: "appLanguage") == "en" ? "OCR Result" : "OCR Sonucu")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(UserDefaults.standard.string(forKey: "appLanguage") == "en" ? "Close" : "Kapat") { dismiss() }
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        UIPasteboard.general.string = text
                    } label: {
                        Image(systemName: "doc.on.doc")
                    }
                    .disabled(text.isEmpty || isRunning)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: {
                        SpeechService.shared.speak(text, completion: { range in
                            DispatchQueue.main.async {
                                highlightedRange = range
                            }
                        })
                    }) {
                        Image(systemName: "speaker.wave.2")
                    }
                    .disabled(text.isEmpty || isRunning)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        SpeechService.shared.stop()
                        highlightedRange = nil
                    } label: {
                        Image(systemName: "speaker.slash")
                    }
                    .disabled(text.isEmpty || isRunning)
                }
            }
        }
    }

    private var highlightedText: AttributedString {
        var attributed = AttributedString(text)
        guard let range = highlightedRange,
              let stringRange = Range(range, in: text) else {
            return attributed
        }
        // Create AttributedString indexes directly from String.Index
        guard let attrStart = AttributedString.Index(stringRange.lowerBound, within: attributed),
              let attrEnd = AttributedString.Index(stringRange.upperBound, within: attributed) else {
            return attributed
        }
        let attrRange = attrStart..<attrEnd
        attributed[attrRange].backgroundColor = .yellow
        attributed[attrRange].foregroundColor = .black
        return attributed
    }
}

