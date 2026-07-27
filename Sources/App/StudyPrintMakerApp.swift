import SwiftUI
import SwiftData

@main
struct StudyPrintMakerApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(for: WorksheetHistoryEntity.self)
    }
}
