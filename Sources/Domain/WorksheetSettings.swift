import Foundation

enum DivisionMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case exact, withRemainder
    var id: String { rawValue }
}

struct WorksheetSettings: Codable, Equatable, Sendable {
    var grade: Int = 4
    var operation: ArithmeticOperation = .addition
    var questionCount: Int = 10
    var minValue: Int = 1
    var maxValue: Int = 100
    var allowsNegativeAnswer: Bool = false
    var divisionMode: DivisionMode = .exact
    var includesCarry: Bool? = nil
    var studentName: String = ""
    var title: String = "今日の自主学習"
}

enum WorksheetGenerationError: Error, Equatable, Sendable {
    case invalidGrade
    case unsupportedQuestionCount
    case invalidValueRange
    case impossibleOperationCondition
}

enum WorksheetSettingsValidator {
    static func validate(_ settings: WorksheetSettings) throws {
        guard (1...6).contains(settings.grade) else {
            throw WorksheetGenerationError.invalidGrade
        }

        guard [5, 10, 20, 30].contains(settings.questionCount) else {
            throw WorksheetGenerationError.unsupportedQuestionCount
        }

        guard settings.minValue >= 0, settings.minValue <= settings.maxValue else {
            throw WorksheetGenerationError.invalidValueRange
        }
    }
}
