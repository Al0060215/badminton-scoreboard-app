import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @StateObject private var store = ScoreboardStore()

    var body: some View {
        NavigationStack {
            NativeScoreboardRootView(store: store)
        }
        .toolbar(.hidden, for: .navigationBar)
        .fileImporter(
            isPresented: $store.isImportingBackup,
            allowedContentTypes: [.json, .plainText, .data],
            allowsMultipleSelection: false,
            onCompletion: store.handleImport
        )
        .sheet(item: $store.shareSheetItem) { item in
            ShareSheet(items: [item.url])
        }
        .alert(item: $store.notice) { notice in
            Alert(
                title: Text(notice.title),
                message: Text(notice.message),
                dismissButton: .default(Text("确定"))
            )
        }
        .confirmationDialog(
            "确认清空所有历史记录吗？此操作不可撤销。",
            isPresented: $store.isShowingClearHistoryConfirmation,
            titleVisibility: .visible
        ) {
            Button("清空", role: .destructive) {
                store.clearHistory()
            }
            Button("取消", role: .cancel) {
            }
        }
    }
}
