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
    @Environment(\.scenePhase) private var scenePhase
    private var modes: [String] { Array(Set(config.rules.map(\.mode) + ["個人", "勿擾", "睡眠", "學校"])).sorted() }
    var body: some View {
        TabView {
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        TimelineView(.periodic(from: .now, by: 30)) { context in
                            let decision = FocusEngine.resolve(config, at: context.date)
                            VStack(spacing: 14) {
                                Text("建議專注模式").font(.subheadline).foregroundStyle(.secondary)
                                Image(systemName: "moon.circle.fill").font(.system(size: 76)).foregroundStyle(.blue)
                                Text(decision.mode ?? "關閉").font(.largeTitle.bold())
                                Text(decision.source == "manual" ? "手動覆寫" : decision.source == "schedule" ? "排程接管" : decision.source == "off" ? "未啟用" : "預設備援").font(.subheadline).foregroundStyle(.secondary)
                                Text("此為計算結果，非系統目前狀態").font(.caption).foregroundStyle(.secondary)
                            }.frame(maxWidth: .infinity).padding(26).background(.thinMaterial, in: RoundedRectangle(cornerRadius: 28))
                        }
                        Text("快速覆寫").font(.title3.bold())
                        Picker("模式", selection: $selectedMode) { ForEach(modes, id: \.self) { Text($0).tag($0) } }.pickerStyle(.menu)
                        Picker("有效期間", selection: $duration) { Text("15 分鐘").tag(15); Text("1 小時").tag(60); Text("2 小時").tag(120) }.pickerStyle(.segmented)
                        Button { config.override = Override(mode: selectedMode, until: .now.addingTimeInterval(Double(duration * 60))); persist() } label: { Label("啟用手動覆寫", systemImage: "bolt.fill").frame(maxWidth: .infinity) }.buttonStyle(.borderedProminent)
                        Button("恢復自動排程") { config.override = nil; persist() }.buttonStyle(.bordered)
                        Text("系統切換需由捷徑的「設定專注模式」動作執行。").font(.footnote).foregroundStyle(.secondary)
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
                        Toggle("啟用預設模式", isOn: Binding(get: { config.fallback != nil }, set: { config.fallback = $0 ? "個人" : nil; persist() }))
                        if config.fallback != nil { TextField("預設模式名稱", text: Binding(get: { config.fallback ?? "" }, set: { config.fallback = $0; persist() })) }
                    }
                }.navigationTitle("排程").toolbar { Button { editing = Rule(mode: "自訂", start: 480, end: 1200) } label: { Image(systemName: "plus") } }
            }.tabItem { Label("排程", systemImage: "calendar") }
            NavigationStack {
                List {
                    Section("Apple 捷徑") {
                        Text("1. 建立個人自動化：08:00、20:00 或其他規則邊界。")
                        Text("2. 新增 StrawFocus 的 Calculate Focus 動作。")
                        Text("3. 依回傳模式名稱分支，使用系統的「設定專注模式」動作。")
                        Text("4. 設為立即執行。若使用專注關閉事件，請避免雙向觸發循環。")
                        if let url = URL(string: "shortcuts://") { Link("開啟捷徑", destination: url) }
                    }
                    Section("版本") { LabeledContent("StrawFocus", value: "0.1.0"); Text("規則儲存在本機，不需伺服器。") }
                }.navigationTitle("自動化")
            }.tabItem { Label("自動化", systemImage: "bolt") }
        }.sheet(item: $editing) { rule in
            RuleEditor(rule: rule) { saved in
                if let i = config.rules.firstIndex(where: { $0.id == saved.id }) { config.rules[i] = saved } else { config.rules.append(saved) }; persist(); editing = nil
            }
        }.onChange(of: scenePhase) { _, phase in if phase == .active { config = ConfigStore.load() } }
        .alert("儲存失敗", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) { Button("確定") { error = nil } } message: { Text(error ?? "") }
    }
    private func persist() { do { try ConfigStore.save(config) } catch { self.error = error.localizedDescription } }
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
                ToolbarItem(placement: .confirmationAction) { Button("儲存") { save(rule) }.disabled(rule.mode.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || rule.days.isEmpty) }
            }
        }
    }
    private func timeBinding(_ key: WritableKeyPath<Rule, Int>) -> Binding<Date> {
        Binding(get: { let m = rule[keyPath: key]; return Calendar.current.date(bySettingHour: m / 60, minute: m % 60, second: 0, of: .now) ?? .now }, set: { date in let c = Calendar.current.dateComponents([.hour,.minute], from: date); rule[keyPath: key] = (c.hour ?? 0) * 60 + (c.minute ?? 0) })
    }
}
