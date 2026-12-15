# StrawFocus v0.7.0

iOS 17+ 專注模式排程規則管理器。SwiftUI、Swift 6、App Intents。

- 排程增修刪、星期、跨日、優先權、全天規則
- 手動覆寫期限、預設備援模式、本機保存
- Calculate Focus 捷徑動作：回傳目標模式名稱，無模式回傳 __OFF__

## 建置

macOS + Xcode 16+：

    brew install xcodegen
    swift test
    bash scripts/prepare_bridge.sh
    xcodegen generate
    open StrawFocus.xcodeproj

在 Xcode 設定 Signing Team 和 Bundle ID 後，以真機或 simulator 建置。

## 單一橋接捷徑（v0.4.0）

建立名為 StrawFocus Bridge 的捷徑（名稱可於 App 自動化分頁調整）。舊 v0.2/v0.3 的 Sync/Apply 個人自動化請停用，避免重複觸發。

1. 接收「捷徑輸入」文字：app / native / schedule / observe。手動執行時若沒有輸入，預設 observe。native 事件先等待約兩秒，讓 iOS 完成模式交接。
2. 取得目前專注模式，若有值讀取名稱，若無值才傳 __OFF__；取得失敗時停止，不當作關閉。
3. 執行 StrawFocus 的 Handle Focus Bridge Event，傳入觸發來源與實際名稱。
4. __NO_CHANGE__ 不執行 Set Focus；__OFF__ 關閉目前模式；其他名稱以 If 對應至已配置的系統專注模式並開啟。若未匹配名稱，停止並顯示錯誤，勿猜測。
5. 重新取得實際模式並執行 Report Native Focus，確認切換結果。

### 三種事件
- app：App 切換、恢復自動或套用按鈕以 shortcuts://run-shortcut 傳入 app，不需額外觸發器。
- native：每個原生模式建立開啟與關閉個人自動化：文字 native → 執行捷徑 StrawFocus Bridge（將文字作為輸入），立即執行。原生開啟尊重手動選擇；原生關閉且沒有正在執行的切換時恢復目前有效排程或預設模式。使用者若希望維持關閉，須停用對應規則與預設備援。30 秒 pending / 5 秒確認保護可降低回授；無法保證 iOS 事件順序。
- schedule：依 App 顯示的時間與星期建立時間自動化：文字 schedule → 執行橋接，立即執行。排程事件重算優先權；App 明確設定的有期限覆寫在到期前優先。App 持續在前景時也會在目標變化後呼叫 schedule；背景需時間自動化。覆寫的任意到期時間需另設觸發，或於 Set Focus 使用對應結束時間。
- observe：只讀同步，不切換。

Focus Filter 仍可選配；其空標籤不代表原生 Focus 已關閉。App Shortcuts 自動註冊動作，不會自動建立完整橋接捷徑或個人自動化。此限制來自公開 iOS API；修改排程需同步調整 iOS 觸發器。尚未完成真機端到端驗證；IPA 為未簽名裝置版，需 SideStore 簽名。

## v0.5.0 匯入與驗證
首次開啟提供橋接安裝畫面，從 sidestore 分支的 bridge-install.json 取得經 Apple 分享的 iCloud 捷徑網址。若未發布有效連結，按鈕停用並可貼上自己的 Apple 共享連結。匯入需要使用者確認，不會靜默建立個人自動化。驗證傳入 verify:<UUID>，橋接必須將捷徑輸入原樣傳到 Handle Focus Bridge Event（不要限制為四種固定值）；此路徑只讀取狀態並回報 token，不改變 Focus。僅在收到同一 token 後顯示讀取驗證成功。

發布者須先在實機完成橋接（上述步驟）、在捷徑 App 分享成 iCloud 連結，測試匯入及全部三種觸發，再更新 sidestore/bridge-install.json 的 iCloudURL。不要使用未經確認的第三方捷徑、捏造連結或未簽署的 plist。Apple 分享與使用者確認是必要條件。v0.5.0 程式碼不包含 Apple 簽署的完整橋接捷徑；目錄初始 iCloudURL 為 null。若 SideStore 重新簽署造成 App Intent 無法識別，需在該裝置重新設定動作並驗證。

## v0.6.0 App 內建預設文件
建置時產生完整的未簽署橋接模板，包含三種事件、只讀驗證、前後原生狀態讀取、目標分支和匯入問題。由 Apple CLI 嘗試簽署，或使用 Shortcuts/StrawFocus Bridge.shortcut 的已簽署匯出檔。CI 驗證模板及 IPA 內的資源；若沒有簽署候選檔，只提供明確標示的未簽署開發模板，不能直接匯入。首次進入安裝引導時，若包含簽署候選檔會自動開啟 iOS 分享介面。使用者仍須確認加入；若分享介面無捷徑選項，可儲存到檔案再開啟。使用者必須確認預設模式綁定（學校為自訂 UUID）、App Intent 識別與三種個人自動化；簽署與真機相容性不是編譯成功即可證明。詳見 Shortcuts/README.md。

## v0.7.0 Native Hybrid

新安裝預設備援為勿擾；既有設定保留，可在排程頁按「套用 24 小時勿擾基底」。原生上層模式關閉且沒有切換進行中時回到備援，維持至下一次 schedule 或 app 事件；可選擇恢復有效排程。手動切換的原生 ON 不直接覆寫；排程事件仍接管。請停用原生 A/B 時間排程，改設捷徑時間自動化。重複或延遲事件、短時間內手動關閉、鎖屏、SideStore 重新簽署仍須真機驗證。個人自動化須由使用者確認配置；未簽署模板不是可安裝捷徑。
