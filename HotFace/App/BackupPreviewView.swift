import SwiftUI

// Sample data stays outside the training store and CloudKit until the flow is reviewed.
struct BackupPreviewView: View {
    private enum SampleState: String, CaseIterable, Identifiable {
        case current, pending, offline, quota, noAccount, accountChanged

        var id: Self { self }

        var title: LocalizedStringKey {
            switch self {
            case .current: "Up to date"
            case .pending: "Backup pending"
            case .offline: "Offline — waiting to retry"
            case .quota: "iCloud storage full"
            case .noAccount: "No iCloud account"
            case .accountChanged: "Account changed"
            }
        }

        var account: String? {
            switch self {
            case .noAccount: nil
            case .accountChanged: "account-b@example.com"
            default: "account-a@example.com"
            }
        }

        var canRestore: Bool { self != .offline && self != .noAccount && self != .accountChanged }
    }

    @Environment(\.dismiss) private var dismiss
    @State private var state = SampleState.current
    @State private var selection: Date?
    @State private var confirmsRestore = false
    @State private var showsResult = false

    private var backups: [Date] {
        guard state != .noAccount && state != .accountChanged else { return [] }
        // Fixed dates keep the prototype and its tests deterministic.
        return [Date(timeIntervalSince1970: 1_795_860_000), Date(timeIntervalSince1970: 1_795_773_600)]
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Label("Sample data only. Nothing is uploaded or restored.", systemImage: "info.circle")
                        .font(.footnote)
                    Picker("Sample state", selection: $state) {
                        ForEach(SampleState.allCases) { sample in Text(sample.title).tag(sample) }
                    }
                    .accessibilityIdentifier("backupSampleState")
                }
                Section {
                    LabeledContent("iCloud account") {
                        if let account = state.account {
                            Text(verbatim: account)
                        } else {
                            Text("Not signed in")
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("iCloud account")
                    .accessibilityValue(state.account.map { Text(verbatim: $0) } ?? Text("Not signed in"))
                    .accessibilityIdentifier("backupAccount")
                    LabeledContent("Backup status") { Text(state.title) }
                    LabeledContent("Last confirmed backup") {
                        if let latest = backups.first {
                            Text(latest, format: .dateTime.year().month().day().hour().minute())
                        } else {
                            Text("No confirmed backup")
                        }
                    }
                    .accessibilityIdentifier("lastConfirmedBackup")
                } header: {
                    Text("iCloud backup")
                } footer: {
                    Text("Training stays available while a backup is pending or unavailable.")
                }
                Section {
                    if backups.isEmpty {
                        Text("No backups for this account").foregroundStyle(.secondary)
                    }
                    ForEach(backups, id: \.self) { date in
                        Button {
                            selection = date
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(date, format: .dateTime.year().month().day().hour().minute())
                                    if date == backups.first {
                                        Text("Latest backup").font(.caption).foregroundStyle(.secondary)
                                    }
                                }
                                Spacer()
                                Image(systemName: selection == date ? "checkmark.circle.fill" : "circle")
                                    .accessibilityHidden(true)
                            }
                        }
                        .accessibilityAddTraits(selection == date ? .isSelected : [])
                        .accessibilityIdentifier(date == backups.first ? "latestBackup" : "previousBackup")
                        .disabled(!state.canRestore)
                    }
                    Button("Restore selected backup", role: .destructive) { confirmsRestore = true }
                        .disabled(selection == nil || !state.canRestore)
                } header: {
                    Text("Restore from backup")
                } footer: {
                    Text(
                        "The backup will be validated before replacing local data. A failed restore keeps your current data."
                    )
                }
            }
            .navigationTitle("Backup and restore")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
            .onChange(of: state) { selection = nil }
            .alert("Restore this backup?", isPresented: $confirmsRestore, presenting: selection) { _ in
                Button("Restore", role: .destructive) { showsResult = true }
                Button("Cancel", role: .cancel) {}
            } message: { date in
                if let account = state.account {
                    Text(
                        "Replace local data with the backup from \(date.formatted(date: .abbreviated, time: .shortened)) in \(account)?"
                    )
                }
            }
            .alert("Sample restore confirmed", isPresented: $showsResult) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("No local data was changed.")
            }
        }
    }
}
