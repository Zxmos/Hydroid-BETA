# HydroReap Feature Matrix

This matrix describes the current checked-in source. It does not infer behavior
from the compiled root APK.

| Feature | Node backend | Flutter client | Status / caveat |
|---|---|---|---|
| Registration | `/register`, `/api/register`; bcrypt password hash and JWT. | Registration form, API call, secure session storage. | Implemented end to end. |
| Login/session | `/login`, `/api/login`; email or operator ID; JWT expires in 12 hours. | Login form, secure token restore, logout, handles 401 expiry. | Implemented; no password reset or server-side token revocation. |
| Authorization | JWT protected routes and account-scoped machine/history operations. | Bearer auth header on protected API calls. | Implemented; automated coverage exists. |
| Fleet sync | `/sync` returns the authenticated user's machines/history; ETag support. | Fleet state/controller and refresh flow. | Implemented online; no durable offline cache. |
| Pair machine | Authenticated `/machines` upsert. | Four-step camera/manual-ID flow with ID confirmation, optional label/location, and pairing result. | Implemented as ID registration, not proof of device identity. |
| Usage history | Authenticated add/clear and sync. | History display and clear confirmation. | Implemented. |
| Operator profile | Authenticated operator fields and account-scoped history. | Profile summary, paired-unit count, site/role, and recent activity. | Implemented from available account data; no certification or device identity is inferred. |
| Telemetry | Stores client-submitted machine fields and updated time. | Machine details display synced fields. | No verified physical telemetry feed; don't describe values as live hardware data without provenance. |
| Controls / emergency stop | No verified hardware command or acknowledgement protocol. | No physical commands; Demo Mode controls are locally simulated. | Physical controls remain intentionally disabled. |
| Offline support | Server-side SQLite only. | Secure token storage; no local machine/history database. | Offline policy and merge/deletion semantics remain undecided. |
| Rate limiting | In-memory IP-based limits on login and registration (default 25 attempts per 15 minutes per route/IP). | Displays API errors. | Implemented for one process; shared/distributed limits and monitoring remain open. |
| Android network/camera | N/A | Main manifest declares Internet and camera; scanner has manual fallback. | Source configured; must still test on physical devices. |
| Branding/layout & appearance | N/A | Screenshot-aligned fleet, controller, pairing, settings, and profile layouts; Midnight Navy `#29344D`, Steel Blue `#7186A8`, and Moon Blue `#C5D4E8`; persisted dark-by-default appearance and central mobile menu. | Implemented; accessibility/contrast and physical-device sizing should be included in release QA. |
| Production signing | N/A | Release build now requires publisher app ID and upload-keystore variables; debug signing removed. | Configuration is fail-closed; publisher must provide valid values and verify signed artifact. |
| Hosting durability | SQLite selected through `RENDER_DISK_PATH`. | API client expects reachable service. | Render free plan declares no persistent disk; production durability is not configured. |
| Automated tests | 5 Node tests pass. | 20 Flutter tests pass; `flutter analyze` is clean. | Current test suite passes; Android release/device verification remains blocked/pending. |

## Backend sync safety

The authenticated `PUT /store` route replaces the supplied machine/history
records for the current user. Do not wire it to a client cache as an implicit
merge. Prefer the implemented machine upsert and explicit history operations
until a versioned synchronization and deletion policy is designed.
