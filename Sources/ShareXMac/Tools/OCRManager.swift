import AppKit
import Vision

struct OCRManager {

    /// Extract all text from the given image; callback on main thread with result string.
    static func recognizeText(in image: NSImage, completion: @escaping (String?) -> Void) {
        guard let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            completion(nil); return
        }
        let request = VNRecognizeTextRequest { req, error in
            guard error == nil,
                  let observations = req.results as? [VNRecognizedTextObservation] else {
                DispatchQueue.main.async { completion(nil) }; return
            }
            let text = observations
                .compactMap { $0.topCandidates(1).first?.string }
                .joined(separator: "\n")
            DispatchQueue.main.async { completion(text.isEmpty ? nil : text) }
        }
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        DispatchQueue.global(qos: .userInitiated).async {
            try? handler.perform([request])
        }
    }

    /// Convenience: recognise, copy to clipboard, show notification.
    static func recognizeAndCopy(image: NSImage) {
        recognizeText(in: image) { text in
            guard let text else {
                NotificationManager.post(error: NSError(domain: "OCR", code: 0,
                    userInfo: [NSLocalizedDescriptionKey: "No text found in image"]))
                return
            }
            ClipboardManager.copy(string: text)
            let n = NSUserNotification()
            n.title = "OCR Complete"
            n.informativeText = "Text copied to clipboard (\(text.count) chars)"
            NSUserNotificationCenter.default.deliver(n)
        }
    }
}
