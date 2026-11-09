// WordDuel: verifies a "Sign in with Apple" / "Sign in with Google" identity token and returns a WordDuel session.
// Secrets (Supabase ▸ Edge Functions ▸ Secrets):
//   GOOGLE_CLIENT_IDS  comma separated OAuth client IDs of the iOS app (required for Google)
//   APPLE_BUNDLE_IDS   comma separated app bundle ids (defaults to the two WordDuel ids below)
import { createClient } from "npm:@supabase/supabase-js@2";
import { createRemoteJWKSet, jwtVerify } from "npm:jose@5";

const APPLE_JWKS = createRemoteJWKSet(new URL("https://appleid.apple.com/auth/keys"));
const GOOGLE_JWKS = createRemoteJWKSet(new URL("https://www.googleapis.com/oauth2/v3/certs"));
const csv = (s?: string | null) => (s ?? "").split(",").map((x) => x.trim()).filter(Boolean);
const APPLE_AUDIENCES = csv(Deno.env.get("APPLE_BUNDLE_IDS") ?? "com.matinarslan.sozduel,com.rufatrashidov.sozduelapp7");
const GOOGLE_AUDIENCES = csv(Deno.env.get("GOOGLE_CLIENT_IDS"));

const cors = { "Access-Control-Allow-Origin": "*", "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type" };
const reply = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });

async function sha256hex(s: string) {
  const d = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(s));
  return [...new Uint8Array(d)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return reply(405, { message: "method_not_allowed" });
  let body: { provider?: string; id_token?: string; nonce?: string; hint?: string };
  try { body = await req.json(); } catch { return reply(400, { message: "bad_request" }); }
  const { provider, id_token, nonce } = body;
  if ((provider !== "apple" && provider !== "google") || typeof id_token !== "string" || id_token.length < 20 || id_token.length > 8000 ||
      typeof nonce !== "string" || nonce.length < 8 || nonce.length > 200) return reply(400, { message: "bad_request" });

  let subject = "", email: string | null = null;
  try {
    if (provider === "apple") {
      if (!APPLE_AUDIENCES.length) return reply(503, { message: "provider_not_configured" });
      const { payload } = await jwtVerify(id_token, APPLE_JWKS, { issuer: "https://appleid.apple.com", audience: APPLE_AUDIENCES, clockTolerance: 5 });
      if (payload.nonce !== await sha256hex(nonce)) throw new Error("nonce");
      subject = String(payload.sub ?? "");
      const verified = payload.email_verified === true || payload.email_verified === "true";
      email = verified && typeof payload.email === "string" ? payload.email : null;
    } else {
      if (!GOOGLE_AUDIENCES.length) return reply(503, { message: "provider_not_configured" });
      const { payload } = await jwtVerify(id_token, GOOGLE_JWKS, { issuer: ["https://accounts.google.com", "accounts.google.com"], audience: GOOGLE_AUDIENCES, clockTolerance: 5 });
      if (payload.nonce !== nonce) throw new Error("nonce");
      subject = String(payload.sub ?? "");
      email = payload.email_verified === true && typeof payload.email === "string" ? payload.email : null;
    }
    if (!subject) throw new Error("subject");
  } catch (_e) {
    return reply(401, { message: "invalid_token" });
  }

  const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, { auth: { persistSession: false } });
  const { data, error } = await admin.rpc("wd_acc_oauth", { p_provider: provider, p_subject: subject, p_email: email, p_hint: (body.hint ?? "").slice(0, 40) });
  if (error) return reply(500, { message: error.message });
  return reply(200, data);
});
