import Combine
import SwiftUI

struct PDFReaderApp: App {
    @StateObject private var store = DocumentStore()

    var body: some Scene {
        WindowGroup {
            if #available(iOS 17.0, *) {
                
                    
            } else {
                // Fallback on earlier versions
            }
        }
    }
}

