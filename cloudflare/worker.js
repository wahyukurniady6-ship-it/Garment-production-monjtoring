const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Access-Control-Allow-Headers": "Authorization, Content-Type",
  "Access-Control-Max-Age": "86400"
};

function json(data, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json; charset=utf-8" }
  });
}

function toHex(buffer) {
  return [...new Uint8Array(buffer)].map(b => b.toString(16).padStart(2, "0")).join("");
}

async function makeSignature(privateKey, token, expire) {
  const key = await crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(privateKey),
    { name: "HMAC", hash: "SHA-1" },
    false,
    ["sign"]
  );
  const signature = await crypto.subtle.sign(
    "HMAC",
    key,
    new TextEncoder().encode(token + expire)
  );
  return toHex(signature);
}

async function verifyFirebaseUser(request, env) {
  const authorization = request.headers.get("Authorization") || "";
  if (!authorization.startsWith("Bearer ")) {
    throw new Error("Token login Firebase tidak ditemukan.");
  }
  const idToken = authorization.slice(7).trim();
  if (!idToken) throw new Error("Token login Firebase kosong.");

  const tokenInfoResponse = await fetch(
    "https://oauth2.googleapis.com/tokeninfo?id_token=" + encodeURIComponent(idToken)
  );
  if (!tokenInfoResponse.ok) throw new Error("Token login Firebase tidak valid atau sudah kedaluwarsa.");
  const tokenInfo = await tokenInfoResponse.json();

  const projectId = env.FIREBASE_PROJECT_ID;
  if (!projectId || tokenInfo.aud !== projectId ||
      tokenInfo.iss !== "https://securetoken.google.com/" + projectId ||
      !tokenInfo.sub || Number(tokenInfo.exp) <= Math.floor(Date.now() / 1000)) {
    throw new Error("Identitas Firebase tidak cocok dengan project aplikasi.");
  }

  const profileUrl = "https://firestore.googleapis.com/v1/projects/" +
    encodeURIComponent(projectId) + "/databases/(default)/documents/users/" +
    encodeURIComponent(tokenInfo.sub);
  const profileResponse = await fetch(profileUrl, {
    headers: { "Authorization": "Bearer " + idToken }
  });
  if (!profileResponse.ok) throw new Error("Profil pengguna Firebase tidak dapat diverifikasi.");
  const profile = await profileResponse.json();
  if (profile.fields?.active?.booleanValue !== true) {
    throw new Error("Akun belum aktif atau tidak memiliki izin upload foto QC.");
  }
  return tokenInfo.sub;
}

export default {
  async fetch(request, env) {
    if (request.method === "OPTIONS") {
      return new Response(null, { status: 204, headers: corsHeaders });
    }
    const url = new URL(request.url);
    if (url.pathname !== "/auth" || request.method !== "POST") {
      return json({ error: "Not found" }, 404);
    }
    try {
      await verifyFirebaseUser(request, env);
      if (!env.IMAGEKIT_PRIVATE_KEY || !env.IMAGEKIT_PUBLIC_KEY) {
        return json({ error: "ImageKit belum dikonfigurasi pada Worker." }, 500);
      }
      const token = crypto.randomUUID();
      const expire = Math.floor(Date.now() / 1000) + 10 * 60;
      const signature = await makeSignature(env.IMAGEKIT_PRIVATE_KEY, token, expire);
      return json({
        token,
        expire,
        signature,
        publicKey: env.IMAGEKIT_PUBLIC_KEY
      });
    } catch (error) {
      return json({ error: error?.message || "Authentication failed" }, 401);
    }
  }
};
