// LibPulse Cloud Functions
//  - exchangeFacebookToken: swaps a short-lived Facebook login token for a
//    long-lived one (about 60 days) and returns Page tokens derived from it.
//    The App Secret stays here, never in the phone app.
//  - cleanupExpiredStories: every hour, deletes 24-hour stories that have
//    expired, including their photo/video files.
const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { onSchedule } = require("firebase-functions/v2/scheduler");
const { defineSecret, defineString } = require("firebase-functions/params");
const admin = require("firebase-admin");

admin.initializeApp();

const REGION = "europe-west1"; // must match the app (lib/services/social_service.dart)
const GRAPH = "https://graph.facebook.com/v27.0";
const FB_APP_ID = defineString("FB_APP_ID");
const FB_APP_SECRET = defineSecret("FB_APP_SECRET");

async function graph(path, params) {
  const url = `${GRAPH}${path}?${new URLSearchParams(params)}`;
  const res = await fetch(url);
  const body = await res.json();
  if (!res.ok || body.error) {
    const msg = body.error ? body.error.message : `HTTP ${res.status}`;
    throw new HttpsError("failed-precondition", `Facebook: ${msg}`);
  }
  return body;
}

exports.exchangeFacebookToken = onCall(
  { region: REGION, secrets: [FB_APP_SECRET] },
  async (req) => {
    if (!req.auth) throw new HttpsError("unauthenticated", "Sign in first.");
    const token = req.data && req.data.token;
    if (typeof token !== "string" || token.length < 20 || token.length > 2000) {
      throw new HttpsError("invalid-argument", "Missing Facebook token.");
    }
    const appId = FB_APP_ID.value();
    const secret = FB_APP_SECRET.value();

    // 1. Check the token is valid and was issued to OUR app.
    const dbg = await graph("/debug_token", { input_token: token, access_token: `${appId}|${secret}` });
    if (!dbg.data || !dbg.data.is_valid || String(dbg.data.app_id) !== String(appId)) {
      throw new HttpsError("permission-denied", "That Facebook token is not valid for this app.");
    }
    // 2. If this Firebase account signed in with Facebook, it must be the same person.
    const ids = (req.auth.token.firebase && req.auth.token.firebase.identities) || {};
    const fbIds = ids["facebook.com"] || [];
    if (fbIds.length && !fbIds.includes(String(dbg.data.user_id))) {
      throw new HttpsError("permission-denied", "Facebook account does not match the signed-in user.");
    }

    // 3. Exchange for a long-lived user token.
    const ex = await graph("/oauth/access_token", {
      grant_type: "fb_exchange_token",
      client_id: appId,
      client_secret: secret,
      fb_exchange_token: token,
    });

    // 4. Page tokens from a long-lived user token do not expire.
    const accounts = await graph("/me/accounts", {
      fields: "id,name,access_token,tasks,picture{url}",
      limit: "50",
      access_token: ex.access_token,
    });

    return {
      userToken: ex.access_token,
      expiresIn: ex.expires_in || null,
      pages: (accounts.data || []).map((p) => ({
        id: p.id,
        name: p.name,
        access_token: p.access_token,
        tasks: p.tasks || [],
        picture: p.picture && p.picture.data ? p.picture.data.url : null,
      })),
    };
  }
);

exports.cleanupExpiredStories = onSchedule(
  { region: REGION, schedule: "every 60 minutes" },
  async () => {
    const db = admin.firestore();
    const bucket = admin.storage().bucket();
    const expired = await db
      .collection("stories")
      .where("expiresAt", "<=", admin.firestore.Timestamp.now())
      .limit(300)
      .get();
    for (const doc of expired.docs) {
      const path = doc.get("storagePath");
      if (path) await bucket.file(path).delete({ ignoreNotFound: true }).catch(() => {});
      await doc.ref.delete();
    }
    console.log(`Deleted ${expired.size} expired stories`);
  }
);
