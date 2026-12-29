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
composition using NavigationSplitView. Selection, stage filtering and editor
presentation remain desktop view state; mutation and workflow rules stay in
the common store. Each platform's app target owns its own local data store;
there is no cross-device synchronization.
