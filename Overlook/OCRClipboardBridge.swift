import Foundation
import AppKit

// MARK: - OCRClipboardBridge

/// Bridges OCR results from the KVM video frame to the macOS clipboard.
@MainActor
final class OCRClipboardBridge {

    /// Copies the given text to the macOS general pasteboard.
    static func copyToClipboard(_ text: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }

    /// Runs OCR on the provided pixel buffer, sorts results top-to-bottom / left-to-right,
    /// joins them with newlines, copies to the clipboard, and returns the combined text.
    /// Returns nil if no text was found or OCR failed.
    static func ocrAndCopy(pixelBuffer: CVPixelBuffer, ocrManager: OCRManager) async -> String? {
        do {
            let regions = try await ocrManager.detectTextRegions(in: pixelBuffer)
            guard !regions.isEmpty else { return nil }

            // Vision uses bottom-left origin; flip Y for top-to-bottom sort
            let sorted = regions.sorted { a, b in
                let ay = 1.0 - a.boundingBox.midY
                let by = 1.0 - b.boundingBox.midY
                if abs(ay - by) > 0.02 { return ay < by }
                return a.boundingBox.midX < b.boundingBox.midX
            }

            let text = sorted.map { $0.text }.joined(separator: "\n")
            copyToClipboard(text)
            return text
        } catch {
            print("[OCRClipboardBridge] OCR failed: \(error)")
            return nil
        }
    }
}
