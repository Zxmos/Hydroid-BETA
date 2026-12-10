# HydroReap

## Mobile app

The maintained Flutter client is in [`harvester_app/`](./harvester_app/).
See its [setup and release instructions](./harvester_app/README.md).

### Test in a local browser (no APK)

Requirements: Node.js 22+, Flutter, and Chrome/Edge. From PowerShell at the
repository root:

```powershell
.\scripts\start_local_web_test.ps1
```

Open `http://127.0.0.1:5000` in a browser. The script starts an API bound only
to `127.0.0.1:3000`, plus the Flutter web preview. It creates a separate local
test database under `%LOCALAPPDATA%\HydroReap\local-web-test`; this does not use
the production Render service or the root production database. Press Ctrl+C in
the same PowerShell window to stop both services. The local test database
remains on disk for reuse.

The script generates a local-only account on first run and prints its email and
password in the PowerShell window. These credentials are saved under the local
test data directory, not in the repository. The `.test` address cannot receive
email and the account is not a real service account. Use the registration page
to test signup with a different address, then sign out and log back in to test
login. Pair a sample machine manually (for example `FH-004`) or open
`http://127.0.0.1:3000/qr/QR_Code_Sheet.html` for the sample QR sheet. Demo
Mode is simulated and does not control hardware.

### Test APK

The optimized test APK is checked in at
[`test-artifacts/HydroReap-test.apk`](./test-artifacts/HydroReap-test.apk).
It uses the test-only package ID `com.company.hydroreap.test`, the standard
Android debug signing key, and the Android-emulator API URL
`http://10.0.2.2:3000`. It is not production-signed and must not be published.
Start the local test script on the host machine before signing in from an
Android emulator. The artifact has local-test cleartext HTTP enabled only for
the emulator-to-host API connection; normal builds keep it disabled.

For another local test build, supply signing values in your local environment
and enable the test-only cleartext switch. Do not put signing passwords or keys
in the repository. Use an organization-owned package ID and a private upload
key for any real release.

## Cloud server

The Node.js server stores accounts, paired machines, and usage history in SQLite. It requires Node.js 22 or newer.

### Configure and run

Set a private JWT signing secret of at least 32 bytes before starting the server. For browser-based clients, set `APP_ORIGINS` to a comma-separated list of exact allowed origins; native Android clients do not normally send an `Origin` header.

PowerShell example:

```powershell
node -e "console.log(require('crypto').randomBytes(32).toString('hex'))"
$env:JWT_SECRET = "<paste the generated secret here>"
$env:APP_ORIGINS = "https://your-client.example"
npm start
```

Generate the secret once and keep it in a secret manager or the hosting provider's environment settings; changing it invalidates issued tokens. On Render, configure `JWT_SECRET` and, if needed, `APP_ORIGINS` as environment variables. Set `RENDER_DISK_PATH` to a persistent disk mount so the SQLite database survives service restarts and deployments. The current Render service is on the free plan and does not declare a persistent disk, so provision one before relying on server-local SQLite for production data.

### Authentication API

Registration and login are available at both `/api/register` and `/register`, and `/api/login` and `/login`. Registration accepts `name`, `farm`, `email`, and `password`; login accepts `email` (or `emailOrId`) and `password`. Both return a bearer `token`. Passwords must be at least 8 characters and no more than 72 UTF-8 bytes.

Send authenticated requests with `Authorization: Bearer <token>`. Machine updates (`/api/machines` or `/machine/update`), history (`/api/history`), sync (`/api/sync`), and whole-store sync (`/api/store`) require a valid token and are restricted to that account's data. Tokens expire after 12 hours. `/api/health` remains public and does not expose account data.

### Existing data

On first startup, existing `hydroreap_cloud_db.json` records and legacy SQLite tables are migrated into the new SQLite schema; imported passwords are hashed. The old JSON file is not modified or deleted by the migration. Back it up, then securely remove it from the server after confirming the SQLite data, because it may still contain plaintext passwords. Do not commit the JSON database, SQLite database, signing secret, or other production data to source control.