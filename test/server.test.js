const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const os = require("node:os");
const path = require("node:path");
const Database = require("better-sqlite3");
const { createHydroReapApp } = require("../server");

const TEST_SECRET = "0123456789abcdef0123456789abcdef0123456789abcdef";

async function startTestServer(extraOptions = {}) {
  const tempDir = fs.mkdtempSync(path.join(os.tmpdir(), "hydroreap-test-"));
  const app = createHydroReapApp({
    dataDir: tempDir,
    staticRoot: path.resolve(__dirname, ".."),
    jwtSecret: TEST_SECRET,
    rateLimitMax: extraOptions.rateLimitMax ?? 50,
    rateLimitWindowMs: extraOptions.rateLimitWindowMs ?? 60_000,
    ...extraOptions
  });
  await app.init();
  await new Promise((resolve) => app.server.listen(0, "127.0.0.1", resolve));
  const address = app.server.address();
  const baseUrl = `http://127.0.0.1:${address.port}`;

  return {
    baseUrl,
    tempDir,
    async cleanup() {
      await app.close();
      fs.rmSync(tempDir, { recursive: true, force: true });
    }
  };
}

test("health, registration, login, auth isolation, machines, history, and ETag sync", async (t) => {
  const srv = await startTestServer();
  t.after(() => srv.cleanup());

  // 1. Health check
  const healthRes = await fetch(`${srv.baseUrl}/api/health`);
  assert.equal(healthRes.status, 200);
  assert.equal(healthRes.headers.get("x-content-type-options"), "nosniff");
  const healthJson = await healthRes.json();
  assert.equal(healthJson.ok, true);

  // 2. Protected route rejects missing token
  const unauthRes = await fetch(`${srv.baseUrl}/api/sync`);
  assert.equal(unauthRes.status, 401);

  // 3. Register operator A
  const regRes = await fetch(`${srv.baseUrl}/api/register`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      name: "Alice Operator",
      farm: "North Pond",
      email: "alice@hydroreap.test",
      password: "Password123!"
    })
  });
  assert.equal(regRes.status, 201);
  const regBody = await regRes.json();
  assert.equal(regBody.ok, true);
  assert.ok(regBody.token);
  assert.match(regBody.user.operatorId, /^OP-\d{4}$/);

  // 4. Duplicate registration rejected
  const dupRes = await fetch(`${srv.baseUrl}/register`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      name: "Alice",
      farm: "North Pond",
      email: "alice@hydroreap.test",
      password: "Password123!"
    })
  });
  assert.equal(dupRes.status, 409);

  // 5. Login via operatorId and reject bad password
  const badLogin = await fetch(`${srv.baseUrl}/api/login`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ emailOrId: regBody.user.operatorId, password: "WrongPassword" })
  });
  assert.equal(badLogin.status, 401);

  const loginRes = await fetch(`${srv.baseUrl}/api/login`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ emailOrId: regBody.user.operatorId, password: "Password123!" })
  });
  assert.equal(loginRes.status, 200);
  const loginBody = await loginRes.json();
  assert.equal(loginBody.user.email, "alice@hydroreap.test");
  const token = loginBody.token;

  // 6. Reject cross-account sync and invalid machine ID
  const crossSync = await fetch(`${srv.baseUrl}/api/sync?email=bob@hydroreap.test`, {
    headers: { Authorization: `Bearer ${token}` }
  });
  assert.equal(crossSync.status, 403);

  const badMachine = await fetch(`${srv.baseUrl}/api/machines`, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      Authorization: `Bearer ${token}`
    },
    body: JSON.stringify({ id: "INVALID ID WITH SPACES!" })
  });
  assert.equal(badMachine.status, 400);

  // 7. Upsert machine with bounded telemetry
  const machineRes = await fetch(`${srv.baseUrl}/api/machines`, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      Authorization: `Bearer ${token}`
    },
    body: JSON.stringify({
      id: "fh-004",
      name: "Harvester Alpha",
      pond: "Sector B",
      status: "Standby",
      battery: 150,
      harvestedKg: -5
    })
  });
  assert.equal(machineRes.status, 200);
  const machineBody = await machineRes.json();
  assert.equal(machineBody.machine.id, "FH-004");
  assert.equal(machineBody.machine.battery, 100);
  assert.equal(machineBody.machine.harvestedKg, 0);

  // 8. Sync returns machine and valid ETag; If-None-Match returns 304
  const sync1 = await fetch(`${srv.baseUrl}/api/sync`, {
    headers: { Authorization: `Bearer ${token}` }
  });
  assert.equal(sync1.status, 200);
  const etag = sync1.headers.get("etag");
  assert.ok(etag);
  const sync1Json = await sync1.json();
  assert.equal(sync1Json.machines.length, 1);

  const sync2 = await fetch(`${srv.baseUrl}/api/sync`, {
    headers: {
      Authorization: `Bearer ${token}`,
      "If-None-Match": etag
    }
  });
  assert.equal(sync2.status, 304);

  // 9. History add and clear
  const histAdd = await fetch(`${srv.baseUrl}/api/history`, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      Authorization: `Bearer ${token}`
    },
    body: JSON.stringify({
      machineId: "FH-004",
      machineName: "Harvester Alpha",
      action: "QR Paired",
      details: "Paired via unit test"
    })
  });
  assert.equal(histAdd.status, 201);

  const sync3 = await fetch(`${srv.baseUrl}/api/sync`, {
    headers: {
      Authorization: `Bearer ${token}`,
      "If-None-Match": etag
    }
  });
  assert.equal(sync3.status, 200);
  const sync3Json = await sync3.json();
  assert.equal(sync3Json.history.length, 1);

  const histDel = await fetch(`${srv.baseUrl}/api/history`, {
    method: "DELETE",
    headers: { Authorization: `Bearer ${token}` }
  });
  assert.equal(histDel.status, 200);
});

test("rate limiter blocks excessive login attempts with 429", async (t) => {
  const srv = await startTestServer({ rateLimitMax: 2, rateLimitWindowMs: 60_000 });
  t.after(() => srv.cleanup());

  for (let i = 0; i < 2; i++) {
    const res = await fetch(`${srv.baseUrl}/login`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ email: "nobody@hydroreap.test", password: "Password123!" })
    });
    assert.equal(res.status, 401);
  }

  const limited = await fetch(`${srv.baseUrl}/login`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ email: "nobody@hydroreap.test", password: "Password123!" })
  });
  assert.equal(limited.status, 429);
  assert.ok(limited.headers.get("retry-after"));
});

test("legacy_users table is recovered even if users table already exists", async (t) => {
  const tempDir = fs.mkdtempSync(path.join(os.tmpdir(), "hydroreap-legacy-"));
  let app;
  t.after(async () => {
    if (app) await app.close();
    fs.rmSync(tempDir, { recursive: true, force: true });
  });

  const dbPath = path.join(tempDir, "hydroreap_cloud.db");
  const legacyDb = new Database(dbPath);
  legacyDb.exec(`
    CREATE TABLE legacy_users (
      email TEXT,
      operator_id TEXT,
      name TEXT,
      farm TEXT,
      password TEXT,
      role TEXT,
      total_harvested_kg REAL
    );
    CREATE TABLE users (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      username TEXT NOT NULL COLLATE NOCASE UNIQUE,
      operator_id TEXT NOT NULL COLLATE NOCASE UNIQUE,
      password_hash TEXT NOT NULL,
      profile_json TEXT NOT NULL
    );
  `);
  legacyDb.prepare(
    "INSERT INTO legacy_users VALUES (?, ?, ?, ?, ?, ?, ?)"
  ).run("legacy@hydroreap.test", "OP-7777", "Legacy User", "East Pond", "LegacyPass123", "Operator", 12.5);
  legacyDb.close();

  app = createHydroReapApp({ dataDir: tempDir, jwtSecret: TEST_SECRET });
  await app.init();
  await new Promise((resolve) => app.server.listen(0, "127.0.0.1", resolve));
  const baseUrl = `http://127.0.0.1:${app.server.address().port}`;

  const loginRes = await fetch(`${baseUrl}/api/login`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ email: "legacy@hydroreap.test", password: "LegacyPass123" })
  });
  assert.equal(loginRes.status, 200);
  const body = await loginRes.json();
  assert.equal(body.user.operatorId, "OP-7777");
});

test("store GET/PUT enforces owner scoping and updates profile/machines/history", async (t) => {
  const srv = await startTestServer();
  t.after(() => srv.cleanup());

  const regRes = await fetch(`${srv.baseUrl}/api/register`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      name: "Bob Operator",
      farm: "South Pond",
      email: "bob@hydroreap.test",
      password: "Password123!"
    })
  });
  assert.equal(regRes.status, 201);
  const { token } = await regRes.json();

  // Reject cross-account store PUT
  const forbiddenStore = await fetch(`${srv.baseUrl}/api/store`, {
    method: "PUT",
    headers: {
      "Content-Type": "application/json",
      Authorization: `Bearer ${token}`
    },
    body: JSON.stringify({
      data: {
        users: [{ email: "other@hydroreap.test", name: "Eve" }]
      }
    })
  });
  assert.equal(forbiddenStore.status, 403);

  // Update own store
  const putStore = await fetch(`${srv.baseUrl}/api/store`, {
    method: "PUT",
    headers: {
      "Content-Type": "application/json",
      Authorization: `Bearer ${token}`
    },
    body: JSON.stringify({
      data: {
        users: [{ email: "bob@hydroreap.test", name: "Bob Updated", farm: "South Sector 2" }],
        machines: [
          { id: "FH-009", ownerEmail: "bob@hydroreap.test", name: "Harvester 9", battery: 88 }
        ],
        history: [
          {
            operatorEmail: "bob@hydroreap.test",
            machineId: "FH-009",
            machineName: "Harvester 9",
            action: "Synced",
            details: "Initial setup"
          }
        ]
      }
    })
  });
  assert.equal(putStore.status, 200);
  const putJson = await putStore.json();
  assert.equal(putJson.data.users[0].name, "Bob Updated");
  assert.equal(putJson.data.machines[0].id, "FH-009");
  assert.equal(putJson.data.history[0].action, "Synced");

  const getStore = await fetch(`${srv.baseUrl}/api/store`, {
    headers: { Authorization: `Bearer ${token}` }
  });
  assert.equal(getStore.status, 200);
  const getJson = await getStore.json();
  assert.equal(getJson.data.machines.length, 1);
});

test("register validation rejects malformed inputs and static routes enforce bounds/ranges", async (t) => {
  const srv = await startTestServer();
  t.after(() => srv.cleanup());

  const badEmail = await fetch(`${srv.baseUrl}/register`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      name: "Test",
      farm: "Pond",
      email: "not-an-email",
      password: "Password123!"
    })
  });
  assert.equal(badEmail.status, 400);

  const shortPass = await fetch(`${srv.baseUrl}/register`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      name: "Test",
      farm: "Pond",
      email: "test@hydroreap.test",
      password: "short"
    })
  });
  assert.equal(shortPass.status, 400);

  // Static APK Range request (206) and invalid Range (416)
  const rangeRes = await fetch(`${srv.baseUrl}/HydroReap.apk`, {
    headers: { Range: "bytes=0-3" }
  });
  assert.equal(rangeRes.status, 206);
  const slice = Buffer.from(await rangeRes.arrayBuffer());
  assert.equal(slice.length, 4);

  const badRangeRes = await fetch(`${srv.baseUrl}/HydroReap.apk`, {
    headers: { Range: "bytes=invalid" }
  });
  assert.equal(badRangeRes.status, 416);

  // Static QR sheet and missing path
  const qrRes = await fetch(`${srv.baseUrl}/qr/QR_Code_Sheet.html`);
  assert.equal(qrRes.status, 200);

  const traversalRes = await fetch(`${srv.baseUrl}/qr/..%2Fpackage.json`);
  assert.equal(traversalRes.status, 404);
});
