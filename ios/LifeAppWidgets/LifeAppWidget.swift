import WidgetKit
import SwiftUI

/// Today's routines (done / total), the next routine and the day streak.
/// The app writes the text, already in its language, through home_widget
/// (see lib/services/widget/widget_update_service.dart). Once the day it
/// was written for is over, the widget shows the "new day" line instead.
/// Note: this extension is not in Runner.xcodeproj yet, and the App Group
/// below is still the placeholder used by the Dart side.
struct Provider: TimelineProvider {
    private let group = "group.com.example.lifeapp.widgets"

    func placeholder(in context: Context) -> SimpleEntry {
        SimpleEntry(date: Date(), routines: "오늘 루틴 1/3", next: "다음: 물 마시기", streak: "3일 연속")
    }

    func getSnapshot(in context: Context, completion: @escaping (SimpleEntry) -> ()) {
        completion(read(at: Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> ()) {
        let now = Date()
        let entry = read(at: now)
        // Look again in 30 minutes so a finished day turns into "new day".
        let next = Calendar.current.date(byAdding: .minute, value: 30, to: now) ?? now
        completion(Timeline(entries: [entry], policy: .after(next)))
    }

    private func read(at date: Date) -> SimpleEntry {
        let defaults = UserDefaults(suiteName: group)
        let stale = defaults?.string(forKey: "today_day") != currentDay(defaults: defaults, now: date)
        let routines = defaults?.string(forKey: stale ? "new_day_title" : "today_routines") ?? "Life App"
        let next = defaults?.string(forKey: stale ? "new_day_body" : "today_next") ?? ""
        let streak = stale ? "" : (defaults?.string(forKey: "today_streak") ?? "")
        return SimpleEntry(date: date, routines: routines, next: next, streak: streak)
    }

    /// The app's "today" (yyyy-MM-dd), which starts at the day start hour.
    private func currentDay(defaults: UserDefaults?, now: Date) -> String {
        let dayStart = Int(defaults?.string(forKey: "day_start_hour") ?? "") ?? 4
        let shifted = Calendar.current.date(byAdding: .hour, value: -dayStart, to: now) ?? now
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: shifted)
    }
}

struct SimpleEntry: TimelineEntry {
    let date: Date
    let routines: String
    let next: String
    let streak: String
}

struct LifeAppWidgetEntryView : View {
    var entry: Provider.Entry

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(entry.routines)
                .font(.headline)
                .foregroundColor(.white)
                .lineLimit(1)
            if !entry.next.isEmpty {
                Text(entry.next)
                    .font(.subheadline)
                    .foregroundColor(.white)
                    .lineLimit(2)
            }
            if !entry.streak.isEmpty {
                Text(entry.streak)
                    .font(.caption)
                    .fontWeight(.bold)
                    .foregroundColor(Color(red: 1.0, green: 0.88, blue: 0.7))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding()
        .background(Color(red: 0.07, green: 0.48, blue: 0.35))
    }
}

struct LifeAppWidget: Widget {
    let kind: String = "LifeAppWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            LifeAppWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Life App")
        .description("Today's routines and your streak.")
        .supportedFamilies([.systemSmall])
    }
}
