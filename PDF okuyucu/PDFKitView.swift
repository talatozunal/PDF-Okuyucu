import SwiftUI
import PDFKit

/// PDFKit'in UIViewRepresentable köprüsü: tek sayfa sürekli kaydırma,
/// sayfa değişimini SwiftUI'a bildirme, kayıtlı sayfaya atlama ve arama seçimi.
struct PDFKitView: UIViewRepresentable {
    let document: PDFDocument?
    @Binding var pdfView: PDFView?
    @Binding var currentPage: Int
    let nightMode: Bool
    let searchSelection: PDFSelection?
    let resumePage: Int?
    var onPDFViewReady: ((PDFView) -> Void)?

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.displayDirection = .vertical
        view.pageShadowsEnabled = false
        view.backgroundColor = nightMode ? .black : .systemGroupedBackground
        view.translatesAutoresizingMaskIntoConstraints = false

        context.coordinator.pdfView = view
        context.coordinator.parent.pdfView = view
        context.coordinator.observePageChanges(for: view)

        return view
    }

    func updateUIView(_ uiView: PDFView, context: Context) {
        if pdfView !== uiView {
            let binding = _pdfView
            DispatchQueue.main.async {
                if binding.wrappedValue !== uiView {
                    binding.wrappedValue = uiView
                }
                if let ready = onPDFViewReady, !context.coordinator.didCallOnPDFViewReady {
                    context.coordinator.didCallOnPDFViewReady = true
                    ready(uiView)
                }
            }
            context.coordinator.pdfView = uiView
        } else {
            if let ready = onPDFViewReady, !context.coordinator.didCallOnPDFViewReady {
                context.coordinator.didCallOnPDFViewReady = true
                ready(uiView)
            }
        }

        // Belge ilk kez bağlanıyor ya da değiştiyse yükle
        if uiView.document !== document {
            uiView.document = document
            uiView.highlightedSelections = nil
            context.coordinator.didApplyResume = false
            context.coordinator.lastSearchSelection = nil
            context.coordinator.didCallOnPDFViewReady = false
            if let document, document.pageCount > 0 {
                let target = min(max(resumePage ?? 0, 0), document.pageCount - 1)
                if let page = document.page(at: target) {
                    uiView.go(to: page)
                    currentPage = target
                }
                context.coordinator.didApplyResume = true
            }
        } else if !context.coordinator.didApplyResume,
                  let document, document.pageCount > 0,
                  let target = resumePage {
            // Belge zaten hazırdı ama devam konumu sonradan geldiyse uygula
            let clamped = min(max(target, 0), document.pageCount - 1)
            if let page = document.page(at: clamped) {
                uiView.go(to: page)
                currentPage = clamped
            }
            context.coordinator.didApplyResume = true
        }

        if uiView.backgroundColor != (nightMode ? UIColor.black : UIColor.systemGroupedBackground) {
            uiView.backgroundColor = nightMode ? .black : .systemGroupedBackground
        }

        // Arama sonucu seçildiyse ilgili sayfaya git (aynı seçim için tekrarlamadan)
        if let selection = searchSelection,
           selection !== context.coordinator.lastSearchSelection {
            context.coordinator.lastSearchSelection = selection
            uiView.setCurrentSelection(selection, animate: true)
            uiView.go(to: selection)
        } else if searchSelection == nil {
            context.coordinator.lastSearchSelection = nil
        }
    }

    final class Coordinator: NSObject {
        var parent: PDFKitView
        weak var pdfView: PDFView?
        var didApplyResume = false
        var lastSearchSelection: PDFSelection?
        var didCallOnPDFViewReady: Bool = false

        init(_ parent: PDFKitView) {
            self.parent = parent
        }

        func observePageChanges(for view: PDFView) {
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(pageDidChange(_:)),
                name: .PDFViewPageChanged,
                object: view
            )
        }

        @objc private func pageDidChange(_ notification: Notification) {
            guard let view = notification.object as? PDFView,
                  let page = view.currentPage,
                  let document = view.document else { return }
            let index = document.index(for: page)
            if parent.currentPage != index {
                parent.currentPage = index
            }
        }

        deinit {
            NotificationCenter.default.removeObserver(self)
        }
    }
}
