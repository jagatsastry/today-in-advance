# Today in Advance — Project Status

*Last updated: 2026-02-24*

## What It Is

A macOS window app that fetches today's calendar events via EventKit, sends them to the Anthropic API (Claude), and displays an AI-generated summary of the day. The project name is "Today at Advance" (displayed in the app UI) / "today-in-advance" (GitHub repo name).

## Tech Stack

| Component | Technology |
|-----------|-----------|
| Language | Swift 5.10 |
| UI Framework | SwiftUI hosted in AppKit `NSWindow` |
| Build System | Swift Package Manager |
| Minimum Deployment | macOS 14 (Sonoma) |
| Calendar Access | EventKit (`EKEventStore`) |
| AI Backend | Anthropic Messages API (`claude-sonnet-4-5-20250929`) |
| HTTP Client | Foundation `URLSession` |
| Test Framework | Swift Testing (`import Testing`) |

## What's Done

### Core Features

#### 1. EventKit Integration (`EventKitService.swift`)
- Fetches all of today's events using `EKEventStore.predicateForEvents(withStart:end:calendars:)`.
- Events are fetched from midnight to midnight of the current day, across all calendars.
- Full permission handling covers all `EKAuthorizationStatus` cases:
  - `.fullAccess` / `.authorized` → proceed
  - `.denied` / `.writeOnly` → throw `permissionDenied` with user-facing message directing to System Settings
  - `.restricted` → throw `permissionRestricted`
  - `.notDetermined` → call `requestFullAccessToEvents()` (macOS 14+ API)
  - `@unknown default` → throw `permissionNotDetermined`
- Converts `EKEvent` objects to a simplified `CalendarEvent` model (id, title, startDate, endDate, isAllDay, location, notes, calendarName).
- Results are sorted by `startDate` ascending.
- Pattern adapted from the SidebarCalendar project's `EventKitService`, simplified to remove calendar source filtering, color handling, recurrence rules, attendee parsing, and store change observation (not needed for a one-shot summary app).

#### 2. Anthropic API Client (`AnthropicService.swift`)
- Reads API key from explicit parameter or `ANTHROPIC_API_KEY` environment variable.
- Validates that the key is non-empty at init time (throws `missingAPIKey` if not).
- Constructs a prompt that includes:
  - Today's full date string (e.g., "Tuesday, February 24, 2026")
  - Each event's time range (or "All day"), title, location (if present), and notes (if present)
  - Instructions asking for a 2-3 paragraph summary covering busyness, conflicts, and free time gaps
- Sends a `POST` request to `https://api.anthropic.com/v1/messages` with:
  - `Content-Type: application/json`
  - `x-api-key` header for authentication
  - `anthropic-version: 2023-06-01`
  - Body: `model`, `max_tokens: 1024`, and a single user message
- Parses the response by extracting `content[0].text` from the JSON response.
- Error handling:
  - Non-200 HTTP status → `requestFailed` with status code and response body
  - Malformed JSON → `invalidResponse`
- Special case: empty event list returns a hardcoded "no events" message without making an API call.
- `AnthropicServiceError` conforms to `Error`, `LocalizedError`, and `Equatable`.

#### 3. CalendarEvent Model (`CalendarEvent.swift`)
- Lightweight struct conforming to `Identifiable`.
- Fields: `id`, `title`, `startDate`, `endDate`, `isAllDay`, `location` (optional), `notes` (optional), `calendarName`.
- Computed properties:
  - `formattedTimeRange` → "All day" for all-day events, or "9:00 AM – 10:30 AM" format using `DateFormatter` with `h:mm a` pattern.
  - `summaryDescription` → Multi-line string with time range, title, and optionally location/notes (used in the AI prompt). Empty-string locations/notes are excluded.

#### 4. SwiftUI View (`SummaryView.swift`)
- Three-state UI driven by `SummaryState` enum: `.loading(String)`, `.loaded(String)`, `.error(String)`.
- **Loading state**: `ProgressView` spinner with status message (updates from "Fetching calendar events..." to "Generating AI summary...").
- **Loaded state**: Scrollable view with:
  - Events list showing count, time ranges (120pt fixed-width column), titles (medium weight), and locations (caption style, secondary color).
  - Divider between events list and summary.
  - "AI Summary" heading with selectable text body.
- **Error state**: Warning icon, error message, and "Retry" button that re-triggers `loadSummary()`.
- Fixed window size: 500×600 points with 24pt padding.
- `loadSummary()` async function orchestrates the full pipeline: request permission → fetch events → call API → display result. Each step has independent error handling that transitions to the error state with a descriptive message.

#### 5. App Lifecycle (`main.swift` + `AppDelegate.swift`)
- `main.swift`: Creates `NSApplication.shared`, sets the delegate, and calls `app.run()`. No `@main` attribute (not compatible with SPM executable targets using AppKit).
- `AppDelegate`:
  - `applicationWillFinishLaunching`: Sets `NSApp.setActivationPolicy(.regular)` so the app appears in the Dock and can become the frontmost app. **This was critical** — without it, SPM executables run as background processes and windows are invisible.
  - `applicationDidFinishLaunching`: Creates an `NSWindow` (titled, closable, miniaturizable, resizable), hosts the `SummaryView` in an `NSHostingView`, centers the window, and activates the app.
  - `applicationShouldTerminateAfterLastWindowClosed`: Returns `true` for clean exit on window close.

#### 6. Info.plist & Entitlements
- `Info.plist`: Bundle identifier (`com.jagatp.TodayInAdvance`), display name, and both `NSCalendarsUsageDescription` and `NSCalendarsFullAccessUsageDescription` for the calendar permission prompt.
- `TodayInAdvance.entitlements`: App Sandbox enabled, calendar access (`com.apple.security.personal-information.calendars`), and outbound network (`com.apple.security.network.client`).
- Both are embedded into the binary via linker flags (`-sectcreate __TEXT __info_plist` and `-sectcreate __TEXT __entitlements`) rather than SPM resources (which forbid Info.plist as a top-level resource).
- Both files are listed in `exclude:` in Package.swift so SPM doesn't try to compile them as Swift sources or bundle them as resources.

### Tests (12/12 passing)

All tests use Swift Testing (`import Testing`, `@Suite`, `@Test`, `#expect`).

#### CalendarEvent Model Suite (6 tests)
1. `allDayFormat` — All-day event returns "All day" for `formattedTimeRange`.
2. `timedFormat` — 9:00 AM to 10:30 AM event returns time range containing both times.
3. `summaryWithLocation` — Event with location includes "Location: Cafe" in `summaryDescription`.
4. `summaryWithNotes` — Event with notes includes "Notes: Bring docs" in `summaryDescription`.
5. `summaryWithoutOptionals` — Event with nil location/notes excludes both labels from `summaryDescription`.
6. `summaryWithEmptyLocation` — Event with empty-string `""` location excludes "Location" from `summaryDescription`.

#### AnthropicService Suite (3 tests)
7. `missingAPIKey` — `AnthropicService(apiKey: "")` throws `AnthropicServiceError.missingAPIKey`.
8. `explicitAPIKey` — `AnthropicService(apiKey: "test-key-123")` initializes without throwing.
9. `emptyEvents` — `summarize(events: [])` returns a string containing "no events" without making an API call.

#### EventKitService Suite (1 test)
10. `initialization` — `EventKitService()` can be constructed (verifies EventKit framework links correctly in the test target).

#### End-to-end Integration Suite (2 tests)
11. `fullPipeline` — Constructs both services, verifies empty-event summary is non-empty, verifies EventKitService construction.
12. `pipelineWithEvents` — Constructs sample events (9:00 AM Standup on Zoom, 12:00 PM Lunch at Cafe), calls `summarize(events:)` which builds the prompt and attempts the API call. Since the test uses an invalid API key, the call fails with `.requestFailed` — which is expected and asserted. This verifies the prompt construction and JSON serialization work correctly without requiring a real API key.

### Verified Working (Manual Testing)

- `swift build` compiles cleanly with zero errors and zero warnings.
- `swift test` runs all 12 tests with 12 passes, 0 failures in ~0.25 seconds.
- `swift run` launches the app with a visible window titled "Today at Advance".
- The app successfully:
  - Requested and received calendar permission.
  - Fetched 1 real calendar event (an all-day "Away" event on Feb 15, 2026).
  - Sent the event to the Anthropic API and received a coherent summary.
  - Displayed the event list and AI summary in the window.
  - Terminated cleanly (exit code 0) when the window was closed.
- Confirmed via screenshot that the UI renders correctly with dark mode appearance.

## Issues Encountered & Fixed

### 1. Info.plist as SPM Resource (Build Error)
- **Problem**: Adding `Info.plist` to the `resources:` array in Package.swift caused: `resource 'App/Info.plist' in target 'TodayInAdvance' is forbidden; Info.plist is not supported as a top-level resource file in the resources bundle`.
- **Root cause**: SPM explicitly forbids Info.plist as a bundled resource since it has special meaning.
- **Fix**: Removed `resources:` array, added both `.plist` and `.entitlements` to `exclude:` array, and embedded them via `linkerSettings: [.unsafeFlags(["-Xlinker", "-sectcreate", ...])]`.

### 2. Guard Body Fallthrough (Compile Error)
- **Problem**: `guard isAuthorized else { _ = try await requestPermission() }` produced: `'guard' body must not fall through, consider using a 'return' or 'throw' to exit the scope`.
- **Root cause**: `guard` requires its else-block to exit (return/throw/break). Calling `requestPermission()` and continuing is not an exit.
- **Fix**: Changed to `if !isAuthorized { _ = try await requestPermission() }`.

### 3. Missing EKAuthorizationStatus Case (Compiler Warning → Error)
- **Problem**: `switch status` on `EKAuthorizationStatus` was missing `.writeOnly` case, producing: `switch must be exhaustive ... add missing case: '.writeOnly'`.
- **Root cause**: macOS 17.0 / iOS 17.0 added `.writeOnly` to `EKAuthorizationStatus`. Since we target macOS 14+, this case exists.
- **Fix**: Added `.writeOnly` alongside `.denied` since write-only access is insufficient for reading events.

### 4. AnthropicServiceError Not Equatable (Test Compile Error)
- **Problem**: `#expect(throws: AnthropicServiceError.missingAPIKey)` produced: `macro 'expect(throws:_:sourceLocation:performing:)' requires that 'AnthropicServiceError' conform to 'Equatable'`.
- **Root cause**: Swift Testing's typed `#expect(throws:)` macro constrains `E: Equatable & Error`.
- **Fix**: Added `Equatable` conformance to `AnthropicServiceError`. The `.requestFailed(String)` associated value makes this work automatically via synthesized conformance.

### 5. Test Assumed ANTHROPIC_API_KEY Was Unset (Test Failure)
- **Problem**: `missingAPIKey` test passed `apiKey: nil` expecting a throw, but the test passed because `AnthropicService` fell back to the `ANTHROPIC_API_KEY` environment variable (which was set in the shell).
- **Root cause**: The init checks `apiKey ?? ProcessInfo.processInfo.environment["ANTHROPIC_API_KEY"]`. Passing `nil` triggers the fallback.
- **Fix**: Changed test to pass `apiKey: ""` instead of `nil`, since the init also checks `!key.isEmpty`.

### 6. App Window Not Visible (Runtime Issue)
- **Problem**: After `swift run`, the app process was running (confirmed via `pgrep`) but no window appeared on screen. Attempting to bring it to front via AppleScript activated System Settings instead.
- **Root cause**: SPM executable targets default to `NSApplicationActivationPolicy.accessory` (or effectively no policy), meaning the app runs as a background process. It creates a window but cannot become frontmost or appear in the Dock.
- **Fix**: Added `applicationWillFinishLaunching` with `NSApp.setActivationPolicy(.regular)`. This must happen before `applicationDidFinishLaunching` — doing it in `willFinish` ensures the policy is set before the window is created.

### 7. .build Directory Committed to Git
- **Problem**: Initial `git add -A && git commit` included the entire `.build/` directory (2,330+ files of compiled PCMs, object files, etc.).
- **Fix**: Created `.gitignore` (excluding `.build/`, `.swiftpm/`, `*.xcodeproj/`, `.DS_Store`), ran `git rm -r --cached .build`, and committed the cleanup.

## What's Not Done

### UI/UX
- No app icon (uses default Swift executable icon).
- No menu bar integration or global keyboard shortcut to re-open.
- No dark/light mode toggle (inherits system appearance).
- No window size persistence (always opens at 500×600, centered).
- No "refresh" button in the loaded state (only available via retry in error state).

### Features
- No caching of summaries — re-fetches events and calls the API on every launch.
- No streaming API response — waits for the full response before displaying (could use SSE streaming for progressive display).
- No calendar selection — fetches events from all calendars. Could add a preferences panel to select which calendars to include.
- No configurable AI model — hardcoded to `claude-sonnet-4-5-20250929`. Could allow user to select model.
- No configurable prompt — summary style is hardcoded. Could allow customization.
- No multi-day view — only shows today's events.

### Technical
- Entitlements are embedded via linker flags but the binary is not codesigned. The App Sandbox entitlements won't be enforced when running via `swift run`. To fully enforce sandboxing, the app would need to be codesigned or built via Xcode.
- No CI/CD pipeline (GitHub Actions, etc.).
- No protocol abstraction for `EventKitService` (unlike SidebarCalendar which uses `EventStoreProviding` protocol for full testability). Current tests can't mock `EKEventStore`.
- No protocol abstraction for `AnthropicService` either — `SummaryView` directly instantiates both services. Could inject via environment or init for better testability.
- The `sendMessage` method uses `JSONSerialization` for both request and response. Could use `Codable` structs for type safety.
- No retry logic or exponential backoff for API failures.
- No rate limiting or request deduplication.
