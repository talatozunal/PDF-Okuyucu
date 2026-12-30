import Foundation
import PDFKit
import UIKit
import Vision

enum OCRService {
    static func recognizeText(on page: PDFPage) async -> String {
        guard let image = render(page: page) else { return "" }
        return await recognize(in: image)
    }

    static func recognizeAll(in document: PDFDocument) async -> String {
        var parts: [String] = []
        for index in 0..<document.pageCount {
            guard let page = document.page(at: index) else { continue }
            let text = await recognizeText(on: page)
            parts.append("--- Sayfa \(index + 1) ---\n\(text)")
        }
        return parts.joined(separator: "\n\n")
    }

    private static func render(page: PDFPage, scale: CGFloat = 3.0) -> CGImage? {
        let bounds = page.bounds(for: .mediaBox)
        let size = CGSize(width: bounds.width * scale, height: bounds.height * scale)
        let renderer = UIGraphicsImageRenderer(size: size)
        let image = renderer.image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            context.cgContext.translateBy(x: 0, y: size.height)
            context.cgContext.scaleBy(x: scale, y: -scale)
            page.draw(with: .mediaBox, to: context.cgContext)
        }
        return image.cgImage
    }

    private static func recognize(in image: CGImage) async -> String {
        // 1. Önce Türkçe öncelikli dene (uygulamanın ana dili; Türkçe metinlerde
        //    en-US öncelikli tanımak karakterleri ASCII'leştirir: KIZ → kiz)
        var text = await recognizeOnce(in: image, languages: ["tr-TR", "en-US"])

        // 2. Sonuç belirgin şekilde İngilizceyse İngilizce öncelikliyle tekrar tanı
        if looksEnglish(text) && !looksTurkish(text) {
            text = await recognizeOnce(in: image, languages: ["en-US", "tr-TR"])
        }
        return text
    }

    private static func recognizeOnce(in image: CGImage, languages: [String]) async -> String {
        await withCheckedContinuation { continuation in
            let request = VNRecognizeTextRequest { request, _ in
                guard let observations = request.results as? [VNRecognizedTextObservation] else {
                    continuation.resume(returning: "")
                    return
                }
                let sorted = observations.sorted { lhs, rhs in
                    if abs(lhs.boundingBox.origin.y - rhs.boundingBox.origin.y) > 0.01 {
                        return lhs.boundingBox.origin.y > rhs.boundingBox.origin.y
                    }
                    return lhs.boundingBox.origin.x < rhs.boundingBox.origin.x
                }
                let text = sorted.compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
                continuation.resume(returning: text)
            }
            request.recognitionLevel = .accurate
            request.recognitionLanguages = languages
            request.usesLanguageCorrection = true

            let handler = VNImageRequestHandler(cgImage: image, options: [:])
            do {
                try handler.perform([request])
            } catch {
                continuation.resume(returning: "")
            }
        }
    }

    /// Sonuç Türkçe'ye benziyor mu? (Türkçe'ye özgü karakterler ya da yaygın sözcükler)
    private static func looksTurkish(_ text: String) -> Bool {
        if text.contains(where: { "ıİşŞğĞ".contains($0) }) { return true }
        let lowered = " \(text.lowercased()) "
        let words = [" için ", " ve ", " bir ", " bu ", " ile ", " daha ", " çok ",
                     " olan ", " sonra ", " önce ", " gibi ", " kadar ", " yok ", " var "]
        return words.filter { lowered.contains($0) }.count >= 3
    }

    /// Sonuç belirgin şekilde İngilizce mi?
    private static func looksEnglish(_ text: String) -> Bool {
        let lowered = " \(text.lowercased()) "
        let words = [" the ", " and ", " of ", " to ", " in ", " is ", " was ", " for ",
                     " with ", " that ", " this ", " are ", " not ", " you ", " have ",
                     " one ", " from ", " they ", " his ", " her "]
        return words.filter { lowered.contains($0) }.count >= 3
    }
}
