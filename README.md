# StrawFocus v0.4.0

iOS 17+ 專注模式排程規則管理器。SwiftUI、Swift 6、App Intents。

- 排程增修刪、星期、跨日、優先權、全天規則
- 手動覆寫期限、預設備援模式、本機保存
- Calculate Focus 捷徑動作：回傳目標模式名稱，無模式回傳 __OFF__

## 建置

macOS + Xcode 16+：

    brew install xcodegen
    swift test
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
