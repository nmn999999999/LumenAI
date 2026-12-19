import CoreImage
import Vision

enum GuideReader {
    static func read(_ image: CIImage, for goal: GuideGoal) -> GuideStep {
        let scale = min(1, 720 / image.extent.width, 1500 / image.extent.height)
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = ["zh-Hans", "en-US"]
        request.usesLanguageCorrection = false
        request.regionOfInterest = CGRect(x: 0, y: 0, width: 1, height: 0.94)
        do {
            let scaled = image.transformed(by: .init(scaleX: scale, y: scale))
            try VNImageRequestHandler(ciImage: scaled, options: [:]).perform([request])
            let lines = (request.results ?? []).compactMap { observation -> String? in
                guard let best = observation.topCandidates(1).first, best.confidence >= 0.45 else { return nil }
                return best.string
            }
            return goal.recognize(lines)
        } catch { return .unavailable }
    }
}
