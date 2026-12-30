# CreatorFlow verification

Verified December 29, 2026 using Xcode 27.0 (27A266a), iOS 27.0 simulator.
The app targets iOS/iPadOS 17.0 and uses Swift 6 strict concurrency.

## Executed tests

Final iOS regression result after adding the Mac target: **13 passed, 0 failed, 0 skipped**, confirmed via Xcode's result
summary. Ten Swift Testing unit cases and three XCTest UI cases ran on an
iPhone 18 Pro simulator.

- First-launch seeding is idempotent and every stage is represented.
- Blank titles and oversized captions are rejected.
- Skipping workflow stages and marking ready without all preparation is rejected.
- Unchecking a ready item demotes it; it can recover.
- Content edits invalidate checks but date-only changes preserve readiness.
- Publication is manual and terminal, preserving a recorded timestamp.
- Day grouping respects injected UTC/New York calendars including DST.
- Injected save failure rolls back insertion and existing state changes; an
  unchanged snapshot remains safe and subsequent saves recover.
- A real temporary disk store is reopened after rescheduling a ready Reel;
  its UUID, caption, prep, stage and updated date persist. Deletion also persists.
- All examples including example published history can be deleted; the
  reopened empty workspace does not re-seed, and fresh independent creation works.
- UI: create a new independent Story and return to the schedule.
- UI: open and cancel a blank editor.
- UI: open the ready Reel, mark published locally, verify editing is locked,
  explicitly confirm deletion and verify removal from the schedule.

Local ignored result: `.build/CreatorFlow-iOSTests.xcresult`.
An earlier run caught invalidated SwiftData record references; revised
immutable snapshots and retained container passed the final full suite.
One intermediate UI test was corrected to distinguish the delete confirmation
button from the presenting button; the final suite exercises the real deletion.
The final branded iOS run logged SQLite's `vnode unlinked while in use` for
the temporary `EmptyWorkspace.store-shm` sidecar and `invalidated open fd`
immediately after the disk-reopen/deletion test. All assertions passed. The
warning concerns fixture cleanup (the temporary test directory is removed
while SQLite releases the sidecar), not the production store. The session
is not characterized as warning-free.

## Reproduce

From the repository root (substitute an installed compatible simulator):

```sh
xcodebuild -project ContentPlanner.xcodeproj -scheme ContentPlanner \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' \
  -parallel-testing-enabled NO -derivedDataPath .build/DerivedData \
  -resultBundlePath .build/LocalTests.xcresult CODE_SIGNING_ALLOWED=NO test
```

Use a fresh result-bundle path for subsequent runs.

```sh
xcodebuild -project ContentPlanner.xcodeproj -scheme ContentPlanner \
  -configuration Release -destination 'generic/platform=iOS' \
  -archivePath .build/ContentPlanner-Local.xcarchive \
  CODE_SIGNING_ALLOWED=NO archive
```

## Release build and screenshots

Unsigned Release archive succeeded, with embedded `PrivacyInfo.xcprivacy`,
bundle identifier `com.surfahub.contentplanner` and minimum iOS 17.0.
Local ignored archive: `.build/CreatorFlow-iOS.xcarchive`.

The screenshots are from the actual running app using the original fictional
editorial examples. Four iPhone screenshots were exported from final passing
UI tests; the iPad Pro 13-inch (M5) dashboard screenshot was captured from
the same built app in an isolated demo launch. All five were visually reviewed.
The simulator status bar was normalized to 9:41 for capture.

## Not verified

No physical-device, signed-install, App Store submission, VoiceOver or
large Dynamic Type interaction audit was performed. The native share-sheet
control exists; selecting an external share destination and receiving-app
behavior were not exercised. iPad launch/adaptive dashboard layout was
visually checked, not the full iPad UI suite. Older iOS runtime execution was
not tested; 17.0 is the deployment target, not a claim of tested compatibility
on every supported version. No live social platform connection exists.

## Native macOS

The dedicated native macOS target shares the same store and core tests, not
Mac Catalyst. The desktop UI has a resizable three-column workspace, a
seven-day overview, stage filtering, a date-grouped schedule and selected
item detail. A separate Mac editor provides keyboard-accessible new, save and
cancel actions. The desktop target deploys to macOS 14.0 or later.

Executed on arm64 macOS 27.3: final hosted unit suite **10 passed, 0 failed**.
Local ignored result: `.build/CreatorFlow-MacTests.xcresult`.
The Debug executable was launched in isolated in-memory demo mode, observed
running for five seconds, then terminated. This is a process-launch smoke
check, not an automated desktop interaction test. An app-only bitmap capture
attempt did not return a usable image; no desktop screenshot is claimed.

The native unsigned Mac Release archive succeeded with an arm64/x86_64
universal executable, minimum macOS 14.0 and embedded privacy manifest.
Local ignored archive: `.build/CreatorFlow-Mac.xcarchive`.
Only arm64 runtime execution was tested; Intel and macOS 14 execution were
not verified. No distribution signature, notarization, App Sandbox configuration
for Mac App Store submission or desktop accessibility interaction audit was performed.

```sh
xcodebuild -project ContentPlanner.xcodeproj -scheme ContentPlannerMac \
  -destination 'platform=macOS,arch=arm64' \
  -derivedDataPath .build/DerivedDataMac CODE_SIGN_IDENTITY=- test
```

```sh
xcodebuild -project ContentPlanner.xcodeproj -scheme ContentPlannerMac \
  -configuration Release -destination 'generic/platform=macOS' \
  -archivePath .build/ContentPlannerMac-Local.xcarchive \
  CODE_SIGNING_ALLOWED=NO archive
```


## Persisted schedule stage filter — December 30, 2026

Verified against baseline commit 7a9f7a1; SwiftData schema and prior captures
unchanged. New shared preference is app-local and defaults to all stages.

- Native macOS hosted suite: **13 passed, 0 failed, 0 skipped** (10 baseline
  + three new regression cases), confirmed from the final Xcode result bundle.
- New cases cover isolated UserDefaults reload/reset/unknown values, filtering
  and rescheduling while keeping the same record UUID, and clearing only an
  incompatible filter to reveal an edited item. These are domain/selection
  identity checks, not automated desktop interaction tests.
- iOS/iPadOS Debug app and both test targets: **build-for-testing succeeded**
  for the arm64 iOS simulator destination. No simulator was booted and no
  updated iOS UI tests, real picker interaction, screenshots, physical device
  or new Release archive was run.
- PrivacyInfo.xcprivacy passed plist validation; CA92.1 was present in both
  final build products. No new collection or tracking declarations.

The final macOS log again emitted SQLite's `vnode unlinked while in use`
and `invalidated open fd` for the existing temporary
`EmptyWorkspace.store-shm` disk-test sidecar during cleanup. All assertions
passed; this is the baseline fixture cleanup warning, not a newly observed
production data issue. The log is not described as warning-free.

Local ignored result: `.build/CreatorFlow-StageFilter-FinalMacTests.xcresult`.
Build log: `.build/StageFilter-FinaliOSBuild.log`.

```sh
xcodebuild -project ContentPlanner.xcodeproj -scheme ContentPlannerMac   -destination 'platform=macOS,arch=arm64' -jobs 2   CODE_SIGN_IDENTITY=- test

xcodebuild -project ContentPlanner.xcodeproj -scheme ContentPlanner   -destination 'generic/platform=iOS Simulator' -jobs 2   ARCHS=arm64 ONLY_ACTIVE_ARCH=YES CODE_SIGNING_ALLOWED=NO build-for-testing
```

The baseline screenshots and Release archives above are historical evidence,
not screenshots or archives of this change.


## Upcoming Content Count App Intent — December 30, 2026

All 37 existing tracked blobs were matched against published baseline
741175fea01b13725d05a566ca7b80b4008ba0b6 before edits, including the ten
previously published but locally uncommitted schedule-filter changes.
No existing published change was reset.

- Native macOS Debug build succeeded. Hosted suite: **16 passed, 0 failed,
  0 skipped**, verified with xcresulttool (13 prior + 3 new).
- New tests exercise the seven-civil-day window across DST, exact start/end
  boundaries and exclusion of Published entries; direct `perform()` invocation
  returns an Int from isolated synthetic SwiftData snapshots, reflects a committed
  workflow change, and distinguishes zero from an unavailable workspace.
  The intent itself does not mutate snapshots.
- iOS/iPadOS Debug app and both test targets: **build-for-testing succeeded**
  for generic arm64 iOS simulator, without booting a simulator.
- Both app products contain `Metadata.appintents/extract.actionsdata` with
  UpcomingScheduleCountIntent, Upcoming Content Count and the shortcut phrase.
  This is build-time metadata extraction, not verified OS registration.
- No system Shortcuts or Siri invocation, foreground/lock-screen authentication
  test, physical device, new screenshot or Release archive was performed. Hosted
  Mac tests use the existing in-memory DEBUG workspace and local ad-hoc signing
  required by the test host; no distribution signing or entitlement changes.
- The existing temporary SQLite sidecar cleanup warning (“vnode unlinked while
  in use”, “invalidated open fd”) recurred in the old empty-workspace disk test;
  all assertions passed.

Ignored local evidence: `.build/StageIntentMacBuild.log`,
`.build/StageIntentMacTests.log`, `.build/CreatorFlow-ScheduleIntent-MacTests.xcresult`,
`.build/StageIntentiOSBuild.log`.

Commands (Xcode 27 toolchain, jobs=2, low priority):

```sh
xcodebuild -project ContentPlanner.xcodeproj -scheme ContentPlannerMac \
  -destination 'platform=macOS,arch=arm64' -jobs 2 CODE_SIGN_IDENTITY=- test

xcodebuild -project ContentPlanner.xcodeproj -scheme ContentPlanner \
  -destination 'generic/platform=iOS Simulator' -jobs 2 \
  ARCHS=arm64 ONLY_ACTIVE_ARCH=YES CODE_SIGNING_ALLOWED=NO build-for-testing
```

No new user data, device settings, network traffic or personal content was
accessed for this work. The prior screenshots/archives remain historical.
