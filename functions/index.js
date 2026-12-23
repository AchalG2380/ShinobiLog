const { onRequest } = require('firebase-functions/v2/https');
const { defineSecret } = require('firebase-functions/params');
const admin = require('firebase-admin');

admin.initializeApp();

const GEMINI_API_KEY = defineSecret('GEMINI_API_KEY');
const DEFAULT_MODEL = 'gemini-3.5-flash';
const MAX_REQUEST_BYTES = 512 * 1024; // 512 KB safety cap

// Lightweight per-instance rate limiter (uid -> timestamps[])
const rateBuckets = new Map();
const RATE_LIMIT_WINDOW_MS = 60_000;
const RATE_LIMIT_MAX = 20;

function checkRateLimit(key) {
  const now = Date.now();
  const hits = (rateBuckets.get(key) || []).filter((t) => now - t < RATE_LIMIT_WINDOW_MS);
  if (hits.length >= RATE_LIMIT_MAX) return false;
  hits.push(now);
  rateBuckets.set(key, hits);
  return true;
}

async function verifyBearerToken(req) {
  const authHeader = req.headers.authorization || '';
  if (!authHeader.startsWith('Bearer ')) return null;
  const token = authHeader.slice('Bearer '.length).trim();
  if (!token) return null;
  try {
    return await admin.auth().verifyIdToken(token);
  } catch {
    return null;
  }
}

/**
 * Gemini AI Proxy
 * Deploy:
 *   cd functions && npm install
 *   firebase functions:secrets:set GEMINI_API_KEY
 *   firebase deploy --only functions
 * Build app with:
 *   --dart-define=AI_PROXY_URL=https://<region>-<project>.cloudfunctions.net/aiProxy
 */
exports.aiProxy = onRequest(
  { cors: true, secrets: [GEMINI_API_KEY], maxInstances: 5 },
  async (req, res) => {
    if (req.method !== 'POST') {
      res.status(405).json({ error: { message: 'Method not allowed' } });
      return;
    }

    const decoded = await verifyBearerToken(req);
    if (!decoded) {
      res.status(401).json({ error: { message: 'Authentication required.' } });
      return;
    }

    if (!checkRateLimit(decoded.uid)) {
      res.status(429).json({ error: { message: 'Too many requests. Please slow down.' } });
      return;
    }

    if (!req.body || typeof req.body !== 'object' || !Array.isArray(req.body.contents)) {
      res.status(400).json({ error: { message: 'Invalid request body: contents array required.' } });
      return;
    }

    const serialized = JSON.stringify(req.body);
    if (serialized.length > MAX_REQUEST_BYTES) {
      res.status(413).json({ error: { message: 'Request payload is too large.' } });
      return;
    }

    const apiKey = GEMINI_API_KEY.value();
    if (!apiKey) {
      res.status(500).json({ error: { message: 'GEMINI_API_KEY secret is not configured.' } });
      return;
    }

    try {
      const upstream = await fetch(
        `https://generativelanguage.googleapis.com/v1beta/models/${DEFAULT_MODEL}:generateContent`,
        {
          method: 'POST',
          headers: {
            'content-type': 'application/json',
            'x-goog-api-key': apiKey,
          },
          body: serialized,
        },
      );
      const bodyText = await upstream.text();
      res.status(upstream.status).type('application/json').send(bodyText);
    } catch (err) {
      res.status(502).json({ error: { message: `Upstream error: ${err.message}` } });
    }
  },
);

/**
 * Google News RSS CORS Proxy
 * Build app with:
 *   --dart-define=NEWS_PROXY_URL=https://<region>-<project>.cloudfunctions.net/newsProxy
 */
exports.newsProxy = onRequest({ cors: true, maxInstances: 5 }, async (req, res) => {
  if (req.method !== 'GET') {
    res.status(405).send('Method not allowed');
    return;
  }

  const q = String(req.query.q || 'Technology').slice(0, 120);
  const hl = String(req.query.hl || 'en-IN').replace(/[^a-zA-Z-]/g, '');
  const gl = String(req.query.gl || 'IN').replace(/[^a-zA-Z]/g, '');
  const ceid = String(req.query.ceid || `${gl}:en`).replace(/[^a-zA-Z:_-]/g, '');

  const url = `https://news.google.com/rss/search?q=${encodeURIComponent(q)}&hl=${hl}&gl=${gl}&ceid=${ceid}`;
  try {
    const upstream = await fetch(url);
    const xml = await upstream.text();
    res
      .status(upstream.status)
      .set('Cache-Control', 'public, max-age=1800')
      .type('application/rss+xml')
      .send(xml);
  } catch (err) {
    res.status(502).send(`Upstream error: ${err.message}`);
  }
});
