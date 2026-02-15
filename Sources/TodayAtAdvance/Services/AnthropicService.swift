import Foundation

enum AnthropicServiceError: Error, LocalizedError, Equatable {
    case missingAPIKey
    case requestFailed(String)
    case invalidResponse

    var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            return "ANTHROPIC_API_KEY environment variable is not set."
        case .requestFailed(let message):
            return "API request failed: \(message)"
        case .invalidResponse:
            return "Invalid response from Anthropic API."
        }
    }
}

final class AnthropicService {
    private let apiKey: String
    private let session: URLSession

    static let defaultModel = "claude-sonnet-4-5-20250929"

    init(apiKey: String? = nil, session: URLSession = .shared) throws {
        guard let key = apiKey ?? ProcessInfo.processInfo.environment["ANTHROPIC_API_KEY"],
              !key.isEmpty
        else {
            throw AnthropicServiceError.missingAPIKey
        }
        self.apiKey = key
        self.session = session
    }

    func summarize(events: [CalendarEvent]) async throws -> String {
        if events.isEmpty {
            return "You have no events scheduled for today. Enjoy your free day!"
        }

        let prompt = buildPrompt(events: events)
        return try await sendMessage(prompt: prompt)
    }

    private func buildPrompt(events: [CalendarEvent]) -> String {
        let dateFormatter = DateFormatter()
        dateFormatter.dateStyle = .full
        dateFormatter.timeStyle = .none
        let todayString = dateFormatter.string(from: Date())

        let eventDescriptions = events.map { $0.summaryDescription }.joined(separator: "\n")

        return """
            Today is \(todayString). Here are my calendar events for today:

            \(eventDescriptions)

            Please provide a concise, friendly summary of my day. Include:
            - A brief overview of how busy the day looks
            - Any notable events or potential scheduling conflicts
            - Time gaps where I have free time
            Keep it to 2-3 short paragraphs.
            """
    }

    private func sendMessage(prompt: String) async throws -> String {
        let url = URL(string: "https://api.anthropic.com/v1/messages")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")

        let body: [String: Any] = [
            "model": Self.defaultModel,
            "max_tokens": 1024,
            "messages": [
                ["role": "user", "content": prompt]
            ],
        ]

        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await session.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw AnthropicServiceError.invalidResponse
        }

        guard httpResponse.statusCode == 200 else {
            let errorBody = String(data: data, encoding: .utf8) ?? "Unknown error"
            throw AnthropicServiceError.requestFailed(
                "HTTP \(httpResponse.statusCode): \(errorBody)")
        }

        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let content = json["content"] as? [[String: Any]],
              let firstBlock = content.first,
              let text = firstBlock["text"] as? String
        else {
            throw AnthropicServiceError.invalidResponse
        }

        return text
    }
}
