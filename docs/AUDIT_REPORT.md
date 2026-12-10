# HydroReap Current-State Audit

## Scope and verification

This update reviewed the Flutter source and tests, Android manifests and Gradle
configuration, Node.js server and tests, deployment manifest, and current
roadmap documents. The audit is source-based; it is not a penetration test,
hardware verification, or production deployment review.

Verification performed:

- `npm test`: 5 tests passed.
- `flutter analyze`: no issues found.
- `flutter test`: 20 tests passed.
- `flutter build apk --release` before correcting the local SDK/JDK settings:
  failed in Gradle after 8m 12s with `25.0.3`.
- Android `gradlew help --no-daemon`: succeeded under JDK 21, validating Gradle
  project configuration.
- Android `:app:assembleRelease --dry-run` without signing values: rejected
  with the expected missing-publisher-configuration message.
- The app's local SDK path and Flutter SDK/JDK selection were corrected to the
  installed Android SDK (`D:\Jomarie\Android\Sdk`) and JDK 21.
- `flutter doctor -v` now detects Android SDK 36.1.0, platform 36, and
  Build-Tools 36.1.0, but reports Android license status unknown.
- `flutter doctor --android-licenses` did not complete: the installed
  `sdkmanager` redirects to the newer Android CLI, which says `--licenses` is
  no longer supported and exits with a native failure. The owner's license
  authorization was not completed by this command.
- Attempting to download a Flutter-compatible legacy SDK manager from Google's
  official repository failed because the connection was aborted; no legacy
  tools were installed.
- A debug APK build did not complete; it repeatedly attempted NDK setup and
  reported duplicate/inconsistent SDK package locations. It was stopped after
  more than 12 minutes without an APK result.

## Executive summary

The mobile app is no longer a counter starter. It now has authentication,
secure session persistence, API integration, fleet and history screens, QR
camera scanning with manual fallback, a settings screen, and a clearly
simulated Demo Mode. The backend remains the existing Node.js/SQLite service.
The previous audit and feature matrix described an earlier project state and
have been replaced with current findings.

The application had a mispointed SDK path and was using JDK 25; those settings
are corrected locally to the existing SDK and JDK 21. A successful Android
build is still unverified because SDK metadata/NDK setup stalls and license
status is unknown. A production release also needs an owner-provided
application ID and organization-controlled signing key. Hosting durability,
offline sync, account recovery/revocation, and physical hardware integration
remain decisions or implementation gates.

## Confirmed implementation

| Area | Current state |
|---|---|
| Flutter architecture | Riverpod state/controllers, GoRouter, theme, feature-oriented screens. |
| Authentication | Registration/login through the API, secure token storage, session restoration, 401 expiry handling, logout. |
| API client | Typed auth, sync, machine upsert, history add/clear, timeouts, and 304/ETag handling. |
| Fleet/QR/history | Authenticated machine synchronization and pairing, camera QR scanner with manual fallback, usage history UI. |
| Demo/safety | Simulator is isolated and labeled simulated; machine details explicitly say physical actuator/E-stop commands are disabled. |
| Android permissions | Main manifest includes Internet and camera permissions; camera feature is optional. |
| Backend | Node 22+ API, SQLite, password hashing, JWT authorization, user-scoped records, input bounds, and per-process IP-based login/register throttling. |
| Automated checks | Five Node tests and twenty Flutter tests pass; Flutter static analysis passes. |
| Android release | Uses debug signing in the old configuration; release signing has now been configured to require publisher credentials and a non-example app ID. No signed release was produced. |
| Hosting | `render.yaml` remains on the free plan with no declared persistent disk. Production data durability is not established. |

## Important limits

- Machine data is stored by the API, but the inspected server does not receive
  verified physical-device telemetry. Values submitted by the app are not proof
  of live hardware measurements.
- QR scanning registers a machine ID; it is not device authentication.
- Demo Mode values and controls are local simulations. No real command channel,
  acknowledgement protocol, or hardware emergency-stop integration was found.
- There is no local SQLite cache or defined offline conflict/deletion policy.
  An offline-restored JWT does not imply that machine/history data is available
  offline.
- The backend `/store` `PUT` replaces the authenticated user's provided
  machine/history data; empty or stale arrays can remove records.
- Backend in-memory rate limiting is not shared across instances and resets
  when the process restarts.

## Required next steps

1. Resolve the duplicate/inconsistent Android SDK package metadata, confirm
   SDK license status with the owner, and complete a debug build before
   retrying release. This workspace currently uses JDK 21; avoid JDK 25 with
   the configured Android Gradle Plugin 8.9.1.
2. Obtain the publisher's final application ID and create/manage the upload
   keystore through a secret manager. Verify the signed app bundle on hardware.
3. Obtain approval for persistent production storage and a backup/restore plan.
4. Decide online-only versus offline operation and define sync semantics before
   adding local persistence.
5. Decide password recovery and session revocation needs; add shared
   rate-limiting/monitoring if deployment is multi-instance or public.
6. Keep physical control disabled until device protocol and safety behavior
   have been specified and verified.

See [ARCHITECTURE_PLAN.md](./ARCHITECTURE_PLAN.md),
[FEATURE_MATRIX.md](./FEATURE_MATRIX.md), and
[SECURITY_FINDINGS.md](./SECURITY_FINDINGS.md).
