import EventKit
import Foundation
import Testing

@testable import TodayAtAdvance

@Suite("CalendarEvent Model")
struct CalendarEventTests {
    @Test("formattedTimeRange returns 'All day' for all-day events")
    func allDayFormat() {
        let event = CalendarEvent(
            id: "1", title: "Holiday", startDate: Date(), endDate: Date(),
            isAllDay: true, location: nil, notes: nil, calendarName: "Personal"
        )
        #expect(event.formattedTimeRange == "All day")
    }

    @Test("formattedTimeRange returns time range for timed events")
    func timedFormat() {
        let calendar = Calendar.current
        let start = calendar.date(from: DateComponents(hour: 9, minute: 0))!
        let end = calendar.date(from: DateComponents(hour: 10, minute: 30))!
        let event = CalendarEvent(
            id: "2", title: "Meeting", startDate: start, endDate: end,
            isAllDay: false, location: nil, notes: nil, calendarName: "Work"
        )
        #expect(event.formattedTimeRange.contains("9:00 AM"))
        #expect(event.formattedTimeRange.contains("10:30 AM"))
    }

    @Test("summaryDescription includes location when present")
    func summaryWithLocation() {
        let event = CalendarEvent(
            id: "3", title: "Lunch", startDate: Date(), endDate: Date(),
            isAllDay: false, location: "Cafe", notes: nil, calendarName: "Personal"
        )
        #expect(event.summaryDescription.contains("Location: Cafe"))
    }

    @Test("summaryDescription includes notes when present")
    func summaryWithNotes() {
        let event = CalendarEvent(
            id: "4", title: "Review", startDate: Date(), endDate: Date(),
            isAllDay: false, location: nil, notes: "Bring docs", calendarName: "Work"
        )
        #expect(event.summaryDescription.contains("Notes: Bring docs"))
    }

    @Test("summaryDescription excludes empty location and notes")
    func summaryWithoutOptionals() {
        let event = CalendarEvent(
            id: "5", title: "Standup", startDate: Date(), endDate: Date(),
            isAllDay: false, location: nil, notes: nil, calendarName: "Work"
        )
        #expect(!event.summaryDescription.contains("Location"))
        #expect(!event.summaryDescription.contains("Notes"))
    }

    @Test("summaryDescription excludes empty-string location")
    func summaryWithEmptyLocation() {
        let event = CalendarEvent(
            id: "6", title: "Call", startDate: Date(), endDate: Date(),
            isAllDay: false, location: "", notes: nil, calendarName: "Work"
        )
        #expect(!event.summaryDescription.contains("Location"))
    }
}

@Suite("AnthropicService")
struct AnthropicServiceTests {
    @Test("init throws when API key is empty")
    func missingAPIKey() {
        #expect(throws: AnthropicServiceError.missingAPIKey) {
            try AnthropicService(apiKey: "")
        }
    }

    @Test("init succeeds with explicit API key")
    func explicitAPIKey() throws {
        _ = try AnthropicService(apiKey: "test-key-123")
    }

    @Test("summarize returns free-day message for empty events")
    func emptyEvents() async throws {
        let service = try AnthropicService(apiKey: "test-key")
        let result = try await service.summarize(events: [])
        #expect(result.contains("no events"))
    }
}

@Suite("EventKitService")
struct EventKitServiceTests {
    @Test("service initializes without error")
    func initialization() {
        _ = EventKitService()
    }
}

@Suite("End-to-end Integration")
struct EndToEndTests {
    @Test("Full pipeline with mock API key and real EventKit")
    func fullPipeline() async throws {
        let service = try AnthropicService(apiKey: "test-key-for-e2e")
        let summary = try await service.summarize(events: [])
        #expect(!summary.isEmpty)

        _ = EventKitService()
    }

    @Test("Full pipeline with sample events")
    func pipelineWithEvents() async throws {
        let service = try AnthropicService(apiKey: "test-key-for-e2e")

        let calendar = Calendar.current
        let events = [
            CalendarEvent(
                id: "1", title: "Standup",
                startDate: calendar.date(from: DateComponents(hour: 9, minute: 0))!,
                endDate: calendar.date(from: DateComponents(hour: 9, minute: 15))!,
                isAllDay: false, location: "Zoom", notes: nil, calendarName: "Work"
            ),
            CalendarEvent(
                id: "2", title: "Lunch",
                startDate: calendar.date(from: DateComponents(hour: 12, minute: 0))!,
                endDate: calendar.date(from: DateComponents(hour: 13, minute: 0))!,
                isAllDay: false, location: "Cafe", notes: "Team lunch",
                calendarName: "Personal"
            ),
        ]

        // This won't actually call the API (no valid key), but verifies
        // the prompt construction doesn't crash
        do {
            _ = try await service.summarize(events: events)
        } catch let error as AnthropicServiceError {
            // Expected: API call fails with test key, but prompt was built successfully
            switch error {
            case .requestFailed:
                break
            default:
                Issue.record("Unexpected error type: \(error)")
            }
        }
    }
}
