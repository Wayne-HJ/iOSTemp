import SwiftUI
import WidgetKit

@main
struct OverviewWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: OverviewWidgetStore.kind, provider: OverviewTimelineProvider()) { entry in
            OverviewWidgetView(snapshot: entry.snapshot)
        }
        .configurationDisplayName(LocalizedStringKey(OverviewWidgetContent.title))
        .description(LocalizedStringKey(OverviewWidgetContent.description))
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

private struct OverviewEntry: TimelineEntry {
    let date: Date
    let snapshot: OverviewWidgetSnapshot?
}

private struct OverviewTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> OverviewEntry {
        .init(date: .now, snapshot: .init(counts: OverviewWidgetContent.previewCounts,
                                         languageCode: Locale.preferredLanguages.first ?? "en"))
    }

    func getSnapshot(in context: Context, completion: @escaping (OverviewEntry) -> Void) {
        let entry = makeEntry()
        completion(context.isPreview && entry.snapshot == nil ? placeholder(in: context) : entry)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<OverviewEntry>) -> Void) {
        completion(Timeline(entries: [makeEntry()], policy: .never))
    }

    private func makeEntry() -> OverviewEntry {
        .init(date: .now, snapshot: OverviewWidgetStore.appGroup()?.load())
    }
}

private struct OverviewWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.locale) private var locale
    let snapshot: OverviewWidgetSnapshot?

    private var metrics: [(definition: OverviewWidgetContent.Metric, value: Int)] {
        guard let snapshot else { return [] }
        func entries(for definitions: [OverviewWidgetContent.Metric]) -> [(OverviewWidgetContent.Metric, Int)] {
            definitions.compactMap { definition in
                snapshot.counts[definition.id].map { (definition, $0) }
            }
        }
        if family == .systemMedium { return entries(for: OverviewWidgetContent.mediumMetrics) }
        let small = entries(for: OverviewWidgetContent.smallMetrics)
        return small.isEmpty ? entries(for: OverviewWidgetContent.smallFallbackMetrics) : small
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(LocalizedStringKey(OverviewWidgetContent.title), systemImage: OverviewWidgetContent.icon)
                .font(.headline)
                .lineLimit(1)
            Spacer(minLength: 0)
            if metrics.isEmpty {
                Text(LocalizedStringKey(OverviewWidgetContent.emptyMessage))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else if family == .systemMedium {
                HStack(alignment: .top, spacing: 8) {
                    ForEach(metrics, id: \.definition.id) { metric in
                        metricLink(metric.definition, value: metric.value)
                    }
                }
            } else {
                VStack(spacing: 8) {
                    ForEach(metrics, id: \.definition.id) { metric in
                        compactMetric(metric.definition, value: metric.value)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .widgetURL(OverviewWidgetContent.defaultRoute.url)
        .containerBackground(for: .widget) { Color(uiColor: .secondarySystemGroupedBackground) }
        .environment(\.locale, snapshot.map { Locale(identifier: $0.languageCode) } ?? locale)
    }

    private func compactMetric(_ metric: OverviewWidgetContent.Metric, value: Int) -> some View {
        HStack(spacing: 6) {
            Text(LocalizedStringKey(metric.title)).font(.caption).foregroundStyle(.secondary)
            Spacer(minLength: 0)
            metricValue(value)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func metricLink(_ metric: OverviewWidgetContent.Metric, value: Int) -> some View {
        let content = VStack(alignment: .leading, spacing: 4) {
            Image(systemName: metric.icon)
                .font(.caption)
                .foregroundStyle(.tint)
                .accessibilityHidden(true)
            metricValue(value)
            Text(LocalizedStringKey(metric.title))
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)

        if let url = metric.route.url {
            Link(destination: url) { content }.buttonStyle(.plain)
        } else {
            content
        }
    }

    private func metricValue(_ value: Int) -> some View {
        Text(value, format: .number)
            .font(.title3.bold().monospacedDigit())
            .lineLimit(1)
            .minimumScaleFactor(0.65)
            .privacySensitive()
    }
}
