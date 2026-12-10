/**
 * HydroReap Cloud Database Sync Server
 * Stores operator accounts, paired machines, and usage history in SQLite.
 */
const http = require("node:http");
const fs = require("node:fs");
const path = require("node:path");
const { URL } = require("node:url");
const crypto = require("node:crypto");
const zlib = require("node:zlib");
const { promisify } = require("node:util");
const bcrypt = require("bcrypt");
const jwt = require("jsonwebtoken");
const cors = require("cors");
const Database = require("better-sqlite3");

const gzipAsync = promisify(zlib.gzip);
const brotliAsync = promisify(zlib.brotliCompress);

const JWT_ISSUER = "hydroreap-api";
const JWT_AUDIENCE = "hydroreap-client";
const MAX_BODY_BYTES = 1e6;
const COMPRESS_THRESHOLD_BYTES = 512;
const DEFAULT_RATE_WINDOW_MS = 15 * 60 * 1000;
const DEFAULT_RATE_MAX = 25;

const SECURITY_HEADERS = {
  "X-Content-Type-Options": "nosniff",
  "Referrer-Policy": "no-referrer",
  "X-Frame-Options": "DENY"
};

function createHttpError(status, message) {
  const error = new Error(message);
  error.status = status;
  return error;
}

function formatTimestamp() {
  const now = new Date();
  return now.toLocaleString("en-US", {
    month: "short",
    day: "2-digit",
    year: "numeric",
    hour: "2-digit",
    minute: "2-digit",
    second: "2-digit",
    hour12: true
  }).replace(",", " •");
}

function boundedString(value, fallback, maxLen) {
  const str = String(value ?? "").trim();
  if (!str) return fallback;
  return str.length > maxLen ? str.slice(0, maxLen) : str;
}

function clampNumber(value, fallback, min, max) {
  if (value === undefined || value === null || value === "") return fallback;
  const num = Number(value);
  if (!Number.isFinite(num)) return fallback;
  return Math.min(max, Math.max(min, num));
}

function machineFromBody(body, ownerEmail) {
  const rawId = String(body.id || "").trim().toUpperCase();
  if (!rawId) throw createHttpError(400, "Missing machine id");
  if (!/^[A-Z0-9_-]{1,32}$/.test(rawId)) {
    throw createHttpError(400, "Machine id must be 1-32 alphanumeric, dash, or underscore characters");
  }
  return {
    id: rawId,
    ownerEmail,
    name: boundedString(body.name, rawId, 80),
    pond: boundedString(body.pond, "Pond Sector", 80),
    status: boundedString(body.status, "Online", 32),
    battery: clampNumber(body.battery, 96, 0, 100),
    signal: boundedString(body.signal, "98% Strong", 40),
    depth: clampNumber(body.depth, 1.8, 0, 1000),
    waterTemp: clampNumber(body.waterTemp, 27.2, -10, 60),
    harvestedKg: clampNumber(body.harvestedKg, 0, 0, 1000000),
    firmware: boundedString(body.firmware, "v4.2.1", 32)
  };
}

function historyEntryFromBody(body) {
  return {
    machineId: boundedString(body.machineId ?? body.machine_id, "FH-000", 32),
    machineName: boundedString(body.machineName ?? body.machine_name, "Harvester", 80),
    action: boundedString(body.action, "Action", 80),
    details: boundedString(body.details, "", 500),
    timestamp: boundedString(body.timestamp, formatTimestamp(), 64)
  };
}

function createRateLimiter({ windowMs = DEFAULT_RATE_WINDOW_MS, maxAttempts = DEFAULT_RATE_MAX } = {}) {
  const buckets = new Map();
  let lastPrune = Date.now();

  return function checkRateLimit(key) {
    const now = Date.now();
    if (now - lastPrune > windowMs) {
      for (const [entryKey, bucket] of buckets) {
        if (bucket.resetAt <= now) buckets.delete(entryKey);
      }
      lastPrune = now;
    }

    let bucket = buckets.get(key);
    if (!bucket || bucket.resetAt <= now) {
      bucket = { count: 0, resetAt: now + windowMs };
      buckets.set(key, bucket);
    }
    bucket.count += 1;
    if (bucket.count > maxAttempts) {
      return {
        allowed: false,
        retryAfterSec: Math.max(1, Math.ceil((bucket.resetAt - now) / 1000))
      };
    }
    return { allowed: true, retryAfterSec: 0 };
  };
}

async function sendCompressed(req, res, status, contentType, bodyString, extraHeaders = {}) {
  const rawBuffer = Buffer.from(bodyString, "utf8");
  const acceptEncoding = String(req.headers["accept-encoding"] || "").toLowerCase();
  const headers = {
    ...SECURITY_HEADERS,
    "Content-Type": contentType,
    "Vary": "Accept-Encoding",
    ...extraHeaders
  };

  let outBuffer = rawBuffer;
  if (rawBuffer.byteLength >= COMPRESS_THRESHOLD_BYTES) {
    if (acceptEncoding.includes("br")) {
      outBuffer = await brotliAsync(rawBuffer, {
        params: { [zlib.constants.BROTLI_PARAM_QUALITY]: 4 }
      });
      headers["Content-Encoding"] = "br";
    } else if (acceptEncoding.includes("gzip")) {
      outBuffer = await gzipAsync(rawBuffer);
      headers["Content-Encoding"] = "gzip";
    }
  }

  headers["Content-Length"] = outBuffer.byteLength;
  res.writeHead(status, headers);
  res.end(outBuffer);
}

function sendJson(req, res, status, payload, extraHeaders = {}) {
  return sendCompressed(
    req,
    res,
    status,
    "application/json; charset=utf-8",
    JSON.stringify(payload),
    extraHeaders
  );
}

async function parseBody(req) {
  const chunks = [];
  let length = 0;
  for await (const chunk of req) {
    length += chunk.length;
    if (length > MAX_BODY_BYTES) throw createHttpError(413, "Request body is too large");
    chunks.push(chunk);
  }
  if (length === 0) return {};
  let body;
  try {
    body = JSON.parse(Buffer.concat(chunks).toString("utf8"));
  } catch (_error) {
    throw createHttpError(400, "Request body must be valid JSON");
  }
  if (!body || typeof body !== "object" || Array.isArray(body)) {
    throw createHttpError(400, "Request body must be a JSON object");
  }
  return body;
}

function openDatabase(dbSqlitePath) {
  const db = new Database(dbSqlitePath);
  db.pragma("journal_mode = WAL");
  db.pragma("synchronous = NORMAL");
  db.pragma("temp_store = MEMORY");
  db.pragma("cache_size = -16000");
  db.pragma("foreign_keys = ON");
  db.pragma("busy_timeout = 5000");

  const tableExists = (name) =>
    Boolean(db.prepare("SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = ?").get(name));

  // Rename legacy tables if an un-migrated schema exists.
  const existingUserColumns = db.pragma("table_info(users)").map((column) => column.name);
  if (existingUserColumns.length && !existingUserColumns.includes("username")) {
    if (tableExists("users") && !tableExists("legacy_users")) {
      db.exec("ALTER TABLE users RENAME TO legacy_users");
    }
    if (tableExists("machines") && !tableExists("legacy_machines")) {
      db.exec("ALTER TABLE machines RENAME TO legacy_machines");
    }
    if (tableExists("machine_usage_history") && !tableExists("legacy_machine_usage_history")) {
      db.exec("ALTER TABLE machine_usage_history RENAME TO legacy_machine_usage_history");
    }
  }

  db.exec(`
    CREATE TABLE IF NOT EXISTS users (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      username TEXT NOT NULL COLLATE NOCASE UNIQUE,
      operator_id TEXT NOT NULL COLLATE NOCASE UNIQUE,
      password_hash TEXT NOT NULL,
      profile_json TEXT NOT NULL
    );
    CREATE TABLE IF NOT EXISTS machines (
      id TEXT NOT NULL COLLATE NOCASE,
      user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
      status TEXT NOT NULL,
      telemetry_json TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      PRIMARY KEY (id, user_id)
    );
    CREATE INDEX IF NOT EXISTS idx_machines_user_id ON machines(user_id);
    CREATE TABLE IF NOT EXISTS machine_usage_history (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
      machine_id TEXT NOT NULL,
      machine_name TEXT NOT NULL,
      action TEXT NOT NULL,
      details TEXT NOT NULL,
      timestamp TEXT NOT NULL
    );
    CREATE INDEX IF NOT EXISTS idx_history_user_id ON machine_usage_history(user_id);
    CREATE INDEX IF NOT EXISTS idx_history_user_id_desc ON machine_usage_history(user_id, id DESC);
    CREATE TABLE IF NOT EXISTS app_metadata (
      key TEXT PRIMARY KEY,
      value TEXT NOT NULL
    );
  `);

  // Check legacy_* tables independently so interrupted migrations recover on restart.
  const legacySqlite = {
    users: tableExists("legacy_users") ? db.prepare("SELECT * FROM legacy_users").all() : [],
    machines: tableExists("legacy_machines") ? db.prepare("SELECT * FROM legacy_machines").all() : [],
    history: tableExists("legacy_machine_usage_history")
      ? db.prepare("SELECT * FROM legacy_machine_usage_history").all()
      : []
  };

  // Pre-compile all hot-path SQL statements once at startup.
  const stmts = {
    getUserById: db.prepare("SELECT * FROM users WHERE id = ?"),
    getUserByLogin: db.prepare(
      "SELECT * FROM users WHERE username = ? COLLATE NOCASE OR operator_id = ? COLLATE NOCASE"
    ),
    checkEmailExists: db.prepare("SELECT 1 FROM users WHERE username = ?"),
    checkOperatorIdExists: db.prepare("SELECT 1 FROM users WHERE operator_id = ?"),
    insertUser: db.prepare(`
      INSERT INTO users (username, operator_id, password_hash, profile_json)
      VALUES (?, ?, ?, ?)
    `),
    insertUserIgnore: db.prepare(`
      INSERT OR IGNORE INTO users (username, operator_id, password_hash, profile_json)
      VALUES (?, ?, ?, ?)
    `),
    getAllUserIds: db.prepare("SELECT id, username FROM users"),
    updateUserProfile: db.prepare("UPDATE users SET profile_json = ? WHERE id = ?"),
    getMachines: db.prepare("SELECT * FROM machines WHERE user_id = ? ORDER BY id"),
    saveMachine: db.prepare(`
      INSERT INTO machines (id, user_id, status, telemetry_json, updated_at)
      VALUES (?, ?, ?, ?, ?)
      ON CONFLICT(id, user_id) DO UPDATE SET
        status = excluded.status,
        telemetry_json = excluded.telemetry_json,
        updated_at = excluded.updated_at
    `),
    deleteMachinesByUser: db.prepare("DELETE FROM machines WHERE user_id = ?"),
    getHistory: db.prepare(`
      SELECT id, machine_id AS machineId, machine_name AS machineName,
        action, details, timestamp
      FROM machine_usage_history WHERE user_id = ? ORDER BY id DESC LIMIT 50
    `),
    insertHistory: db.prepare(`
      INSERT INTO machine_usage_history
        (user_id, machine_id, machine_name, action, details, timestamp)
      VALUES (?, ?, ?, ?, ?, ?)
    `),
    deleteHistoryByUser: db.prepare("DELETE FROM machine_usage_history WHERE user_id = ?"),
    getMigrationMarker: db.prepare("SELECT value FROM app_metadata WHERE key = 'legacy_json_migrated'"),
    setMigrationMarker: db.prepare(
      "INSERT OR REPLACE INTO app_metadata (key, value) VALUES ('legacy_json_migrated', 'true')"
    ),
    getCounts: db.prepare(`
      SELECT
        (SELECT COUNT(*) FROM users) AS userCount,
        (SELECT COUNT(*) FROM machines) AS machineCount,
        (SELECT COUNT(*) FROM machine_usage_history) AS historyCount
    `)
  };

  return { db, stmts, legacySqlite };
}

function userFromRow(row) {
  if (!row) return null;
  return { ...JSON.parse(row.profile_json), email: row.username, operatorId: row.operator_id };
}

function publicUser(row) {
  return { id: row.id, username: row.username, ...userFromRow(row) };
}

async function migrateLegacyRecords({ db, stmts, legacySqlite, dbJsonPath }) {
  const marker = stmts.getMigrationMarker.get();
  if (marker) return;

  let hasJson = false;
  try {
    await fs.promises.access(dbJsonPath);
    hasJson = true;
  } catch {
    hasJson = false;
  }

  if (hasJson || legacySqlite.users.length) {
    const legacy = hasJson ? JSON.parse(await fs.promises.readFile(dbJsonPath, "utf8")) : {};
    const users = Array.isArray(legacy.users)
      ? legacy.users
      : legacySqlite.users.map((user) => ({
          email: user.email,
          operatorId: user.operator_id,
          name: user.name,
          farm: user.farm,
          password: user.password,
          role: user.role,
          totalHarvestedKg: user.total_harvested_kg
        }));
    const migratedUsers = [];

    for (const oldUser of users) {
      const email = String(oldUser.email || "").trim().toLowerCase();
      const password = String(oldUser.password || "");
      if (!email || !password) continue;
      migratedUsers.push({
        email,
        operatorId: String(oldUser.operatorId || `OP-${crypto.randomInt(1000, 10000)}`),
        passwordHash: await bcrypt.hash(password, 12),
        profile: {
          name: String(oldUser.name || ""),
          farm: String(oldUser.farm || ""),
          role: String(oldUser.role || "Lead Harvest Operator"),
          totalHarvestedKg: Number(oldUser.totalHarvestedKg) || 0
        }
      });
    }

    db.transaction(() => {
      for (const user of migratedUsers) {
        stmts.insertUserIgnore.run(
          user.email,
          user.operatorId,
          user.passwordHash,
          JSON.stringify(user.profile)
        );
      }

      const userIds = new Map(
        stmts.getAllUserIds.all().map((row) => [row.username.toLowerCase(), row.id])
      );
      const oldMachines = Array.isArray(legacy.machines)
        ? legacy.machines
        : legacySqlite.machines.map((machine) => ({
            ...machine,
            ownerEmail: machine.owner_email,
            waterTemp: machine.water_temp,
            harvestedKg: machine.harvested_kg
          }));

      for (const oldMachine of oldMachines) {
        const ownerEmail = String(oldMachine.ownerEmail || "").trim().toLowerCase();
        const userId = userIds.get(ownerEmail);
        if (userId && oldMachine.id) {
          const machine = machineFromBody(oldMachine, ownerEmail);
          const { id, status, ownerEmail: _ownerEmail, ...telemetry } = machine;
          stmts.saveMachine.run(id, userId, status, JSON.stringify(telemetry), new Date().toISOString());
        }
      }

      const oldHistory = Array.isArray(legacy.history)
        ? legacy.history
        : legacySqlite.history.map((entry) => ({
            ...entry,
            operatorEmail: entry.operator_email,
            machineId: entry.machine_id,
            machineName: entry.machine_name
          }));

      for (const entry of oldHistory) {
        const userId = userIds.get(String(entry.operatorEmail || "").trim().toLowerCase());
        if (!userId) continue;
        const normalized = historyEntryFromBody(entry);
        stmts.insertHistory.run(
          userId,
          normalized.machineId,
          normalized.machineName,
          normalized.action,
          normalized.details,
          normalized.timestamp
        );
      }

      stmts.setMigrationMarker.run();
    })();
    console.log("[HydroReap] Migrated legacy records into SQLite.");
  } else {
    stmts.setMigrationMarker.run();
  }
}

async function serveStaticFile(req, res, filePath, contentType, extraHeaders = {}, supportRanges = false) {
  let stat;
  try {
    stat = await fs.promises.stat(filePath);
    if (!stat.isFile()) return false;
  } catch {
    return false;
  }

  const baseHeaders = {
    ...SECURITY_HEADERS,
    "Content-Type": contentType,
    ...extraHeaders
  };

  if (supportRanges) {
    baseHeaders["Accept-Ranges"] = "bytes";
    const rangeHeader = req.headers.range;
    if (rangeHeader) {
      const match = /^bytes=(\d*)-(\d*)$/.exec(String(rangeHeader).trim());
      if (!match) {
        res.writeHead(416, { ...SECURITY_HEADERS, "Content-Range": `bytes */${stat.size}` });
        res.end();
        return true;
      }
      const start = match[1] ? Number(match[1]) : 0;
      const end = match[2] ? Math.min(Number(match[2]), stat.size - 1) : stat.size - 1;
      if (!Number.isInteger(start) || !Number.isInteger(end) || start > end || start >= stat.size) {
        res.writeHead(416, { ...SECURITY_HEADERS, "Content-Range": `bytes */${stat.size}` });
        res.end();
        return true;
      }
      res.writeHead(206, {
        ...baseHeaders,
        "Content-Range": `bytes ${start}-${end}/${stat.size}`,
        "Content-Length": end - start + 1
      });
      fs.createReadStream(filePath, { start, end }).pipe(res);
      return true;
    }
  }

  res.writeHead(200, { ...baseHeaders, "Content-Length": stat.size });
  fs.createReadStream(filePath).pipe(res);
  return true;
}

function createHydroReapApp(options = {}) {
  const dataDir = options.dataDir || process.env.RENDER_DISK_PATH || __dirname;
  const staticRoot = options.staticRoot || __dirname;
  const dbJsonPath = path.join(dataDir, "hydroreap_cloud_db.json");
  const dbSqlitePath = path.join(dataDir, "hydroreap_cloud.db");
  const jwtSecret = options.jwtSecret ?? (process.env.JWT_SECRET || "");
  const originsRaw = options.allowedOrigins ?? (process.env.APP_ORIGINS || "");
  const allowedOrigins = new Set(
    originsRaw.split(",").map((origin) => origin.trim()).filter(Boolean)
  );

  if (Buffer.byteLength(jwtSecret, "utf8") < 32) {
    throw new Error("Set JWT_SECRET to a random secret of at least 32 bytes before starting the server.");
  }

  fs.mkdirSync(dataDir, { recursive: true });
  const { db, stmts, legacySqlite } = openDatabase(dbSqlitePath);
  const checkAuthRate = createRateLimiter({
    windowMs: options.rateLimitWindowMs ?? DEFAULT_RATE_WINDOW_MS,
    maxAttempts: options.rateLimitMax ?? DEFAULT_RATE_MAX
  });

  const corsMiddleware = cors({
    origin(origin, callback) {
      callback(null, !origin || allowedOrigins.has(origin));
    },
    methods: ["GET", "POST", "PUT", "DELETE", "OPTIONS"],
    allowedHeaders: ["Authorization", "Content-Type", "If-None-Match"],
    exposedHeaders: ["ETag"],
    optionsSuccessStatus: 204
  });

  function getMachines(userId) {
    return stmts.getMachines.all(userId).map((row) => ({
      ...JSON.parse(row.telemetry_json),
      id: row.id,
      status: row.status,
      updatedAt: row.updated_at
    }));
  }

  function getHistory(userId) {
    return stmts.getHistory.all(userId);
  }

  function saveMachine(userId, machine) {
    const { id, status, ownerEmail: _ownerEmail, ...telemetry } = machine;
    stmts.saveMachine.run(id, userId, status, JSON.stringify(telemetry), new Date().toISOString());
  }

  function authenticateRequest(req) {
    const match = (req.headers.authorization || "").match(/^Bearer\s+(.+)$/i);
    if (!match) return null;
    try {
      const claims = jwt.verify(match[1], jwtSecret, {
        algorithms: ["HS256"],
        issuer: JWT_ISSUER,
        audience: JWT_AUDIENCE
      });
      if (!claims || typeof claims !== "object" || !/^\d+$/.test(claims.sub || "")) return null;
      return stmts.getUserById.get(Number(claims.sub));
    } catch (_error) {
      return null;
    }
  }

  function getClientIp(req) {
    return req.socket?.remoteAddress || "unknown";
  }

  async function handleRequest(req, res) {
    const reqUrl = new URL(req.url, `http://${req.headers.host || "localhost"}`);
    const pathname = reqUrl.pathname;
    const routePath = pathname.startsWith("/api/") ? pathname.slice(4) : pathname;
    const jsonRootStore =
      routePath === "/" && req.method === "GET" && (req.headers.accept || "").includes("application/json");

    const storeRoute = routePath === "/store" || routePath === "/";
    const protectedRoute =
      (routePath === "/store" && ["GET", "PUT"].includes(req.method)) ||
      (routePath === "/" && (req.method === "PUT" || jsonRootStore)) ||
      (routePath === "/sync" && req.method === "GET") ||
      ((routePath === "/machines" || routePath === "/machine/update") && req.method === "POST") ||
      (routePath === "/history" && ["POST", "DELETE"].includes(req.method));

    const authUser = protectedRoute ? authenticateRequest(req) : null;
    if (protectedRoute && !authUser) {
      return sendJson(req, res, 401, { ok: false, error: "A valid bearer token is required" });
    }

    if (storeRoute && req.method === "GET" &&
        (routePath === "/store" || (req.headers.accept || "").includes("application/json"))) {
      return sendJson(req, res, 200, {
        name: "hydroreap_db",
        data: {
          users: [publicUser(authUser)],
          machines: getMachines(authUser.id),
          history: getHistory(authUser.id)
        }
      });
    }

    if (storeRoute && req.method === "PUT") {
      const body = await parseBody(req);
      const data = body.data || body;
      if (!data || typeof data !== "object" || Array.isArray(data)) {
        throw createHttpError(400, "Store data must be an object");
      }
      const currentUser = userFromRow(authUser);
      const inputUsers = Array.isArray(data.users) ? data.users : null;
      if (inputUsers && inputUsers.some((user) =>
        String(user.email || "").trim().toLowerCase() !== currentUser.email.toLowerCase()
      )) {
        throw createHttpError(403, "You can only update your own account data");
      }
      const inputMachines = Array.isArray(data.machines) ? data.machines : null;
      if (inputMachines && inputMachines.some((machine) =>
        String(machine.ownerEmail || machine.owner_email || "").trim().toLowerCase() !== currentUser.email.toLowerCase()
      )) {
        throw createHttpError(403, "You can only update your own machines");
      }
      const inputHistory = Array.isArray(data.history) ? data.history : null;
      if (inputHistory && inputHistory.some((entry) =>
        String(entry.operatorEmail || entry.operator_email || "").trim().toLowerCase() !== currentUser.email.toLowerCase()
      )) {
        throw createHttpError(403, "You can only update your own history");
      }

      const validatedMachines = inputMachines
        ? inputMachines.map((machine) => machineFromBody(machine, currentUser.email))
        : null;
      const validatedHistory = inputHistory
        ? inputHistory.map((entry) => historyEntryFromBody(entry))
        : null;

      db.transaction(() => {
        if (inputUsers && inputUsers.length) {
          const incoming = inputUsers[0];
          const profile = {
            ...JSON.parse(authUser.profile_json),
            name: boundedString(incoming.name, currentUser.name, 100),
            farm: boundedString(incoming.farm, currentUser.farm, 120)
          };
          stmts.updateUserProfile.run(JSON.stringify(profile), authUser.id);
        }
        if (validatedMachines) {
          stmts.deleteMachinesByUser.run(authUser.id);
          for (const machine of validatedMachines) saveMachine(authUser.id, machine);
        }
        if (validatedHistory) {
          stmts.deleteHistoryByUser.run(authUser.id);
          for (const entry of validatedHistory) {
            stmts.insertHistory.run(
              authUser.id,
              entry.machineId,
              entry.machineName,
              entry.action,
              entry.details,
              entry.timestamp
            );
          }
        }
      })();

      const updatedUser = stmts.getUserById.get(authUser.id);
      return sendJson(req, res, 200, {
        ok: true,
        name: "hydroreap_db",
        data: {
          users: [publicUser(updatedUser)],
          machines: getMachines(authUser.id),
          history: getHistory(authUser.id)
        }
      });
    }

    if (req.method === "GET" && routePath === "/health") {
      return sendJson(req, res, 200, { ok: true, service: "HydroReap SQLite Sync Server" });
    }

    if (req.method === "POST" && routePath === "/register") {
      const rate = checkAuthRate(`register:${getClientIp(req)}`);
      if (!rate.allowed) {
        return sendJson(
          req,
          res,
          429,
          { ok: false, error: "Too many registration attempts. Please try again later." },
          { "Retry-After": String(rate.retryAfterSec) }
        );
      }

      const body = await parseBody(req);
      const name = boundedString(body.name, "", 100);
      const farm = boundedString(body.farm, "", 120);
      const email = String(body.email || "").trim().toLowerCase();
      const password = String(body.password || "");
      if (!name || !farm || !email || !password) {
        throw createHttpError(400, "Please fill in all registration fields");
      }
      if (email.length > 254 || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
        throw createHttpError(400, "Please enter a valid email address");
      }
      if (password.length < 8 || Buffer.byteLength(password, "utf8") > 72) {
        throw createHttpError(400, "Password must be at least 8 characters and at most 72 UTF-8 bytes");
      }
      if (stmts.checkEmailExists.get(email)) {
        throw createHttpError(409, "That email is already registered");
      }

      let operatorId = String(body.operatorId || "").trim();
      if (operatorId) {
        if (!/^[A-Za-z0-9_-]{2,32}$/.test(operatorId)) {
          throw createHttpError(400, "Operator ID must be 2-32 alphanumeric, dash, or underscore characters");
        }
      } else {
        do {
          operatorId = `OP-${crypto.randomInt(1000, 10000)}`;
        } while (stmts.checkOperatorIdExists.get(operatorId));
      }
      if (stmts.checkOperatorIdExists.get(operatorId)) {
        throw createHttpError(409, "That operator ID is already in use");
      }

      const profile = { name, farm, role: "Lead Harvest Operator", totalHarvestedKg: 0 };
      const passwordHash = await bcrypt.hash(password, 12);
      const result = stmts.insertUser.run(email, operatorId, passwordHash, JSON.stringify(profile));
      const user = stmts.getUserById.get(result.lastInsertRowid);
      const token = jwt.sign(
        { username: email, operatorId },
        jwtSecret,
        { subject: String(user.id), issuer: JWT_ISSUER, audience: JWT_AUDIENCE, expiresIn: "12h" }
      );
      return sendJson(req, res, 201, { ok: true, token, user: publicUser(user) });
    }

    if (req.method === "POST" && routePath === "/login") {
      const rate = checkAuthRate(`login:${getClientIp(req)}`);
      if (!rate.allowed) {
        return sendJson(
          req,
          res,
          429,
          { ok: false, error: "Too many login attempts. Please try again later." },
          { "Retry-After": String(rate.retryAfterSec) }
        );
      }

      const body = await parseBody(req);
      const key = boundedString(body.emailOrId || body.email, "", 254);
      const password = String(body.password || "");
      const matched = key ? stmts.getUserByLogin.get(key, key) : null;
      if (!matched || !password || !(await bcrypt.compare(password, matched.password_hash))) {
        throw createHttpError(401, "Account not found or password is incorrect");
      }
      const token = jwt.sign(
        { username: matched.username, operatorId: matched.operator_id },
        jwtSecret,
        { subject: String(matched.id), issuer: JWT_ISSUER, audience: JWT_AUDIENCE, expiresIn: "12h" }
      );
      return sendJson(req, res, 200, {
        ok: true,
        token,
        user: publicUser(matched),
        machines: getMachines(matched.id),
        history: getHistory(matched.id)
      });
    }

    if (req.method === "GET" && routePath === "/sync") {
      const requestedEmail = String(reqUrl.searchParams.get("email") || "").trim().toLowerCase();
      if (requestedEmail && requestedEmail !== authUser.username.toLowerCase()) {
        throw createHttpError(403, "You can only sync your own account data");
      }
      const payload = {
        ok: true,
        machines: getMachines(authUser.id),
        history: getHistory(authUser.id)
      };
      const jsonText = JSON.stringify(payload);
      const etag = `"${crypto.createHash("sha256").update(jsonText).digest("base64url")}"`;
      if (req.headers["if-none-match"] === etag) {
        res.writeHead(304, {
          ...SECURITY_HEADERS,
          "ETag": etag,
          "Cache-Control": "private, no-cache"
        });
        return res.end();
      }
      return sendCompressed(req, res, 200, "application/json; charset=utf-8", jsonText, {
        "ETag": etag,
        "Cache-Control": "private, no-cache"
      });
    }

    if (req.method === "POST" &&
        (routePath === "/machines" || routePath === "/machine/update")) {
      const body = await parseBody(req);
      const ownerEmail = String(body.ownerEmail || authUser.username).trim().toLowerCase();
      if (ownerEmail !== authUser.username.toLowerCase()) {
        throw createHttpError(403, "You can only update your own machines");
      }
      const machine = machineFromBody(body, authUser.username);
      saveMachine(authUser.id, machine);
      return sendJson(req, res, 200, { ok: true, machine });
    }

    if (req.method === "POST" && routePath === "/history") {
      const body = await parseBody(req);
      const operatorEmail = String(body.operatorEmail || authUser.username).trim().toLowerCase();
      if (operatorEmail !== authUser.username.toLowerCase()) {
        throw createHttpError(403, "You can only update your own history");
      }
      const entry = historyEntryFromBody(body);
      const result = stmts.insertHistory.run(
        authUser.id,
        entry.machineId,
        entry.machineName,
        entry.action,
        entry.details,
        entry.timestamp
      );
      return sendJson(req, res, 201, { ok: true, entry: { id: result.lastInsertRowid, ...entry } });
    }

    if (req.method === "DELETE" && routePath === "/history") {
      const requestedEmail = String(reqUrl.searchParams.get("email") || "").trim().toLowerCase();
      if (requestedEmail && requestedEmail !== authUser.username.toLowerCase()) {
        throw createHttpError(403, "You can only clear your own history");
      }
      stmts.deleteHistoryByUser.run(authUser.id);
      return sendJson(req, res, 200, { ok: true });
    }

    if (req.method === "GET" && pathname === "/HydroReap.apk") {
      const apkPath = path.join(staticRoot, "HydroReap.apk");
      const served = await serveStaticFile(
        req,
        res,
        apkPath,
        "application/vnd.android.package-archive",
        {
          "Content-Disposition": 'attachment; filename="HydroReap.apk"',
          "Cache-Control": "public, max-age=300"
        },
        true
      );
      if (served) return;
    }

    if (req.method === "GET" && pathname.startsWith("/qr/")) {
      const qrDir = path.resolve(staticRoot, "sample_qr_codes");
      const fileName = path.basename(pathname);
      const qrFile = path.resolve(qrDir, fileName);
      if (qrFile.startsWith(qrDir + path.sep)) {
        const ext = path.extname(fileName).toLowerCase();
        const served = await serveStaticFile(
          req,
          res,
          qrFile,
          ext === ".html" ? "text/html; charset=utf-8" : "image/png",
          { "Cache-Control": "public, max-age=3600" }
        );
        if (served) return;
      }
    }

    if (req.method !== "GET" || pathname !== "/") {
      return sendJson(req, res, 404, { ok: false, error: "Not found" });
    }

    let hasApk = false;
    try {
      await fs.promises.access(path.join(staticRoot, "HydroReap.apk"));
      hasApk = true;
    } catch {
      hasApk = false;
    }

    const { userCount, machineCount, historyCount } = stmts.getCounts.get();
    const html = `<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>HydroReap Cloud Database &amp; Sync Portal</title>
  <style>
    body { font-family: system-ui, sans-serif; background: #04141c; color: #f8fafc; margin: 0; padding: 32px 18px; text-align: center; }
    .card { max-width: 560px; margin: 0 auto; background: #0f172a; border: 1px solid #2dd4bf; border-radius: 24px; padding: 28px; }
    h1 { color: #2dd4bf; } p, small { color: #94a3b8; }
    .stats { display: flex; gap: 12px; justify-content: center; margin: 22px 0; }
    .stat { flex: 1; background: #07222e; border-radius: 16px; padding: 14px 10px; }
    .stat b { display: block; font-size: 22px; color: #2dd4bf; }
    a { display: inline-block; background: #14b8a6; color: #04141c; text-decoration: none; font-weight: 700; padding: 13px 22px; border-radius: 14px; margin: 6px; }
  </style>
</head>
<body>
  <div class="card">
    <h1>HydroReap Cloud Sync</h1>
    <p>SQLite database and authenticated sync API are running.</p>
    <div class="stats">
      <div class="stat"><b>${userCount}</b><small>Registered Operators</small></div>
      <div class="stat"><b>${machineCount}</b><small>Paired Harvesters</small></div>
      <div class="stat"><b>${historyCount}</b><small>Usage Logs</small></div>
    </div>
    ${hasApk ? '<a href="/HydroReap.apk">Download HydroReap.apk</a>' : ""}
    <a href="/qr/QR_Code_Sheet.html">Open Sample QR Codes</a>
  </div>
</body>
</html>`;
    return sendCompressed(req, res, 200, "text/html; charset=utf-8", html, {
      "Cache-Control": "no-store"
    });
  }

  const server = http.createServer((req, res) => {
    corsMiddleware(req, res, () => {});
    if (res.writableEnded) return;
    if (req.method === "OPTIONS") {
      res.writeHead(204, SECURITY_HEADERS);
      return res.end();
    }

    handleRequest(req, res).catch((error) => {
      if (error.status) {
        return sendJson(req, res, error.status, { ok: false, error: error.message });
      }
      console.error("[HydroReap] Request failed:", error);
      if (res.headersSent) return res.destroy(error);
      return sendJson(req, res, 500, { ok: false, error: "Internal server error" });
    });
  });

  server.requestTimeout = 15000;
  server.headersTimeout = 10000;

  return {
    server,
    db,
    dbSqlitePath,
    allowedOrigins,
    async init() {
      await migrateLegacyRecords({ db, stmts, legacySqlite, dbJsonPath });
    },
    async close() {
      await new Promise((resolve) => {
        server.close(() => resolve());
        server.closeAllConnections?.();
      });
      if (db.open) db.close();
    }
  };
}

if (require.main === module) {
  const port = Number(process.env.PORT || 3000);
  if (!Number.isInteger(port) || port < 1 || port > 65535) {
    throw new Error("PORT must be a valid TCP port between 1 and 65535.");
  }

  const app = createHydroReapApp();
  const shutdown = () => {
    app.close().then(() => process.exit(0)).catch(() => process.exit(1));
  };
  process.on("SIGINT", shutdown);
  process.on("SIGTERM", shutdown);

  app.init().then(() => {
    app.server.listen(port, () => {
      console.log(`HydroReap Cloud Database Server listening on port ${port}`);
      console.log(`[HydroReap] SQLite database: ${app.dbSqlitePath}`);
      console.log(
        `[HydroReap] CORS origins: ${app.allowedOrigins.size ? [...app.allowedOrigins].join(", ") : "(native clients only)"}`
      );
    });
  }).catch((error) => {
    console.error("[HydroReap] Database initialization or legacy migration failed:", error);
    if (app.db.open) app.db.close();
    process.exitCode = 1;
  });
}

module.exports = {
  createHydroReapApp,
  machineFromBody,
  historyEntryFromBody
};
