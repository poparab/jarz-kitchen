// Web Push for the edge runtime, WebCrypto only (no npm:web-push, which needs node's http stack):
//   - RFC 8291 payload encryption (aes128gcm content coding, record size 4096)
//   - RFC 8292 VAPID (ES256 JWT in the Authorization header)
// Verified against the RFC 8291 appendix A test vector (see webpush_test.ts).
// Keys use the same format as `web-push generate-vapid-keys`: base64url, public = 65-byte uncompressed
// P-256 point, private = the raw 32-byte scalar.

const enc = new TextEncoder();

export function b64uToBytes(s: string): Uint8Array {
  const t = s.replace(/-/g, "+").replace(/_/g, "/").replace(/\s+/g, "");
  const bin = atob(t + "=".repeat((4 - (t.length % 4)) % 4));
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}

export function bytesToB64u(b: Uint8Array): string {
  let s = "";
  for (let i = 0; i < b.length; i++) s += String.fromCharCode(b[i]);
  return btoa(s).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

function concat(...parts: Uint8Array[]): Uint8Array {
  const out = new Uint8Array(parts.reduce((n, p) => n + p.length, 0));
  let o = 0;
  for (const p of parts) {
    out.set(p, o);
    o += p.length;
  }
  return out;
}

async function hkdf(salt: Uint8Array, ikm: Uint8Array, info: Uint8Array, bytes: number): Promise<Uint8Array> {
  const key = await crypto.subtle.importKey("raw", ikm, "HKDF", false, ["deriveBits"]);
  const bits = await crypto.subtle.deriveBits({ name: "HKDF", hash: "SHA-256", salt, info }, key, bytes * 8);
  return new Uint8Array(bits);
}

/** Test hook: fixed sender key pair and salt (RFC 8291 appendix A). Never used in production. */
export interface FixedEncryptionInputs {
  asPrivate: string; // base64url raw scalar
  asPublic: string; // base64url uncompressed point
  salt: string; // base64url, 16 bytes
}

const MAX_PLAINTEXT = 4096 - 16 - 1 - 86; // record size minus GCM tag, delimiter and header slack

/** Encrypts [plaintext] for a subscription (aes128gcm). Returns the full request body. */
export async function encryptPayload(
  plaintext: Uint8Array,
  uaPublicB64: string,
  authSecretB64: string,
  fixed?: FixedEncryptionInputs,
): Promise<Uint8Array> {
  if (plaintext.length > MAX_PLAINTEXT) throw new Error("payload too large for one push record");
  const uaPublic = b64uToBytes(uaPublicB64);
  const authSecret = b64uToBytes(authSecretB64);
  if (uaPublic.length !== 65 || uaPublic[0] !== 4) throw new Error("bad p256dh key");

  const uaKey = await crypto.subtle.importKey("raw", uaPublic, { name: "ECDH", namedCurve: "P-256" }, false, []);
  let asPrivateKey: CryptoKey;
  let asPublic: Uint8Array;
  if (fixed) {
    asPublic = b64uToBytes(fixed.asPublic);
    asPrivateKey = await crypto.subtle.importKey(
      "jwk",
      {
        kty: "EC",
        crv: "P-256",
        x: bytesToB64u(asPublic.slice(1, 33)),
        y: bytesToB64u(asPublic.slice(33, 65)),
        d: fixed.asPrivate,
      },
      { name: "ECDH", namedCurve: "P-256" },
      false,
      ["deriveBits"],
    );
  } else {
    const kp = await crypto.subtle.generateKey({ name: "ECDH", namedCurve: "P-256" }, true, ["deriveBits"]);
    asPrivateKey = kp.privateKey;
    asPublic = new Uint8Array(await crypto.subtle.exportKey("raw", kp.publicKey));
  }
  const salt = fixed ? b64uToBytes(fixed.salt) : crypto.getRandomValues(new Uint8Array(16));

  const ecdh = new Uint8Array(await crypto.subtle.deriveBits({ name: "ECDH", public: uaKey }, asPrivateKey, 256));
  const keyInfo = concat(enc.encode("WebPush: info\0"), uaPublic, asPublic);
  const ikm = await hkdf(authSecret, ecdh, keyInfo, 32);
  const cek = await hkdf(salt, ikm, enc.encode("Content-Encoding: aes128gcm\0"), 16);
  const nonce = await hkdf(salt, ikm, enc.encode("Content-Encoding: nonce\0"), 12);

  const aes = await crypto.subtle.importKey("raw", cek, "AES-GCM", false, ["encrypt"]);
  const padded = concat(plaintext, new Uint8Array([2])); // 0x02 = last-record delimiter
  const cipher = new Uint8Array(await crypto.subtle.encrypt({ name: "AES-GCM", iv: nonce }, aes, padded));

  const header = new Uint8Array(16 + 4 + 1 + asPublic.length);
  header.set(salt, 0);
  new DataView(header.buffer).setUint32(16, 4096);
  header[20] = asPublic.length;
  header.set(asPublic, 21);
  return concat(header, cipher);
}

export interface Vapid {
  subject: string; // mailto:... or https://...
  publicKey: string; // base64url
  privateKey: string; // base64url
}

/** `Authorization` header value for a push service endpoint (RFC 8292). */
export async function vapidAuthorization(endpoint: string, v: Vapid, nowSec = Math.floor(Date.now() / 1000)): Promise<string> {
  const pub = b64uToBytes(v.publicKey);
  if (pub.length !== 65 || pub[0] !== 4) throw new Error("bad VAPID public key");
  const key = await crypto.subtle.importKey(
    "jwk",
    {
      kty: "EC",
      crv: "P-256",
      x: bytesToB64u(pub.slice(1, 33)),
      y: bytesToB64u(pub.slice(33, 65)),
      d: v.privateKey,
    },
    { name: "ECDSA", namedCurve: "P-256" },
    false,
    ["sign"],
  );
  const head = bytesToB64u(enc.encode(JSON.stringify({ typ: "JWT", alg: "ES256" })));
  const claims = bytesToB64u(
    enc.encode(JSON.stringify({ aud: new URL(endpoint).origin, exp: nowSec + 12 * 3600, sub: v.subject })),
  );
  const input = `${head}.${claims}`;
  // WebCrypto ECDSA already returns the raw r||s form JWS ES256 wants.
  const sig = new Uint8Array(await crypto.subtle.sign({ name: "ECDSA", hash: "SHA-256" }, key, enc.encode(input)));
  return `vapid t=${input}.${bytesToB64u(sig)}, k=${v.publicKey}`;
}

export interface PushTarget {
  endpoint: string;
  p256dh: string;
  auth: string;
}

export interface PushResult {
  ok: boolean;
  status: number;
  /** 404/410: the subscription is gone and must be deleted. */
  gone: boolean;
  error?: string;
}

/** Encrypts and POSTs one notification. Never throws. */
export async function sendWebPush(
  target: PushTarget,
  payload: unknown,
  vapid: Vapid,
  opts: { ttl?: number; urgency?: "very-low" | "low" | "normal" | "high"; fetchFn?: typeof fetch } = {},
): Promise<PushResult> {
  try {
    const body = await encryptPayload(enc.encode(JSON.stringify(payload)), target.p256dh, target.auth);
    const headers: Record<string, string> = {
      Authorization: await vapidAuthorization(target.endpoint, vapid),
      "Content-Encoding": "aes128gcm",
      "Content-Type": "application/octet-stream",
      TTL: String(opts.ttl ?? 6 * 3600),
      Urgency: opts.urgency ?? "normal",
    };
    const res = await (opts.fetchFn ?? fetch)(target.endpoint, { method: "POST", headers, body });
    const text = res.ok ? "" : (await res.text().catch(() => "")).slice(0, 200);
    await res.body?.cancel().catch(() => {});
    return { ok: res.ok, status: res.status, gone: res.status === 404 || res.status === 410, error: text || undefined };
  } catch (e) {
    return { ok: false, status: 0, gone: false, error: e instanceof Error ? e.message : String(e) };
  }
}
