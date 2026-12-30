# CreatorFlow

**From idea to publish-ready.** A native, local-first editorial planning
workspace for personal social-media content. Organize posts, reels and stories
without giving an app access to your social accounts. The workflow is generic
for photographers, small businesses, personal brands and independent creators.

A planned date, campaign, caption, preparation checklist and explicit workflow
status turn a loose idea into an actionable brief. Mark published manually, and
use the standard iOS/macOS system share sheet to export a brief. The application never posts
on your behalf or connects to Instagram. Sample content can be deleted,
including example publication history; deleted fixtures do not return on relaunch.
The schedule can focus on a workflow stage, and remembers that choice on
the current device. All stages is the default. An authenticated foreground App
Intent returns a count of unpublished entries planned over seven calendar days,
including today, without exposing draft contents.

## Screenshots

<img src="Documentation/Screenshots/planner.png" width="220" alt="Editorial calendar"> <img src="Documentation/Screenshots/detail.png" width="220" alt="Ready content and preparation"> <img src="Documentation/Screenshots/editor.png" width="220" alt="Content editor">

[Published record](Documentation/Screenshots/published.png) · [iPad dashboard](Documentation/Screenshots/ipad.png)

Actual iPhone and iPad simulator screenshots with fictional demo content,
from the baseline before the persisted schedule filter was added.
The native desktop target has been built and smoke-launched; no Mac screenshot
is claimed. See verification for tested scope.

## Engineering

- Swift 6, SwiftUI, SwiftData; no package dependencies.
- Explicit editorial workflow rules, validation, immutable view snapshots and persistent identity.
- Calendar-based presentation, app-local persisted stage filter and deterministic
  date grouping/selection-identity tests.
- Native App Intents and App Shortcuts on both platforms, with a typed
  aggregate result and unavailable-workspace fallback.
- Durable local storage; no network, accounts, analytics, or platform credentials.
- Original fictional vinyl-DJ editorial examples (not actual bookings or published posts) and a distinct dark visual identity.

See [architecture](Documentation/Architecture.md) and
[verification](Documentation/Verification.md) for decisions, commands and actual
testing scope.

## Run locally

CreatorFlow is the public app name. The Xcode project, schemes and bundle
identifiers retain their original technical names for compatibility.

Open `ContentPlanner.xcodeproj` in Xcode, select **ContentPlanner**, choose an
available iPhone or iPad simulator, and Run. Minimum deployment iOS/iPadOS 17.

For native desktop, select **ContentPlannerMac** and **My Mac**. The macOS 14+
app uses a separate resizable three-column workspace, stage filtering and
editor, sharing the same local domain rules and SwiftData persistence code.
It is a native target, not Mac Catalyst. The Mac and iOS stores are independent.
No credentials, external services or dependencies are needed.

To run the tests, choose Product > Test with an iPhone simulator, or:

```sh
xcodebuild -project ContentPlanner.xcodeproj -scheme ContentPlanner \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test
```

Use an installed compatible simulator if that device isn't available. UI tests
use isolated in-memory data; unit tests include a durable-store reopen check.

The shared hosted suite now contains 16 tests. The updated native Mac suite
passed all 16 and the iOS app/test targets compiled without booting a simulator.
Both build products contain extracted App Intents metadata. The new tests call
the intent directly using isolated synthetic SwiftData; actual Shortcuts/Siri
registration, system authentication, and system invocation are not verified.
The earlier iOS baseline passed 13 tests (10 domain, 3 UI); the updated iOS suite
and picker interaction have not been run. See [verification](Documentation/Verification.md).

## App Shortcut

After installing/running the app, look for **Upcoming Content Count** in Shortcuts,
or try the declared phrase “Count upcoming content in CreatorFlow” when testing on
a supported device. It requests foreground execution and local device authentication.
The result is an integer count for today and the following six calendar days,
excluding Published entries and independent of the current stage filter. It reads
the already-open workspace; if unavailable, the action fails with instructions to
open the app and retry. No caption, title, campaign, publication action, or external
transfer is implemented. System-level discoverability and invocation remain manual checks.

## Privacy

Content ideas, captions, dates and workflow information are stored locally.
The nonsensitive stage preference uses this app's local UserDefaults; it is
not synced between iOS and macOS or sent to any service.
The intent only supplies the explicitly requested aggregate count to the system;
it does not read or transmit draft text.
The operating system may back up app data according to device settings. Export
uses the system share sheet; the user chooses the receiving application or
destination. This project is not affiliated with Instagram or Meta.

Vladislav Tugolukov — AI-assisted portfolio project with local verification.
