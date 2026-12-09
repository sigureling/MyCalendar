import SwiftUI

struct PreferencesActions {
    var revealDataFile: () -> Void
    var resetWindowSize: () -> Void
}

struct BirthdayRow: Identifiable {
    let id = UUID()
    var text: String
}

struct PreferencesView: View {
    @ObservedObject var store: DataStore
    let actions: PreferencesActions

    @State private var referenceDate: Date
    @State private var autoStart: Bool
    @State private var autoStartNote: String?
    @State private var birthdayRows: [BirthdayRow]

    init(store: DataStore, actions: PreferencesActions) {
        self.store = store
        self.actions = actions
        let reference = store.data.settings.referenceDate
        _referenceDate = State(initialValue: reference.flatMap(Dates.date(fromKey:)) ?? Dates.startOfDay(Date()))
        _autoStart = State(initialValue: AutoStart.isEnabled)
        _birthdayRows = State(initialValue: store.data.birthdays.map { BirthdayRow(text: Birthdays.line($0)) })
    }

    var body: some View {
        Form {
            Section("日历") {
                Toggle("显示周数", isOn: Binding(get: { store.data.settings.referenceDate != nil },
                    set: { store.setReferenceDate($0 ? referenceDate : nil) }
                ))
                if store.data.settings.referenceDate != nil {
                    DatePicker("基准日期", selection: $referenceDate, displayedComponents: [.date])
                        .onChange(of: referenceDate) { _, date in store.setReferenceDate(date) }
                }
            }

            Section("生日") {
                ForEach($birthdayRows) { $row in
                    HStack(spacing: 6) {
                        TextField("金银花 7月18日", text: $row.text).textFieldStyle(.plain).labelsHidden()
                            .onChange(of: row.text) { _, _ in commitBirthdays() }
                        Button {
                            birthdayRows.removeAll { $0.id == row.id }
                            commitBirthdays()
                        } label: {
                            Image(systemName: "minus.circle.fill").foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain).help("删除这位生日")
                    }
                }
                Button {
                    birthdayRows.append(BirthdayRow(text: ""))
                } label: {
                    Label("添加生日", systemImage: "plus")
                }
            }

            Section("系统") {
                Toggle("开机自动启动", isOn: Binding(get: { autoStart }, set: { setAutoStart($0) } ))
                if let note = autoStartNote {
                    Text(note).font(.caption).foregroundStyle(.secondary)
                }
            }

            Section("维护") {
                Button("在 Finder 中显示数据文件") { actions.revealDataFile() }
                Button("恢复默认尺寸") { actions.resetWindowSize() }
            }
        }
        .formStyle(.grouped).frame(width: 440)
    }

    private func commitBirthdays() {
        store.setBirthdays(Birthdays.parse(birthdayRows.map(\.text).joined(separator: "\n")))
    }

    private func setAutoStart(_ on: Bool) {
        if let error = AutoStart.set(on) {
            autoStartNote = "设置失败：\(error)"
        } else if AutoStart.needsApproval {
            autoStartNote = "需要在 系统设置 → 通用 → 登录项 中允许后才能生效"
        } else {
            autoStartNote = nil
        }
        autoStart = AutoStart.isEnabled
    }
}
