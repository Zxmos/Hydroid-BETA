const crypto = require("node:crypto");
const fs = require("node:fs");
const os = require("node:os");
const path = require("node:path");
const { createHydroReapApp } = require("../server");

const API_PORT = 3000;
const WEB_ORIGINS = ["http://127.0.0.1:5000", "http://localhost:5000"];

function getTestCredentials(dataDir) {
  const credentialsPath = path.join(dataDir, "local-test-credentials.json");
  try {
    return JSON.parse(fs.readFileSync(credentialsPath, "utf8"));
  } catch (error) {
    if (error.code !== "ENOENT") throw error;
  }

  const credentials = {
    email: `tester-${crypto.randomBytes(6).toString("hex")}@hydroreap.test`,
    password: crypto.randomBytes(24).toString("base64url")
  };
  fs.mkdirSync(dataDir, { recursive: true });
  fs.writeFileSync(credentialsPath, `${JSON.stringify(credentials, null, 2)}\n`, {
    flag: "wx",
    mode: 0o600
  });
  return credentials;
}

async function ensureTestAccount(baseUrl, credentials) {
  const response = await fetch(`${baseUrl}/api/register`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      name: "Local Test Operator",
      farm: "Local Demo Pond",
      email: credentials.email,
      password: credentials.password
    })
  });

  if (response.status === 201) return;
  if (response.status !== 409) {
    const body = await response.json().catch(() => ({}));
    throw new Error(body.error || `Test account setup failed (${response.status}).`);
  }

  const login = await fetch(`${baseUrl}/api/login`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(credentials)
  });
  if (!login.ok) {
    throw new Error(
      "The saved local test credentials did not work. Inspect the local test database " +
      "and credentials file before retrying."
    );
  }
}

async function main() {
  const localDataRoot = process.env.LOCALAPPDATA || os.tmpdir();
  const dataDir = path.join(localDataRoot, "HydroReap", "local-web-test");
  const credentials = getTestCredentials(dataDir);
  const app = createHydroReapApp({
    dataDir,
    staticRoot: path.resolve(__dirname, ".."),
    jwtSecret: crypto.randomBytes(32).toString("hex"),
    allowedOrigins: WEB_ORIGINS.join(",")
  });

  await app.init();
  await new Promise((resolve, reject) => {
    app.server.once("error", reject);
    app.server.listen(API_PORT, "127.0.0.1", resolve);
  });

  const baseUrl = `http://127.0.0.1:${API_PORT}`;
  await ensureTestAccount(baseUrl, credentials);
  console.log(`Local HydroReap test API: ${baseUrl}`);
  console.log(`Local test data: ${dataDir}`);

  let stopping = false;
  const shutdown = async () => {
    if (stopping) return;
    stopping = true;
    await app.close();
    process.exit(0);
  };
  process.once("SIGINT", shutdown);
  process.once("SIGTERM", shutdown);
}

main().catch((error) => {
  console.error(`[Local HydroReap Test] ${error.message}`);
  process.exitCode = 1;
});
