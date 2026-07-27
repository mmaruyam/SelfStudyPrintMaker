import Foundation
import UIKit

struct WorksheetPDFRenderer {
    func render(title: String, problems: [ArithmeticProblem], includeAnswers: Bool) -> Data {
        let pageRect = CGRect(x: 0, y: 0, width: 595.2, height: 841.8)
        let renderer = UIGraphicsPDFRenderer(bounds: pageRect)
        return renderer.pdfData { context in
            context.beginPage()
            let titleAttributes: [NSAttributedString.Key: Any] = [.font: UIFont.boldSystemFont(ofSize: 22)]
            title.draw(at: CGPoint(x: 48, y: 40), withAttributes: titleAttributes)
            let bodyAttributes: [NSAttributedString.Key: Any] = [.font: UIFont.monospacedSystemFont(ofSize: 18, weight: .regular)]
            for (index, problem) in problems.enumerated() {
                let column = index / 15
                let row = index % 15
                let suffix = includeAnswers ? " \(problem.answer)" : ""
                let text = "\(index + 1). \(problem.displayText)\(suffix)"
                text.draw(at: CGPoint(x: 48 + CGFloat(column) * 260, y: 100 + CGFloat(row) * 42), withAttributes: bodyAttributes)
            }
        }
    }
}
