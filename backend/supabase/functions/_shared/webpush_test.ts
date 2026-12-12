import { assert, assertEquals } from "jsr:@std/assert@1";
import { b64uToBytes, bytesToB64u, encryptPayload, sendWebPush, vapidAuthorization } from "./webpush.ts";

// RFC 8291 appendix A / section 5 test vector.
const AS_PRIVATE = "yfWPiYE-n46HLnH0KqZOF1fJJU3MYrct3AELtAQ-oRw";
const AS_PUBLIC = "BP4z9KsN6nGRTbVYI_c7VJSPQTBtkgcy27mlmlMoZIIgDll6e3vCYLocInmYWAmS6TlzAC8wEqKK6PBru3jl7A8";
const UA_PUBLIC = "BCVxsr7N_eNgVRqvHtD0zTZsEc6-VV-JvLexhqUzORcxaOzi6-AYWXvTBHm4bjyPjs7Vd8pZGH6SRpkNtoIAiw4";
const UA_PRIVATE = "q1dXpw3UpT5VOmu_cf_v6ih07Aems3njxI-JWgLcM94";
const AUTH = "BTBZMqHH6r4Tts7J_aSIgg";
const SALT = "DGv6ra1nlYgDCS1FRnbzlw";
const HEADER = "DGv6ra1nlYgDCS1FRnbzlwAAEABBBP4z9KsN6nGRTbVYI_c7VJSPQTBtkgcy27mlmlMoZIIgDll6e3vCYLocInmYWAmS6TlzAC8wEqKK6PBru3jl7A8";
const CIPHERTEXT = "8pfeW0KbunFT06SuDKoJH9Ql87S1QUrdirN6GcG7sFz1y1sqLgVi1VhjVkHsUoEsbI_0LpXMuGvnzQ";

Deno.test("RFC 8291 test vector", async () => {
  const plain = new TextEncoder().encode("When I grow up, I want to be a watermelon");
  const body = await encryptPayload(plain, UA_PUBLIC, AUTH, { asPrivate: AS_PRIVATE, asPublic: AS_PUBLIC, salt: SALT });
  // The RFC prints header and ciphertext as two separately encoded strings (86-byte header).
  assertEquals(bytesToB64u(body.slice(0, 86)), HEADER);
  assertEquals(bytesToB64u(body.slice(86)), CIPHERTEXT);
});

Deno.test("random encryption round-trips with the receiver key", async () => {
  const plain = new TextEncoder().encode(JSON.stringify({ title: "Tonight: كباب", body: "x" }));
  const body = await encryptPayload(plain, UA_PUBLIC, AUTH);
  // Receiver side (user agent) decrypts using ua_private.
  const salt = body.slice(0, 16);
  const asPub = body.slice(21, 21 + body[20]);
  const uaPubBytes = b64uToBytes(UA_PUBLIC);
  const uaPriv = await crypto.subtle.importKey("jwk", {
    kty: "EC", crv: "P-256", d: UA_PRIVATE,
    x: bytesToB64u(uaPubBytes.slice(1, 33)), y: bytesToB64u(uaPubBytes.slice(33, 65)),
  }, { name: "ECDH", namedCurve: "P-256" }, false, ["deriveBits"]);
  const asKey = await crypto.subtle.importKey("raw", asPub, { name: "ECDH", namedCurve: "P-256" }, false, []);
  const ecdh = new Uint8Array(await crypto.subtle.deriveBits({ name: "ECDH", public: asKey }, uaPriv, 256));
  const e = new TextEncoder();
  const hk = async (s: Uint8Array, ikm: Uint8Array, info: Uint8Array, n: number) =>
    new Uint8Array(await crypto.subtle.deriveBits({ name: "HKDF", hash: "SHA-256", salt: s, info },
      await crypto.subtle.importKey("raw", ikm, "HKDF", false, ["deriveBits"]), n * 8));
  const keyInfo = new Uint8Array([...e.encode("WebPush: info\0"), ...uaPubBytes, ...asPub]);
  const ikm = await hk(b64uToBytes(AUTH), ecdh, keyInfo, 32);
  const cek = await hk(salt, ikm, e.encode("Content-Encoding: aes128gcm\0"), 16);
  const nonce = await hk(salt, ikm, e.encode("Content-Encoding: nonce\0"), 12);
  const aes = await crypto.subtle.importKey("raw", cek, "AES-GCM", false, ["decrypt"]);
  const dec = new Uint8Array(await crypto.subtle.decrypt({ name: "AES-GCM", iv: nonce }, aes, body.slice(21 + asPub.length)));
  assertEquals(dec[dec.length - 1], 2);
  assertEquals(new TextDecoder().decode(dec.slice(0, -1)), new TextDecoder().decode(plain));
});

Deno.test("VAPID header carries a verifiable ES256 JWT", async () => {
  const kp = await crypto.subtle.generateKey({ name: "ECDSA", namedCurve: "P-256" }, true, ["sign", "verify"]);
  const jwk = await crypto.subtle.exportKey("jwk", kp.privateKey);
  const pub = new Uint8Array(await crypto.subtle.exportKey("raw", kp.publicKey));
  const v = { subject: "mailto:ops@example.org", publicKey: bytesToB64u(pub), privateKey: jwk.d! };
  const h = await vapidAuthorization("https://web.push.apple.com/abc/def", v, 1_000_000);
  const m = h.match(/^vapid t=([^,]+), k=(.+)$/);
  assert(m);
  const [head, claims, sig] = m[1].split(".");
  assertEquals(m[2], v.publicKey);
  const c = JSON.parse(new TextDecoder().decode(b64uToBytes(claims)));
  assertEquals(c.aud, "https://web.push.apple.com");
  assertEquals(c.sub, v.subject);
  assertEquals(c.exp, 1_000_000 + 43200);
  const ok = await crypto.subtle.verify({ name: "ECDSA", hash: "SHA-256" }, kp.publicKey, b64uToBytes(sig),
    new TextEncoder().encode(`${head}.${claims}`));
  assert(ok);
});

Deno.test("sendWebPush reports gone on 410 and ok on 201", async () => {
  const kp = await crypto.subtle.generateKey({ name: "ECDSA", namedCurve: "P-256" }, true, ["sign", "verify"]);
  const jwk = await crypto.subtle.exportKey("jwk", kp.privateKey);
  const v = { subject: "mailto:ops@example.org", publicKey: bytesToB64u(new Uint8Array(await crypto.subtle.exportKey("raw", kp.publicKey))), privateKey: jwk.d! };
  const target = { endpoint: "https://push.example/x", p256dh: UA_PUBLIC, auth: AUTH };
  const mk = (status: number) => (() => Promise.resolve(new Response(null, { status }))) as unknown as typeof fetch;
  const gone = await sendWebPush(target, { title: "t" }, v, { fetchFn: mk(410) });
  assertEquals([gone.ok, gone.gone], [false, true]);
  const ok = await sendWebPush(target, { title: "t" }, v, { fetchFn: mk(201) });
  assertEquals([ok.ok, ok.gone], [true, false]);
});
