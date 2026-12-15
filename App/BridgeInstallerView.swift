import SwiftUI
import FocusCore
import UIKit

struct BridgeInstallerView: View {
    @Binding var shortcutName: String
    @AppStorage("StrawFocus.bridgeImportLink") private var customLink = ""
    @AppStorage("StrawFocus.bridgeExpectedToken") private var expectedToken = ""
    @State private var publishedURL: URL?
    @State private var loading = false
    @State private var message = ""
    @State private var showHelp = false
    @State private var shareDefault = false
    @AppStorage("StrawFocus.defaultFileOffered.v1") private var defaultFileOffered = false
    private var signedDefault: URL? {
        Bundle.main.url(forResource: "StrawFocus Bridge", withExtension: "shortcut", subdirectory: "BridgeResources")
    }
    private var unsignedDefault: URL? {
        Bundle.main.url(forResource: "StrawFocus Bridge.unsigned", withExtension: "shortcut", subdirectory: "BridgeResources")
    }
    @Environment(\.openURL) private var openURL
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    private var candidate: URL? {
        customLink.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? publishedURL : BridgeInstallation.shareURL(customLink)
    }
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Label("StrawFocus Bridge", systemImage: "arrow.triangle.2.circlepath").font(.headline)
                    Text("優先使用 App 內建的預設捷徑文件，不需要自行組裝。Apple 仍要求確認匯入與首次權限授權。")
                    if let signedDefault {
                        Button { shareDefault = true } label: { Label("加入內建預設捷徑", systemImage: "square.and.arrow.down") }
                        ShareLink(item: signedDefault) { Label("另存已簽署候選文件", systemImage: "folder") }
                        Text("在系統分享介面開啟捷徑，或儲存到檔案後點選開啟。匯入時確認各模式的對應選項，再進行橋接驗證。").font(.caption)
                    } else {
                        Label("此建置尚未包含 Apple 簽署文件", systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
                        if let unsignedDefault {
                            ShareLink(item: unsignedDefault) { Label("匯出內建未簽署模板（開發用途）", systemImage: "doc") }
                            Text("未簽署模板不能直接加入 iOS，須在 Mac 簽署並確認動作可用。").font(.caption)
                        }
                    }
                    Divider()
                    Text("Apple iCloud 共享連結（備援）").font(.subheadline)
                    if loading { ProgressView("讀取官方發布來源") }
                    Button("匯入橋接捷徑") {
                        guard let url = candidate else { return }
                        openURL(url) { accepted in
                            if !accepted { message = "無法開啟 Apple 匯入頁面。" }
                        }
                    }.disabled(candidate == nil || loading)
                    if candidate == nil && !loading {
                        Text("尚無有效的已分享捷徑。請貼上已建立的 iCloud 捷徑連結；不能匯入未簽署的草稿。").foregroundStyle(.secondary)
                    }
                    TextField("自訂 iCloud 捷徑連結（選填）", text: $customLink)
                        .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                    if !customLink.isEmpty && BridgeInstallation.shareURL(customLink) == nil {
                        Text("請輸入 Apple iCloud 的有效捷徑分享網址。").foregroundStyle(.red)
                    }
                    Button("重新取得發布來源") { Task { await loadCatalog() } }.disabled(loading)
                    if let url = URL(string: "shortcuts://") { Link("開啟捷徑 App", destination: url) }
                } header: { Text("1. 匯入") }
                Section {
                    TextField("已匯入的捷徑名稱", text: $shortcutName)
                    Button("驗證橋接（不切換專注模式）") {
                        let token = UUID().uuidString.lowercased()
                        guard let url = BridgeInstallation.launchURL(name: shortcutName, input: "verify:" + token) else { return }
                        expectedToken = token
                        message = "等待捷徑回報，返回 StrawFocus 後可檢查結果。"
                        openURL(url) { accepted in
                            if !accepted { message = "無法啟動捷徑，請確認名稱與安裝狀態。" }
                        }
                    }
                    TimelineView(.periodic(from: .now, by: 1)) { _ in
                        let state = NativeSyncStore.load()
                        let confirmed = !expectedToken.isEmpty && state.lastVerificationToken == expectedToken
                        if confirmed {
                            Label("橋接讀取驗證成功", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                            if let date = state.lastVerificationAt { Text(date.formatted()).font(.caption) }
                            Text("此驗證不代表系統切換或個人自動化已配置。").font(.caption).foregroundStyle(.secondary)
                        } else {
                            Label("尚未驗證", systemImage: "exclamationmark.circle").foregroundStyle(.orange)
                        }
                    }
                    if !message.isEmpty { Text(message).font(.caption).foregroundStyle(.secondary) }
                } header: { Text("2. 驗證") }
                Section {
                    Text("首次仍須在 iOS 捷徑建立原生模式開／關與時間個人自動化，分別傳入 native / schedule。App 本身會傳入 app。")
                    Button(showHelp ? "隱藏手動設定" : "顯示備援設定") { showHelp.toggle() }
                    if showHelp {
                        Text("捷徑輸入 → 取得目前專注模式名稱（無模式傳 __OFF__）→ Handle Focus Bridge Event（輸入原樣傳入，包含 verify:）→ 若 __NO_CHANGE__ 不切換；若 __OFF__ 關閉目前模式；其他依名稱匹配 Set Focus → 重新取得並 Report Native Focus。")
                    }
                } header: { Text("3. 系統觸發器") }
            }
            .navigationTitle("橋接安裝")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } } }
            .sheet(isPresented: $shareDefault) {
                if let signedDefault { ShortcutFileShare(url: signedDefault) }
            }
            .task {
                if signedDefault != nil && !defaultFileOffered && NativeSyncStore.load().lastVerificationAt == nil {
                    defaultFileOffered = true
                    shareDefault = true
                }
                await loadCatalog()
            }
        }
    }
    @MainActor private func loadCatalog() async {
        guard !loading else { return }
        loading = true
        defer { loading = false }
        do {
            var request = URLRequest(url: BridgeInstallation.catalogURL)
            request.cachePolicy = .reloadIgnoringLocalCacheData
            request.timeoutInterval = 15
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200, data.count <= 65536 else {
                message = "發布來源暫時不可用。"
                return
            }
            let catalog = try JSONDecoder().decode(BridgeInstallCatalog.self, from: data)
            publishedURL = catalog.validatedURL
            if publishedURL == nil { message = "發布來源尚未提供已分享的橋接捷徑。" }
        } catch {
            message = "無法取得發布來源，可改用已分享的 iCloud 連結。"
        }
    }
}

private struct ShortcutFileShare: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [url], applicationActivities: nil)
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
