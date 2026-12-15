# StrawFocus v0.3.0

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

## 原生狀態同步

先在 iOS 設定建立實際專注模式，名稱須與規則一致。所有狀態來自捷徑回報，而非猜測。

### 捷徑一：StrawFocus Sync（只讀）
1. 取得目前專注模式（Get Current Focus）。
2. 若有值，取得該專注模式的「名稱」，傳給 Report Native Focus；若沒有值，傳文字 __OFF__。不要把錯誤當成關閉。
3. 為每個需要追蹤的模式建立「開啟時」與「關閉時」個人自動化，執行此捷徑，選擇立即執行。若切換有短暫中間狀態，加入短暫等待再重新取得目前模式。這個捷徑不切換模式。

### 捷徑二：StrawFocus Apply（執行）
1. 取得目前專注模式名稱（無值傳 __OFF__）。
2. 傳入 Reconcile Focus。結果 __NO_CHANGE__ 則不操作；__OFF__ 則關閉目前模式；其他結果以 If 分支對應到系統「設定專注模式」的具體模式，開啟直到關閉或指定期限。
3. 無論是否操作，都重新取得目前專注模式，傳給 Report Native Focus。
4. 在規則邊界建立時間個人自動化執行 Apply。手動覆寫到期也需觸發（例如指定時間或原生 Focus 到期後的獨立適當觸發），App 不能保證背景準時執行。
5. App 的同步／套用按鈕會以 URL scheme 啟動同名捷徑，可在自動化分頁修改名稱。

避免把所有模式開關事件綁定 Apply，否則可能將手動切換立即覆蓋並造成回授。原生手動狀態會由 Sync 記錄，下一次明確排程事件才套用 StrawFocus 決策。重複套用有 30 秒請求抑制；沒有回報不代表成功。超過五分鐘的最後回報顯示可能過期。模式名稱 __OFF__、__NO_CHANGE__ 為保留值。

## 限制
沒有 Apple 公開 API 可直接列出、修改或切換所有原生 Focus 與排程；不能自動建立個人自動化。首次需手動設定兩個捷徑與觸發器。同步是事件驅動的最後回報，不是連續即時監聽；iOS 可能延遲或不執行自動化。尚未真機驗證。IPA 為未簽名裝置版，需 SideStore 簽名。

## v0.3.0 原生整合
- 安裝即註冊 Calculate Focus 與 Read Focus Filter App Shortcuts，另提供 Report / Reconcile 動作。這些是 App Shortcuts，不是自動建立完整系統捷徑或個人自動化。
- 到設定 → 專注模式 → 選擇模式 → 專注模式過濾條件，加入 StrawFocus 並填寫名稱。每個模式配置一次。App 前景每五秒讀取 SetFocusFilterIntent.current，並在回前景及收到過濾器事件時更新。
- 過濾器標籤獨立於捷徑回報的原生名稱。空值表示無有效配置，不能推斷所有 Focus 已關閉；不會據此自動切換。
- 未加入需要 App Group 簽名的背景 App Intents extension；背景仍依靠 v0.2 的個人自動化回報，不能保證常駐、毫秒級同步或自動同步系統排程。SideStore 真機驗證仍需進行。
