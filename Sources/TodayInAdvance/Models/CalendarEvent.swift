import Foundation

struct CalendarEvent: Identifiable {
    let id: String
    let title: String
    let startDate: Date
    let endDate: Date
    let isAllDay: Bool
    let location: String?
    let notes: String?
    let calendarName: String

    var formattedTimeRange: String {
        if isAllDay {
            return "All day"
        }
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm a"
        return "\(formatter.string(from: startDate)) – \(formatter.string(from: endDate))"
    }

    var summaryDescription: String {
        var parts = ["\(formattedTimeRange): \(title)"]
        if let location, !location.isEmpty {
            parts.append("  Location: \(location)")
        }
        if let notes, !notes.isEmpty {
            parts.append("  Notes: \(notes)")
        }
        return parts.joined(separator: "\n")
    }
}
