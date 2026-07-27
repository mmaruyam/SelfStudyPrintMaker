import Foundation
import SwiftData

@Model
final class WorksheetHistoryEntity {
    @Attribute(.unique) var id: UUID
    var createdAt: Date
    var title: String
    var settingsJSON: Data
    var problemsJSON: Data

    init(id: UUID = UUID(), createdAt: Date = .now, title: String, settingsJSON: Data, problemsJSON: Data) {
        self.id = id
        self.createdAt = createdAt
        self.title = title
        self.settingsJSON = settingsJSON
        self.problemsJSON = problemsJSON
    }
}
