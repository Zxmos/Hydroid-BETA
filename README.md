# HydroReap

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