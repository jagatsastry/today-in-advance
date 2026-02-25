# Today in Advance

A macOS app that fetches today's calendar events and generates an AI-powered summary of your day using the Anthropic API.

## Requirements

- macOS 14 (Sonoma) or later
- Swift 5.10+
- An [Anthropic API key](https://console.anthropic.com/)

## Setup

```bash
export ANTHROPIC_API_KEY="your-api-key-here"
```

## Usage

```bash
swift run
```

The app will:
1. Request calendar access (if not already granted)
2. Fetch today's events from all calendars
3. Send them to Claude for summarization
4. Display the events and AI summary in a window

## Running Tests

```bash
swift test
```

## Project Structure

```
Sources/TodayInAdvance/
├── main.swift                     # App entry point
├── App/
│   ├── AppDelegate.swift          # Window setup
│   ├── Info.plist                 # Calendar usage descriptions
│   └── TodayInAdvance.entitlements
├── Models/
│   └── CalendarEvent.swift        # Event model
├── Services/
│   ├── EventKitService.swift      # Calendar fetching
│   └── AnthropicService.swift     # Anthropic API client
└── Views/
    └── SummaryView.swift          # Main UI

Tests/TodayInAdvanceTests/
└── IntegrationTests.swift         # 12 tests
```

## License

MIT
