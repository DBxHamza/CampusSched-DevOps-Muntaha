import { createHmac, randomBytes, scryptSync, timingSafeEqual } from "node:crypto";

// Passwords are stored as "scrypt$<salt hex>$<key hex>".
export function hashPassword(password: string): string {
  const salt = randomBytes(16);
  return `scrypt$${salt.toString("hex")}$${scryptSync(password, salt, 64).toString("hex")}`;
}

export function verifyPassword(password: string, stored: string): boolean {
  const [algorithm, saltHex, keyHex] = stored.split("$");
  if (algorithm !== "scrypt" || !saltHex || !keyHex) return false;
  const expected = Buffer.from(keyHex, "hex");
  const actual = scryptSync(password, Buffer.from(saltHex, "hex"), expected.length);
  return actual.length === expected.length && timingSafeEqual(actual, expected);
}

// A fixed hash, so a wrong e-mail takes as long to answer as a wrong password.
export const DUMMY_HASH = hashPassword("not-a-real-password");

const SESSION_HOURS = 8;
const secret = () => process.env.FIELD_ENCRYPTION_KEY || "development-only-secret";

export function signSession(userId: string): string {
  const payload = Buffer.from(JSON.stringify({ uid: userId, exp: Date.now() + SESSION_HOURS * 3600_000 })).toString("base64url");
  const signature = createHmac("sha256", secret()).update(payload).digest("base64url");
  return `${payload}.${signature}`;
}

export function readSession(token: string | undefined): { uid: string } | null {
  if (!token) return null;
  const [payload, signature] = token.split(".");
  if (!payload || !signature) return null;
  const expected = createHmac("sha256", secret()).update(payload).digest("base64url");
  const a = Buffer.from(signature);
  const b = Buffer.from(expected);
  if (a.length !== b.length || !timingSafeEqual(a, b)) return null;
  try {
    const data = JSON.parse(Buffer.from(payload, "base64url").toString()) as { uid?: string; exp?: number };
    return data.uid && data.exp && data.exp > Date.now() ? { uid: data.uid } : null;
  } catch {
    return null;
  }
}

export const SESSION_COOKIE = "session";
export const SESSION_SECONDS = SESSION_HOURS * 3600;
