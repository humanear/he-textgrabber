// TextReader: turns a picture into text using Apple's built-in Vision framework.
// Everything happens on this Mac. Nothing is sent over the internet.

import Foundation
import Vision

enum TextReader {

    /// Returns the text found in an image, or an empty string if there is none.
    static func read(imageAt url: URL, keepLineBreaks: Bool) throws -> String {
        let textRequest = VNRecognizeTextRequest()
        // .accurate is slower than .fast, but a wrong character costs more than a moment's wait.
        textRequest.recognitionLevel = .accurate
        textRequest.usesLanguageCorrection = true
        textRequest.automaticallyDetectsLanguage = true

        let qrRequest = VNDetectBarcodesRequest()
        qrRequest.symbologies = [.qr]

        // Running both together means the user never has to choose "text" or "QR" first.
        try VNImageRequestHandler(url: url).perform([textRequest, qrRequest])

        // Vision offers several guesses per line, best first. We only want the best.
        let lines = (textRequest.results ?? []).compactMap { $0.topCandidates(1).first?.string }
        let codes = (qrRequest.results ?? []).compactMap { $0.payloadStringValue }

        let text = lines.joined(separator: keepLineBreaks ? "\n" : " ")
        // QR contents always get their own line so a web address stays usable.
        return ([text] + codes).filter { !$0.isEmpty }.joined(separator: "\n")
    }
}
