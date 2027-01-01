// Prints the words in a screenshot, so a failed run explains itself in the log:
// swift screen-text.swift step-5.png
import Foundation
import Vision

let request = VNRecognizeTextRequest()
try VNImageRequestHandler(url: URL(fileURLWithPath: CommandLine.arguments[1])).perform([request])
for line in request.results ?? [] {
    print("  |", line.topCandidates(1).first?.string ?? "")
}
