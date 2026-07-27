import Foundation

struct WorksheetDocument: Identifiable, Codable, Equatable, Sendable {
    let id: UUID
    let createdAt: Date
    let settings: WorksheetSettings
    let problems: [ArithmeticProblem]
}

struct WorksheetDocumentMetadata: Sendable {
    let id: UUID
    let createdAt: Date
}
