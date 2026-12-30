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
the current device. All stages is the default.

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

The shared domain suite now contains 13 hosted tests. The updated native Mac
suite passed all 13 and the iOS app/test targets compiled for the simulator
without launching it. The earlier iOS baseline passed 13 tests (10 domain,
3 UI); the updated iOS suite and new picker interaction have not been run.
See [verification](Documentation/Verification.md).

## Privacy

Content ideas, captions, dates and workflow information are stored locally.
The nonsensitive stage preference uses this app's local UserDefaults; it is
not synced between iOS and macOS or sent to any service.
The operating system may back up app data according to device settings. Export
uses the system share sheet; the user chooses the receiving application or
destination. This project is not affiliated with Instagram or Meta.

Portfolio project by Vladislav Tugolukov.
