# ADR-014: xtool SwiftPM app product and notes composition

- Status: Accepted for the initial WSL2/xtool app migration; native build validation pending
- Date: 2026-11-14

## Context

The project had a tested `JarvisCore` SwiftPM library, but the SwiftUI app and native adapters were outside any SwiftPM target. The previous setup note described an executable product, but xtool's current first-party sample bundles an iOS app from a SwiftPM library product containing the `@main` SwiftUI `App` type. The local notes core was complete but had no native list/editor UI or app composition root.

## Decision

- Preserve `JarvisCore`, its CSQLite dependency and all existing tests.
- Add a separate `JarvisApp` SwiftPM library product/target rooted at `JarvisApp/`; keep the `@main` SwiftUI entry point in that target.
- Add `xtool.yml` selecting `product: JarvisApp`, with `infoPath` pointing to the app's privacy usage-description plist.
- Use `com.example.jarvis` only as a temporary bundle-ID placeholder. Replace it with a user-selected identifier before signing/installing.
- Add `JarvisAppServices` as the composition root. It constructs the protected notes repository and registers `LocalNotesToolExecutor` and `EventKitToolExecutor` with `ToolExecutionCoordinator`.
- Add a Notes tab backed by the same repository. Assistant access to notes is off by default; a user-controlled setting grants `notes.read` and `notes.write`, and the app refreshes permission snapshots before tool submission and confirmation.
- Keep UI/framework files conditionally compiled so the package's platform-independent core and package graph can still be validated on Linux. This is not a substitute for an iOS SDK build.

## Consequences

- The project now has a concrete xtool app product and app composition boundary without changing core tool contracts.
- Notes CRUD is accessible from the app UI and to the on-device agent only after explicit opt-in; update/delete still require one-shot confirmation.
- The Info.plist includes only the currently implemented EventKit full-access descriptions. Microphone/speech descriptions must be added when those integrations are implemented; do not request unused permissions early.
- The temporary bundle ID must be changed before a real signing/install flow.
- Linux tests can validate the core and SwiftPM graph but cannot type-check SwiftUI, EventKit, Info.plist merging, iOS SQLite linking or complete file protection.
- WSL2 status, Swift 6.4+, xtool, iOS SDK download/authentication and physical-device validation remain external gates.

## Alternatives considered

- SwiftPM executable product: not used; xtool's current first-party sample uses a library product containing the app entry point.
- Move all core files into the app target: rejected because it would weaken platform-independent testing and duplicate package boundaries.
- Grant assistant note access automatically: rejected; the user must opt in.

## References

- xtool first-app tutorial: https://github.com/xtool-org/xtool/blob/main/Documentation/xtool.docc/First-app.tutorial
- xtool app bundle and Info.plist configuration: https://github.com/xtool-org/xtool/blob/main/Documentation/xtool.docc/Control.md
