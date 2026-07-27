import Foundation

enum ArithmeticOperation: String, Codable, CaseIterable, Identifiable {
    case addition, subtraction, multiplication, division
    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .addition: return "+"
        case .subtraction: return "−"
        case .multiplication: return "×"
        case .division: return "÷"
        }
    }
}

struct ArithmeticProblem: Identifiable, Codable, Equatable {
    let id: UUID
    let left: Int
    let right: Int
    let operation: ArithmeticOperation
    let answer: Int
    let remainder: Int?

    init(id: UUID = UUID(), left: Int, right: Int, operation: ArithmeticOperation, answer: Int, remainder: Int? = nil) {
        self.id = id
        self.left = left
        self.right = right
        self.operation = operation
        self.answer = answer
        self.remainder = remainder
    }

    var displayText: String { "\(left) \(operation.symbol) \(right) =" }
}
