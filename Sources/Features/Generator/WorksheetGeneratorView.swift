import SwiftUI

struct WorksheetGeneratorView: View {
    @State private var settings = WorksheetSettings()

    var body: some View {
        Form {
            Section("問題") {
                Picker("計算", selection: $settings.operation) {
                    ForEach(ArithmeticOperation.allCases) { operation in
                        Text(operation.symbol).tag(operation)
                    }
                }
                Stepper("問題数: \(settings.questionCount)", value: $settings.questionCount, in: 5...30, step: 5)
            }
            Section {
                Button("プレビューを作る") { }
                    .frame(maxWidth: .infinity)
            }
        }
        .navigationTitle("条件設定")
    }
}
