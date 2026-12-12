# HydroReap Architecture and Roadmap

## Current architecture

`harvester_app/` is the mobile client. It uses Flutter Material, Riverpod,
GoRouter, a typed HTTP client, secure token storage, and `mobile_scanner`.
The root `server.js` remains the Node.js API and SQLite persistence layer.
The existing APK is a reference artifact, not the maintained mobile source.

```text
Flutter screens
    ↓
GoRouter + Riverpod feature controllers
    ↓
API client ─── secure session storage
    ↓
Node.js API ─── SQLite
```

Keep the backend and Flutter client as separate deployable components. Do not
add a second Flutter/Android implementation or use `/store` as an offline merge
protocol. Whole-store `PUT` replaces the authenticated user's supplied
machine/history records, so an incomplete payload can delete data.

## Roadmap status

| Phase | Status | Evidence / remaining work |
|---|---|---|
| 1. Product boundaries | Partial | Flutter is the active client and physical control is explicitly gated. Confirm publisher/package ID, offline requirements, and account recovery policy. |
| 2. App foundation | Implemented | Screenshot-aligned mobile navigation/menu and fleet/settings/profile layouts, exact Moon Blue/Steel Blue/Midnight Navy palette, persisted dark-by-default theme, Riverpod, GoRouter, and API configuration. Release still needs the publisher-owned application ID. |
| 3. API and authentication | Implemented; production hardening open | Registration/login, secure JWT persistence, HTTP API, 12-hour expiry handling, per-process IP rate limits. Password recovery, token revocation, and shared/distributed throttling are not implemented. |
| 4. Fleet/history | Implemented online | Authenticated sync/upsert/history operations and UI exist. No local database cache or conflict policy. |
| 5. QR pairing | Implemented | Four-step camera/manual-ID flow, payload parsing, operator confirmation, and authenticated machine upsert. QR pairing identifies an ID; it does not authenticate physical hardware. |
| 6. Telemetry and controls | Demo / blocked on hardware definition | Server stores client-submitted telemetry. Machine detail is read-only; Demo Mode has interactive local movement/tilt/throttle simulation. No verified device protocol or live hardware command path exists. |
| 7. Quality and release | In progress | Backend and Flutter automated checks pass. Release APK build is blocked by local Android toolchain configuration; production signing is now fail-closed but requires publisher secrets. No physical-device release test is recorded. |

## Next workflow

1. Owner supplies the organization-owned Android application ID and provisions
   an upload keystore outside source control.
2. Resolve remaining Android SDK package metadata/license issues. The workspace
   currently uses JDK 21 with Android Gradle Plugin 8.9.1; run
   `flutter doctor -v` and complete a debug build.
3. Configure persistent backend storage only after approving the hosting plan
   and backup/restore procedure. Do not rely on ephemeral Render storage for
   production SQLite data.
4. Confirm whether the product is online-only. If offline operation is
   required, define merge direction, record-level conflicts, deletion behavior,
   stale-data messaging, and retry rules before implementing a local cache.
5. Before real telemetry/control, define and test device identity, transport,
   authorization, command acknowledgement, timeouts, safe states, and a
   hardware-independent emergency stop. Until then keep controls in Demo Mode.
6. Decide password recovery and session-revocation requirements, then select an
   email provider/token strategy and shared rate-limit/monitoring approach.
7. Run tests, analyzer, signed release build, merged-manifest review, and
   physical-device QR/network/reconnect tests before distribution.

## Current safeguards

- Flutter stores bearer tokens through the secure-storage plugin and handles
  unauthorized API responses by clearing the session.
- Main Android manifest declares Internet and camera permissions.
- Demo Mode labels simulated telemetry and controls; machine details state that
  physical actuator commands are disabled pending protocol verification.
- The backend scopes protected operations to the authenticated user and caps
  request body size. Registration/login have in-memory per-IP throttling.

## Decision gates

- Application ID and publisher-owned signing key must come from the publisher.
- A persistent Render disk or alternate database can incur cost; obtain owner
  approval before changing the service plan or provisioning storage.
- Do not add a local offline database until sync and deletion semantics are
  approved.
- Do not connect real actuators or describe app controls as an emergency stop
  without a verified hardware safety design.
