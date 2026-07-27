import SwiftUI

struct HomeView: View {
    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Image(systemName: "pencil.and.list.clipboard")
                    .font(.system(size: 56))
                Text("自主学習プリントを作る")
                    .font(.title2.bold())
                NavigationLink("新しく作る") {
                    WorksheetGeneratorView()
                }
                .buttonStyle(.borderedProminent)
            }
            .padding()
            .navigationTitle("じがくプリント")
        }
    }
}
