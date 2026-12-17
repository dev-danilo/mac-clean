import CleanCore
import SwiftUI

struct ScheduleSettingsView: View {
    @AppStorage(PreferenceKey.scheduledScan) private var isScheduled = false
    @AppStorage(PreferenceKey.scanFrequency) private var frequency = ScanFrequencyChoice.weekly
    @AppStorage(PreferenceKey.scanWeekday) private var weekday = 2
    @AppStorage(PreferenceKey.scanMonthDay) private var monthDay = 1
    @AppStorage(PreferenceKey.scanPeriod) private var period = ScanSchedule.Period.morning
    @AppStorage(PreferenceKey.scanMinimumBytes) private var minimumBytes = ScheduleSettings.defaultMinimumBytes
    @AppStorage(PreferenceKey.autoCleanup) private var cleansAutomatically = false
    @AppStorage(PreferenceKey.autoCleanupAccepted) private var hasAccepted = false
    @AppStorage(PreferenceKey.diskAlerts) private var alertsAboutDisks = false
    @AppStorage(PreferenceKey.updateAlerts) private var alertsAboutUpdates = false

    @Environment(\.locale) private var locale
    @State private var asksToAccept = false
    @State private var notificationsDenied = false
    @State private var missesDiskAccess = false
    @State private var report: CleanupReport?

    private static let minimumChoices = [100_000_000, 500_000_000, 1_000_000_000, 5_000_000_000, 10_000_000_000]

    var body: some View {
        Form {
            if notificationsDenied, wantsNotifications {
                notice("Notifications are turned off for MacClean.", action: "Open Notification Settings…", url: "x-apple.systempreferences:com.apple.Notifications-Settings.extension")
            }
            if missesDiskAccess, isScheduled {
                notice("Without Full Disk Access, the scheduled scan finds less.", action: "Open Full Disk Access Settings…", url: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")
            }
            scanSection
            cleanupSection
            Section("Alerts") {
                Toggle("Disk with junk connected", isOn: $alertsAboutDisks)
                Toggle("App updates, at most once a day", isOn: $alertsAboutUpdates)
            }
        }
        .formStyle(.grouped)
        .frame(height: 560)
        .onChange(of: wantsNotifications) { _, wants in
            guard wants else { return }
            Task { notificationsDenied = await !AlertCenter.shared.requestPermission() }
        }
        .onChange(of: [isScheduled.description, frequency.rawValue, weekday.description, monthDay.description, period.rawValue]) {
            ScheduleSettings.restart()
        }
        .task { await refresh() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            Task { await refresh() }
        }
        .confirmationDialog("Turn on automatic cleanup?", isPresented: $asksToAccept) {
            Button("Turn On") {
                hasAccepted = true
                cleansAutomatically = true
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("After each scheduled scan, MacClean moves app caches that are not in use to the Trash, without asking. The space is freed when you empty the Trash.")
        }
    }

    private var scanSection: some View {
        Section {
            Toggle("Scheduled scan", isOn: $isScheduled)
            Group {
                Picker("Frequency", selection: $frequency) {
                    Text("Weekly").tag(ScanFrequencyChoice.weekly)
                    Text("Monthly").tag(ScanFrequencyChoice.monthly)
                }
                if frequency == .weekly {
                    Picker("Day of the week", selection: $weekday) {
                        ForEach(Array(weekdayNames.enumerated()), id: \.offset) { index, name in
                            Text(verbatim: name).tag(index + 1)
                        }
                    }
                } else {
                    Picker("Day of the month", selection: $monthDay) {
                        ForEach(1...28, id: \.self) { day in
                            Text(verbatim: day.formatted()).tag(day)
                        }
                    }
                }
                Picker("Time of day", selection: $period) {
                    Text("Morning").tag(ScanSchedule.Period.morning)
                    Text("Afternoon").tag(ScanSchedule.Period.afternoon)
                    Text("Evening").tag(ScanSchedule.Period.evening)
                }
                Picker("Notify from", selection: $minimumBytes) {
                    ForEach(Self.minimumChoices, id: \.self) { bytes in
                        Text(bytes: Int64(bytes)).tag(bytes)
                    }
                }
            }
            .disabled(!isScheduled)
        } footer: {
            Text("Runs while MacClean is open or in the menu bar, and waits while on battery or in Low Power Mode. Turn on Open at login in General.")
        }
    }

    private var cleanupSection: some View {
        Section {
            Toggle("Automatic cleanup", isOn: automaticCleanup)
                .disabled(!isScheduled)
            if let report {
                DisclosureGroup {
                    ForEach(report.paths, id: \.self) { path in
                        Text(verbatim: path)
                            .font(.caption)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                } label: {
                    LabeledContent {
                        Text(bytes: report.bytes)
                    } label: {
                        Text("Removed on \(report.date, format: .dateTime.day().month().hour().minute())")
                    }
                }
            }
        } footer: {
            Text("Only app caches that are not in use. They go to the Trash, and the space is freed when you empty it.")
        }
    }

    private var automaticCleanup: Binding<Bool> {
        Binding {
            cleansAutomatically && hasAccepted
        } set: { enabled in
            if enabled, !hasAccepted {
                asksToAccept = true
            } else {
                cleansAutomatically = enabled
            }
        }
    }

    private var wantsNotifications: Bool {
        isScheduled || alertsAboutDisks || alertsAboutUpdates
    }

    private var weekdayNames: [String] {
        var calendar = Calendar.current
        calendar.locale = locale
        return calendar.standaloneWeekdaySymbols.map { $0.capitalized(with: locale) }
    }

    private func notice(_ message: LocalizedStringKey, action: LocalizedStringKey, url: String) -> some View {
        Section {
            Label(message, systemImage: "exclamationmark.triangle")
            Button(action) {
                guard let url = URL(string: url) else { return }
                NSWorkspace.shared.open(url)
            }
        }
    }

    private func refresh() async {
        if wantsNotifications, await AlertCenter.shared.isUndetermined() {
            _ = await AlertCenter.shared.requestPermission()
        }
        notificationsDenied = await AlertCenter.shared.isDenied()
        missesDiskAccess = FullDiskAccess.isMissing
        report = CleanupReport.latest()
    }
}
