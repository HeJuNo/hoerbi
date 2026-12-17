import WidgetKit
import SwiftUI

struct HoerbiProvider: TimelineProvider {
    func placeholder(in context: Context) -> HoerbiEntry {
        HoerbiEntry(date: Date(), snapshot: .placeholder, failed: false)
    }

    func getSnapshot(in context: Context, completion: @escaping (HoerbiEntry) -> Void) {
        if context.isPreview {
            completion(HoerbiEntry(date: Date(), snapshot: .placeholder, failed: false))
        } else {
            completion(HoerbiEntry(date: Date(), snapshot: SharedStore.loadSnapshot(), failed: false))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<HoerbiEntry>) -> Void) {
        Task {
            var snapshot = SharedStore.loadSnapshot()
            var failed = false
            if let tokens = SharedStore.loadTokens() {
                do {
                    let (fresh, updatedTokens) = try await HoerbiAPI.fetchSnapshot(tokens: tokens)
                    SharedStore.saveTokens(updatedTokens)
                    SharedStore.saveSnapshot(fresh)
                    snapshot = fresh
                } catch {
                    failed = true
                }
            }
            let entry = HoerbiEntry(date: Date(), snapshot: snapshot, failed: failed)
            let next = Date().addingTimeInterval(30 * 60)
            completion(Timeline(entries: [entry], policy: .after(next)))
        }
    }
}

struct HoerbiWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "HoerbiWidget", provider: HoerbiProvider()) { entry in
            HoerbiWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Hörbi Verbrauch")
        .description("Zeigt Daten, Minuten/SMS und Guthaben deines Hörbi-Tarifs.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
