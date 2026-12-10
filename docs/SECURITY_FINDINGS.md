# HydroReap Security and Release Readiness

Findings are based on inspected source/configuration and automated tests. This
is not a penetration test or a review of the deployed Render environment.

## High priority before production

### H1 — Publisher identity and release key are not yet configured

Release builds now use a dedicated signing configuration and fail closed unless
the publisher supplies a non-example Android application ID, upload keystore,
alias, and passwords through environment variables. No keystore or signing
secret is committed or created by this change. The publisher must create and
back up the key through an approved secret-management process and verify the
resulting artifact.

### H2 — SQLite persistence is not provisioned for production

`render.yaml` uses the free plan and declares no persistent disk. The backend
uses `RENDER_DISK_PATH` when provided and otherwise writes under the application
directory. Do not rely on ephemeral storage for account/history durability.
Approve hosting cost and backup/restore requirements before provisioning.

### H3 — Legacy JSON may retain plaintext credentials

The migration hashes imported passwords in SQLite but leaves the source
`hydroreap_cloud_db.json` unchanged. If present in a deployment, it may retain
plaintext credentials. Back it up, verify migration, then securely remove or
quarantine it under the approved retention process.

### H4 — Whole-store sync can replace user data

Authenticated `PUT /store` replaces the submitted machine/history records for
that user. A stale or incomplete payload can clear data. Do not use it as an
offline merge endpoint.

### H5 — Physical hardware safety is not verified

There is no verified device identity, command authorization/transport,
acknowledgement, timeout, fail-safe, or hardware emergency-stop contract.
Demo Mode is explicitly simulated and machine details state that physical
commands are disabled. Keep that boundary until a hardware safety design is
tested; an app/cloud connection must not be the only emergency stop.

## Medium priority

### M1 — Authentication rate limiting is process-local

The backend has in-memory IP-based limits on registration and login (default 25
attempts per 15-minute window per route/IP) and returns `429` with `Retry-After`.
Tests cover throttling. Limits are not shared across instances and reset on
restart; use a trusted proxy or shared limiter and monitor authentication
failures before multi-instance/public deployment. Avoid logging passwords,
tokens, or other credentials.

### M2 — Client-provided telemetry is not device-authenticated

Machine ID syntax and field lengths/numeric bounds are checked or clamped, but
the API accepts client-submitted values and timestamps. These values do not
establish that a physical device produced them. Define device authentication,
timestamp semantics, and validation before operational decisions rely on them.

### M3 — Password recovery and immediate session revocation are absent

JWTs expire after 12 hours. The client clears its token after an unauthorized
response, but the API has no password reset/recovery or token revocation
workflow. Decide account recovery and revocation requirements before
implementing a provider-specific workflow.

### M4 — Android build and release verification are incomplete

Flutter analysis and tests pass, but no Android APK was produced in this
session. The app's SDK path and JDK were corrected to the already-installed
Android SDK (API 36 / Build-Tools 36.1.0) and JDK 21. A debug build then stalled
while repeatedly attempting NDK setup and reporting duplicate/inconsistent SDK
metadata; `flutter doctor` also reports Android license status unknown. Resolve
the SDK metadata and license status. The installed Android CLI redirects
`sdkmanager` to a newer command that rejects Flutter's `--licenses` option, so
use Android Studio's SDK Manager or a Flutter-compatible command-line tools
version. The legacy tools download was attempted but the connection was
aborted. Then rebuild, inspect the merged release manifest, verify signing,
and test the installed app on devices.

### M5 — Offline behavior is not specified

There is no local machine/history cache or reconciliation policy. Do not add
local persistence until conflict, deletion, stale-data, and retry behavior have
been approved.

## Existing safeguards observed

- Password hashes use bcrypt; raw passwords are not stored for new registrations.
- JWTs are verified with HS256, expected issuer/audience, and a 12-hour expiry.
- Protected routes scope records to the authenticated user.
- Request bodies are capped; machine IDs are validated; machine/history strings
  and numeric values are bounded.
- CORS uses configured exact browser origins; protected routes still require
  bearer authentication.
- Flutter's main Android manifest declares Internet and camera permissions.
- The release configuration no longer signs with the debug key and refuses to
  produce a release without required publisher values.

## Resolved stale findings

- The previous report said the server had no auth throttling. The current source
  includes and tests per-process login/registration rate limiting.
- The previous report flagged recovery of renamed legacy SQLite tables as
  restart-unsafe. Current startup discovers `legacy_*` tables independently,
  and a regression test verifies a legacy user can log in when the new `users`
  table already exists. This does not replace a full production migration
  rehearsal and backup.
- The previous report said the main Android manifest lacked Internet
  permission. The current manifest includes Internet and camera permissions.

## Configuration checklist

1. Set a high-entropy `JWT_SECRET` in the deployment secret manager; never in
   Flutter code or source control.
2. Set exact browser `APP_ORIGINS`; configure HTTPS at the public endpoint.
3. Approve and configure durable SQLite storage and backups before production.
4. Provide a publisher-owned application ID and keep the upload keystore and
   passwords outside source control.
5. Add shared rate limiting/monitoring and decide password recovery/session
   revocation policy as required by the deployment.
6. Verify device protocol and hardware emergency-stop behavior before enabling
   any real machine controls.
