import SwiftUI

enum ReadingMode: String, CaseIterable, Identifiable {
    case normal
    case dark
    case sepia

    var id: String { rawValue }

    var title: String {
        switch self {
        case .normal: return "Normal"
        case .dark: return "Karanlık"
        case .sepia: return "Sepya"
        }
    }

    var systemImage: String {
        switch self {
        case .normal: return "sun.max"
        case .dark: return "moon.fill"
        case .sepia: return "leaf"
        }
    }
}
