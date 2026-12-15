# 0.7.0

- Native Hybrid: default Do Not Disturb fallback, strict close-to-base policy with optional scheduled-mode restoration.
- Preserve existing settings and provide a one-tap base preset.
- Persist fallback hold and distinguish schedule/app events from native events.
- Add regression tests for hierarchical transitions and legacy decoding.

# 0.6.0

- Generate and bundle default bridge workflow template; attempt Apple signing during build.
- Local file handoff and first-launch presentation when a signed candidate exists.
- Verify packaged resources and clearly separate unsigned drafts from signed candidates.

# 0.5.0

- First-launch bridge installer and one-tap Apple iCloud import when a published link is available.
- User-provided Apple share link and strict URL validation.
- Nonce-based read-only bridge verification. No silent automation installation; signed shared bridge pending.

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
