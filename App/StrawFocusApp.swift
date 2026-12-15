import SwiftUI
import FocusCore

@main struct StrawFocusApp: App {
    var body: some Scene { WindowGroup { Dashboard() } }
}

struct Dashboard: View {
    @State private var config = ConfigStore.load()
    @State private var editing: Rule?
    @State private var error: String?
    @State private var selectedMode = "勿擾"
    @State private var duration = 60
    @State private var liveFilterLabel: String?
    @State private var filterCheckedAt: Date?
    @State private var filterReadFailed = false
    @AppStorage("StrawFocus.bridgeShortcut") private var bridgeShortcut = "StrawFocus Bridge"
    @State private var foregroundTarget: String?
    @AppStorage("StrawFocus.bridgeSetupOffered.v2") private var setupOffered = false
    @State private var showingBridgeInstaller = false
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    private var modes: [String] { Array(Set(config.rules.map(\.mode) + ["個人", "勿擾", "睡眠", "學校"])).sorted() }
    var body: some View {
        TabView {
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        TimelineView(.periodic(from: .now, by: 3)) { context in
                            let decision = NativeSyncStore.load().effectiveDecision(config, at: context.date)
                            VStack(spacing: 14) {
                                NativeStatusCard(state: NativeSyncStore.load(), desired: decision.mode, now: context.date)
                                Divider()
                                VStack(spacing: 5) {
                                    Text("原生 Focus Filter（前景自動更新）").font(.subheadline)
                                    Text(liveFilterLabel ?? (filterReadFailed ? "無法讀取" : "未配置或無有效過濾器")).font(.headline)
                                    if let time = filterCheckedAt {
                                        Text(time.formatted(date: .omitted, time: .standard)).font(.caption).foregroundStyle(.secondary)
                                    }
                                    Text("此名稱是系統過濾器內自訂的標籤；沒有標籤不代表專注已關閉。").font(.caption).foregroundStyle(.secondary)
                                }
                                Divider()
                                Text("排程目標").font(.subheadline).foregroundStyle(.secondary)
                                Image(systemName: "moon.circle.fill").font(.system(size: 76)).foregroundStyle(.blue)
                                Text(decision.mode ?? "關閉").font(.largeTitle.bold())
                                Text(decision.source == "manual" ? "手動覆寫" : decision.source == "schedule" ? "排程接管" : decision.source == "off" ? "未啟用" : "預設備援").font(.subheadline).foregroundStyle(.secondary)
                                Text("排程目標不代表系統已切換").font(.caption).foregroundStyle(.secondary)
                            }.frame(maxWidth: .infinity).padding(26).background(.thinMaterial, in: RoundedRectangle(cornerRadius: 28))
                        }
                        HStack {
                            Button { runBridge(.observe) } label: { Label("同步原生狀態", systemImage: "arrow.clockwise") }.buttonStyle(.bordered)
                            Button { runBridge(.app) } label: { Label("套用排程", systemImage: "arrow.triangle.2.circlepath") }.buttonStyle(.borderedProminent)
                        }
                        Text("快速覆寫").font(.title3.bold())
                        Picker("模式", selection: $selectedMode) { ForEach(modes, id: \.self) { Text($0).tag($0) } }.pickerStyle(.menu)
                        Picker("有效期間", selection: $duration) { Text("15 分鐘").tag(15); Text("1 小時").tag(60); Text("2 小時").tag(120) }.pickerStyle(.segmented)
                        Button { config.override = Override(mode: selectedMode, until: .now.addingTimeInterval(Double(duration * 60))); if persist() { runBridge(.app) } } label: { Label("啟用手動覆寫", systemImage: "bolt.fill").frame(maxWidth: .infinity) }.buttonStyle(.borderedProminent)
                        Button("恢復自動排程") { config.override = nil; if persist() { runBridge(.app) } }.buttonStyle(.bordered)
                        Text("App、原生模式與時間事件共用同一橋接捷徑。").font(.footnote).foregroundStyle(.secondary)
                    }.padding()
                }.navigationTitle("StrawFocus")
            }.tabItem { Label("首頁", systemImage: "house") }
            NavigationStack {
                List {
                    Section("排程") {
                        ForEach(config.rules) { rule in
                            Button { editing = rule } label: {
                                HStack { VStack(alignment: .leading) { Text(rule.mode).font(.headline); Text("\(clock(rule.start)) – \(clock(rule.end)) · P\(rule.priority)").font(.caption).foregroundStyle(.secondary) }; Spacer(); Image(systemName: rule.enabled ? "checkmark.circle.fill" : "circle").foregroundStyle(rule.enabled ? Color.blue : Color.secondary) }.foregroundStyle(.primary)
                            }
                        }.onDelete { offsets in config.rules.remove(atOffsets: offsets); persist() }
                    }
                    Section("預設備援") {
                        Toggle("啟用預設模式", isOn: Binding(get: { config.fallback != nil }, set: { config.fallback = $0 ? "勿擾" : nil; persist() }))
                        if config.fallback != nil { TextField("預設模式名稱", text: Binding(get: { config.fallback ?? "" }, set: { config.fallback = $0; persist() })) }
                        Toggle("關閉上層時恢復有效排程", isOn: Binding(get: { config.restoreScheduleOnClose == true }, set: { config.restoreScheduleOnClose = $0; persist() }))
                        Text("關閉此選項時，上層模式關閉後回到預設備援，直到下一次排程事件或手動套用。").font(.caption)
                        Button("套用 24 小時勿擾基底") { config.fallback = "勿擾"; config.restoreScheduleOnClose = false; config.override = nil; if persist() { runBridge(.app) } }
                    }
                }.navigationTitle("排程").toolbar { Button { editing = Rule(mode: "自訂", start: 480, end: 1200) } label: { Image(systemName: "plus") } }
            }.tabItem { Label("排程", systemImage: "calendar") }
            NavigationStack {
                List {
                    Section("原生專注過濾器") {
                        Text("設定 → 專注模式 → 選擇模式 → 專注模式過濾條件 → 加入 StrawFocus，填寫該模式名稱。每個模式設定一次。")
                        Text("前景每 5 秒讀取系統目前的 StrawFocus 過濾器，回到 App 時立即更新。背景完整狀態仍使用個人自動化。")
                        Button("立即重新讀取") { Task { await refreshFilter() } }
                    }
                    Section("單一橋接捷徑") {
                        Button { showingBridgeInstaller = true } label: { Label("匯入／驗證橋接捷徑", systemImage: "square.and.arrow.down") }
                        TextField("捷徑名稱", text: $bridgeShortcut)
                        Text("優先匯入內建 StrawFocus Bridge，若不可用則手動建立：接收捷徑輸入 → 取得目前專注模式名稱（無值傳 __OFF__）→ Handle Focus Bridge Event → 設定目標模式 → 重新取得並 Report Native Focus。__NO_CHANGE__ 不切換。")
                        LabeledContent("App 切換", value: "app · 自動呼叫")
                        LabeledContent("原生模式開啟／關閉", value: "native")
                        LabeledContent("排程時間到", value: "schedule")
                        LabeledContent("只讀同步", value: "observe")
                        Text("原生開啟尊重手動選擇；關閉時依備援政策恢復勿擾或有效排程。原生事件先短暫等待再讀取，避免切換中間狀態。")
                        Text("每個原生模式的開／關事件設定立即執行，輸入 native；每個下列時間設定立即執行，輸入 schedule。")
                        if let create = URL(string: "shortcuts://create-shortcut") { Link("建立橋接捷徑", destination: create) }
                        if let url = URL(string: "shortcuts://") { Link("開啟捷徑", destination: url) }
                    }
                    Section("所需時間觸發器") {
                        let boundaries = BridgeSchedule.boundaries(config)
                        if boundaries.isEmpty { Text("沒有固定時間觸發器") }
                        ForEach(boundaries) { boundary in
                            LabeledContent(clock(boundary.minute), value: boundary.days.sorted().map { Calendar.current.shortWeekdaySymbols[$0 - 1] }.joined(separator: "、"))
                        }
                        Text("修改排程後需同步更新 iOS 的個人自動化。App 在持續前景時亦會偵測排程目標變化；背景由系統自動化負責。")
                        if let expiry = config.override?.until, expiry > .now {
                            LabeledContent("覆寫到期", value: expiry.formatted(date: .abbreviated, time: .shortened))
                            Text("覆寫到期須配置對應觸發或於前景執行；亦可讓 Set Focus 使用指定結束時間。")
                        }
                    }
                    Section("版本") { LabeledContent("StrawFocus", value: "0.7.0"); Text("規則儲存在本機，不需伺服器。") }
                }.navigationTitle("自動化")
            }.tabItem { Label("自動化", systemImage: "bolt") }
        }.onAppear {
            if !setupOffered {
                setupOffered = true
                if NativeSyncStore.load().lastVerificationAt == nil { showingBridgeInstaller = true }
            }
        }.sheet(isPresented: $showingBridgeInstaller) {
            BridgeInstallerView(shortcutName: $bridgeShortcut)
        }.sheet(item: $editing) { rule in
            RuleEditor(rule: rule) { saved in
                if let i = config.rules.firstIndex(where: { $0.id == saved.id }) { config.rules[i] = saved } else { config.rules.append(saved) }; persist(); editing = nil
            }
        }.onChange(of: scenePhase) { _, phase in if phase == .active { config = ConfigStore.load() } }
        .task(id: scenePhase) {
            guard scenePhase == .active else { return }
            foregroundTarget = FocusWire.encode(FocusEngine.resolve(config).mode)
            while !Task.isCancelled {
                let target = FocusWire.encode(FocusEngine.resolve(config).mode)
                if let previous = foregroundTarget, previous != target {
                    foregroundTarget = target
                    runBridge(.schedule)
                }
                await refreshFilter()
                do { try await Task.sleep(for: .seconds(5)) } catch { return }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .strawFocusFilterChanged)) { _ in
            if scenePhase == .active { Task { await refreshFilter() } }
        }
        .alert("儲存失敗", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) { Button("確定") { error = nil } } message: { Text(error ?? "") }
    }
    @MainActor private func refreshFilter() async {
        do {
            let current = try await StrawFocusFilter.current
            guard !Task.isCancelled else { return }
            let label = current.modeLabel?.trimmingCharacters(in: .whitespacesAndNewlines)
            liveFilterLabel = label?.isEmpty == false ? label : nil
            filterReadFailed = false
            filterCheckedAt = .now
        } catch {
            guard !Task.isCancelled else { return }
            liveFilterLabel = nil
            filterReadFailed = true
            filterCheckedAt = nil
        }
    }
    private func runBridge(_ trigger: BridgeTrigger) {
        if let url = BridgeInstallation.launchURL(name: bridgeShortcut, input: trigger.rawValue) { openURL(url) }
    }
    @discardableResult private func persist() -> Bool {
        do {
            try ConfigStore.save(config)
            foregroundTarget = FocusWire.encode(FocusEngine.resolve(config).mode)
            return true
        } catch { self.error = error.localizedDescription; return false }
    }
    private func clock(_ m: Int) -> String { String(format: "%02d:%02d", m / 60, m % 60) }
}
struct RuleEditor: View {
    @State var rule: Rule
    let save: (Rule) -> Void
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            Form {
                TextField("模式名稱", text: $rule.mode)
                Toggle("啟用", isOn: $rule.enabled)
                DatePicker("開始", selection: timeBinding(\.start), displayedComponents: .hourAndMinute)
                DatePicker("結束", selection: timeBinding(\.end), displayedComponents: .hourAndMinute)
                Text("開始與結束相同代表全天；結束早於開始代表跨日。").font(.caption)
                Stepper("優先權：\(rule.priority)", value: $rule.priority, in: 0...100)
                Section("重複日期") {
                    ForEach(1...7, id: \.self) { day in
                        Toggle(Calendar.current.weekdaySymbols[day - 1], isOn: Binding(get: { rule.days.contains(day) }, set: { if $0 { rule.days.insert(day) } else { rule.days.remove(day) } }))
                    }
                }
            }.navigationTitle("編輯排程").toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("儲存") { save(rule) }.disabled(!FocusWire.validName(rule.mode) || rule.days.isEmpty) }
            }
        }
    }
    private func timeBinding(_ key: WritableKeyPath<Rule, Int>) -> Binding<Date> {
        Binding(get: { let m = rule[keyPath: key]; return Calendar.current.date(bySettingHour: m / 60, minute: m % 60, second: 0, of: .now) ?? .now }, set: { date in let c = Calendar.current.dateComponents([.hour,.minute], from: date); rule[keyPath: key] = (c.hour ?? 0) * 60 + (c.minute ?? 0) })
    }
}

struct NativeStatusCard: View {
    let state: SyncState
    let desired: String?
    let now: Date
    var body: some View {
        VStack(spacing: 8) {
            Text("iOS 原生專注模式（最後回報）").font(.subheadline).foregroundStyle(.secondary)
            if let observation = state.observation {
                Text(observation.mode ?? "關閉").font(.title.bold())
                Text(observation.observedAt.formatted(date: .abbreviated, time: .standard)).font(.caption).foregroundStyle(.secondary)
                if observation.isStale(at: now) {
                    Label("狀態可能已過期，請重新同步", systemImage: "clock.badge.exclamationmark").foregroundStyle(.orange).font(.caption)
                } else if observation.mode == desired {
                    Label("最後回報與排程一致", systemImage: "checkmark.circle").foregroundStyle(.green).font(.caption)
                } else {
                    Label("最後回報與排程不同", systemImage: "exclamationmark.circle").foregroundStyle(.orange).font(.caption)
                }
            } else {
                Text("尚未同步").font(.title2.bold())
                Text("請先設定並執行同步捷徑").font(.caption).foregroundStyle(.secondary)
            }
            if let trigger = state.lastTrigger {
                Text("最後橋接事件：\(trigger.rawValue)").font(.caption).foregroundStyle(.secondary)
            }
            if let pending = state.pending {
                Text(now.timeIntervalSince(pending.requestedAt) >= 30 ? "未確認切換：請檢查捷徑後重試" : "等待系統回報切換結果").font(.caption).foregroundStyle(.orange)
            }
        }.frame(maxWidth: .infinity)
    }
}
