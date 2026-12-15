# 0.4.0

- Unified bridge event routing for app, native and schedule triggers, plus read-only observe.
- Native off restores active target with transition suppression; external native on is respected.
- Schedule boundary weekday plan, foreground target change detection, migration-safe state and tests.

# 0.3.0

- Automatic App Shortcut registration for reading the current configured Focus Filter.
- Native Focus Filter label, foreground refresh and event handling.
- Guided setup and explicit unconfigured/unknown states.

# 0.2.0

- Native Focus observation and last-sync timestamp.
- Report-only and reconcile App Intents; duplicate suppression and confirmation.
- Configurable Shortcuts launch buttons and setup instructions.
- Preserve previous SideStore version history.

# 0.1.0

- Initial native SwiftUI schedule manager.
- Weekly and overnight rules, priorities, fallback, timed override.
- Local configuration and Calculate Focus App Intent.
- Core unit tests; physical iPhone validation still required.
