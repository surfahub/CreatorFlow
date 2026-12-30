# CreatorFlow architecture

## State, not just a label

A content plan retains its stable identity across edits. A workflow transition
is an explicit domain operation; a ready item must have sufficient preparation,
not merely a new color or status label. Published is manually recorded, not a
claim of successful communication with a social platform.

## Calendar and persistence

Grouping should use calendar day boundaries rather than dividing Unix
timestamps into fixed-length intervals. Calendar and time zone injection
permits deterministic tests including timezone boundaries. The grouping calendar
and time zone are captured when the store opens; relaunch after changing the
device time zone. The dashboard's relative date labels use the local system
calendar; automatic mid-session time-zone reconciliation is not implemented. A main-actor
mutation boundary owns SwiftData writes. A successful save is the commit point;
failed writes must not be portrayed as successfully persisted edits.

## Scope

This is a single-device personal editorial planner and a portfolio example.
No automatic publishing, media editing, Instagram integration, scraping,
social login, analytics, collaboration, cloud sync, or production migration
guarantee is provided. Native sharing is an explicit user action.

## Managed record lifetime

SwiftData records are confined to the main-actor store, which strongly owns its
container. The UI receives immutable `ContentItem` value snapshots instead of
retaining model instances. Mutation methods resolve a stable UUID to the
current managed record. A failed save rolls back the managed context while the previous committed value snapshots remain unchanged. This
avoids accessing model instances invalidated by a context reset; an initial
simulator test run exposed that exact lifetime issue and the revised boundary
was exercised by the final suite.

## Workflow

- Idea ↔ Draft; Draft → Ready requires a nonempty caption and three completed
  preparation checks.
- Ready → Draft is possible. Changing creative content clears preparation
  checks and demotes Ready; unchecking one step also demotes Ready.
- Changing only the planned date preserves identity, caption, preparation and
  readiness. Local publication is an explicit Ready → Published transition
  with a timestamp.
- Published is read-only for editing, checklist and workflow; every item,
  including example history, can be deleted with a confirmation.
- The initial demo is transactional, using a durable first-launch marker.
  Removing all example items leaves an empty workspace after relaunch.

## Native desktop

The macOS target shares the domain, SwiftData record types and mutation
boundary with iPhone and iPad, but has a separate native SwiftUI window
composition using NavigationSplitView. Selection and editor presentation remain per-window desktop view state; stage
filtering uses the shared app-owned preference, while mutation and workflow
rules stay in the common store. Each platform's app target owns its own local data store;
there is no cross-device synchronization.


## Schedule presentation preference

The app root owns a single main-actor `@Observable SchedulePreferences`
instance through `@State`; both native platforms inject it into the view
environment. The mobile stage picker uses `@Bindable` to project the
existing reference into a two-way selection binding; Mac sidebar buttons
mutate the same preference directly. There is no duplicate view model or
SwiftData schema migration.

The optional stage value defaults to all stages and reads/writes one
app-specific UserDefaults key. Unknown stored values fall back to all
stages. A filtered projection preserves the original group and item order
and removes empty days; records, IDs, global stage totals and the seven-day
overview remain unchanged. Rescheduling preserves stable UUID selection.
An explicit filter change may clear an incompatible Mac detail selection;
after a successful create or workflow edit which would hide the affected
item, the filter resets to all so the item remains visible.

The preference is per application installation, not cloud sync. DEBUG
hosted/UI-test launches use a memory-only preference, and unit tests inject
unique disposable UserDefaults suites rather than changing standard defaults.
The shared privacy manifest declares app-only UserDefaults access, reason
CA92.1 ([Apple documentation](https://developer.apple.com/documentation/bundleresources/app-privacy-configuration/nsprivacyaccessedapitypes/nsprivacyaccessedapitypereasons)).


## Authenticated schedule count App Intent

Both application targets compile `UpcomingScheduleCountIntent` and
`CreatorFlowShortcuts`. The intent returns a typed Int and a minimal dialog.
The seven-calendar-day window includes today, excludes the boundary at the
start of day eight and excludes Published content. It uses the store's
injected clock and session calendar (including DST). It does not consult
the stage preference or return title, caption, campaign or record IDs.

The app bootstrap installs its successfully opened, main-actor ContentStore
in a weak process-local `ScheduleIntentAccess` reference. A bootstrap failure
clears that reference; subsequent retry supplies the replacement store.
The intent runs on the main actor against existing committed value snapshots;
it never creates its own model container, opens a separate disk path, changes
the selected item, seeds independently, or writes a record. A missing workspace
throws instead of returning a misleading zero. Tests inject a separate access
object rather than modifying app-global registration.

Foreground execution is requested via supportedModes on iOS/macOS 26+ and
openAppWhenRun for older deployment targets. The intent requires local device
authentication. No new entitlements, App Groups, background extension, schema
migration or privacy manifest changes are needed. The requested count is
returned to the OS; there is no app-managed external transfer. The actual
OS-mediated launch, registration and authentication behavior has not been
exercised. See [Apple's App Intent runtime modes](https://developer.apple.com/documentation/appintents/configuring-the-runtime-behavior-of-your-app-intents)
and [local device authentication](https://developer.apple.com/documentation/appintents/intentauthenticationpolicy/requireslocaldeviceauthentication).
