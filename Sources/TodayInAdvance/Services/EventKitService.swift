import EventKit
import Foundation

enum EventKitServiceError: Error, LocalizedError {
    case permissionDenied
    case permissionRestricted
    case permissionNotDetermined

    var errorDescription: String? {
        switch self {
        case .permissionDenied:
            return "Calendar access denied. Please grant access in System Settings > Privacy & Security > Calendars."
        case .permissionRestricted:
            return "Calendar access is restricted on this device."
        case .permissionNotDetermined:
            return "Calendar permission has not been requested yet."
        }
    }
}

final class EventKitService {
    private let eventStore: EKEventStore

    init(eventStore: EKEventStore = EKEventStore()) {
        self.eventStore = eventStore
    }

    var isAuthorized: Bool {
        EKEventStore.authorizationStatus(for: .event) == .fullAccess
    }

    func requestPermission() async throws -> Bool {
        let status = EKEventStore.authorizationStatus(for: .event)
        switch status {
        case .fullAccess, .authorized:
            return true
        case .denied, .writeOnly:
            throw EventKitServiceError.permissionDenied
        case .restricted:
            throw EventKitServiceError.permissionRestricted
        case .notDetermined:
            return try await eventStore.requestFullAccessToEvents()
        @unknown default:
            throw EventKitServiceError.permissionNotDetermined
        }
    }

    func fetchTodayEvents() async throws -> [CalendarEvent] {
        if !isAuthorized {
            _ = try await requestPermission()
        }

        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: Date())
        guard let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay) else {
            return []
        }

        let predicate = eventStore.predicateForEvents(
            withStart: startOfDay, end: endOfDay, calendars: nil)
        let ekEvents = eventStore.events(matching: predicate)

        return ekEvents.map { convertEvent($0) }
            .sorted { $0.startDate < $1.startDate }
    }

    private func convertEvent(_ ekEvent: EKEvent) -> CalendarEvent {
        CalendarEvent(
            id: ekEvent.eventIdentifier ?? UUID().uuidString,
            title: (ekEvent.title?.isEmpty ?? true) ? "(No Title)" : ekEvent.title!,
            startDate: ekEvent.startDate,
            endDate: ekEvent.endDate,
            isAllDay: ekEvent.isAllDay,
            location: ekEvent.location,
            notes: ekEvent.notes,
            calendarName: ekEvent.calendar?.title ?? "Unknown"
        )
    }
}
