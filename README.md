# StrawFocus v0.1.0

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

## 捷徑執行層

1. 在 iOS 設定建立與規則名稱相同的專注模式。
2. 建立捷徑，加入 StrawFocus 的 Calculate Focus 動作。
3. 依回傳文字以 If 分支選擇系統「設定專注模式」動作；__OFF__ 表示需要關閉模式。
4. 建立時間個人自動化，例如 08:00 / 20:00，立即執行此捷徑。覆寫到期需要對應觸發器，App 無法保證背景準時執行。避免雙向專注關閉自動化循環。

## 限制

App 顯示的是規則計算結果，不是實際系統模式。無公開 API 可直接任意切換所有 Focus，需自行配置捷徑。初版沒有 iCloud、Widget、完整 i18n、地理觸發或事件紀錄。未經 iPhone 真機驗證；任何未簽名 simulator build 均不可在實體 iPhone 直接安裝。
