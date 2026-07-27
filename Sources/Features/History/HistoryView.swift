import SwiftUI
import SwiftData

struct HistoryView: View {
    @Query(sort: \WorksheetHistoryEntity.createdAt, order: .reverse) private var histories: [WorksheetHistoryEntity]

    var body: some View {
        NavigationStack {
            List(histories) { item in
                VStack(alignment: .leading) {
                    Text(item.title)
                    Text(item.createdAt, style: .date).font(.caption).foregroundStyle(.secondary)
                }
            }
            .overlay { if histories.isEmpty { ContentUnavailableView("履歴はありません", systemImage: "clock") } }
            .navigationTitle("履歴")
        }
    }
}
