import SwiftUI

enum SummaryState {
    case loading(String)
    case loaded(String)
    case error(String)
}

struct SummaryView: View {
    @State private var state: SummaryState = .loading("Fetching calendar events...")
    @State private var events: [CalendarEvent] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Today at Advance")
                .font(.largeTitle)
                .fontWeight(.bold)

            Divider()

            switch state {
            case .loading(let message):
                HStack(spacing: 12) {
                    ProgressView()
                        .controlSize(.small)
                    Text(message)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            case .loaded(let summary):
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        if !events.isEmpty {
                            eventsList
                            Divider()
                        }

                        Text("AI Summary")
                            .font(.headline)
                        Text(summary)
                            .textSelection(.enabled)
                    }
                }

            case .error(let message):
                VStack(spacing: 12) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.largeTitle)
                        .foregroundStyle(.orange)
                    Text(message)
                        .multilineTextAlignment(.center)
                    Button("Retry") {
                        Task { await loadSummary() }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .padding(24)
        .frame(width: 500, height: 600)
        .task {
            await loadSummary()
        }
    }

    private var eventsList: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Events (\(events.count))")
                .font(.headline)
            ForEach(events) { event in
                HStack(alignment: .top) {
                    Text(event.formattedTimeRange)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(width: 120, alignment: .leading)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(event.title)
                            .fontWeight(.medium)
                        if let location = event.location, !location.isEmpty {
                            Text(location)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }

    private func loadSummary() async {
        state = .loading("Fetching calendar events...")

        let eventKitService = EventKitService()
        do {
            _ = try await eventKitService.requestPermission()
        } catch {
            state = .error(error.localizedDescription)
            return
        }

        let fetchedEvents: [CalendarEvent]
        do {
            fetchedEvents = try await eventKitService.fetchTodayEvents()
        } catch {
            state = .error("Failed to fetch events: \(error.localizedDescription)")
            return
        }

        events = fetchedEvents
        state = .loading("Generating AI summary...")

        let anthropicService: AnthropicService
        do {
            anthropicService = try AnthropicService()
        } catch {
            state = .error(error.localizedDescription)
            return
        }

        do {
            let summary = try await anthropicService.summarize(events: fetchedEvents)
            state = .loaded(summary)
        } catch {
            state = .error("Failed to generate summary: \(error.localizedDescription)")
        }
    }
}
