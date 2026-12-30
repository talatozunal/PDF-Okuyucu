import Foundation
import SwiftUI

enum AppLanguage: String, CaseIterable, Identifiable {
    case turkish = "tr"
    case english = "en"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .turkish: return "Türkçe"
        case .english: return "English"
        }
    }

    // Sesli okuma (AVSpeechSynthesizer) dil kodu
    var speechCode: String {
        switch self {
        case .turkish: return "tr-TR"
        case .english: return "en-US"
        }
    }

    // OCR (Apple Vision) tanıma dilleri
    var ocrLanguages: [String] {
        switch self {
        case .turkish: return ["tr-TR", "en-US"]
        case .english: return ["en-US", "tr-TR"]
        }
    }
}
