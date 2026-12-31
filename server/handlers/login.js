import crypto from 'node:crypto';
import { auth, db, FieldValue } from '../lib/firebase.js';
import { handleError, handleOptions, readJsonBody, sendJson } from '../lib/http.js';

const MAX_ATTEMPTS = 5;
const LOCK_MINUTES = 15;
const GENERIC_ERROR = 'Invalid insurance ID or password.';

function rateLimitKey(insuranceId, req) {
  const ip = String(req.headers['x-forwarded-for'] || 'unknown').split(',')[0].trim();
  return crypto
    .createHash('sha256')
    .update(`${insuranceId.toUpperCase()}:${ip}`)
    .digest('hex');
}

export default async function handler(req, res) {
  if (handleOptions(req, res)) return;
  if (req.method !== 'POST') {
    return sendJson(res, 405, { error: 'Method not allowed.' });
  }

  try {
    const body = await readJsonBody(req);
    const insuranceId = String(body.insuranceId || '')
      .replace(/\s+/g, '').replace(/[‐‑‒–—−]/g, '-').toUpperCase();
    const password = String(body.password || '');

    if (!insuranceId || !password) {
      return sendJson(res, 400, { error: 'Insurance ID and password are required.' });
    }

    const webApiKey = process.env.FIREBASE_WEB_API_KEY;
    if (!webApiKey) {
      return sendJson(res, 500, { error: 'FIREBASE_WEB_API_KEY is not configured.' });
    }

    const key = rateLimitKey(insuranceId, req);
    const limitRef = db.collection('loginRateLimits').doc(key);
    const limitSnap = await limitRef.get();
    if (limitSnap.exists) {
      const data = limitSnap.data();
      const lockedUntil = data.lockedUntil?.toMillis ? data.lockedUntil.toMillis() : 0;
      if (lockedUntil > Date.now()) {
        return sendJson(res, 429, {
          error: 'Too many failed attempts. Please try again later.',
        });
      }
    }

    const usersSnap = await db
      .collection('users')
      .where('insuranceId', '==', insuranceId)
      .limit(1)
      .get();

    if (usersSnap.empty) {
      await recordFailure(limitRef);
      return sendJson(res, 401, { error: GENERIC_ERROR });
    }

    const userDoc = usersSnap.docs[0];
    const user = userDoc.data();
    if (user.role !== 'customer' || user.applicationStatus !== 'active' || !user.email) {
      await recordFailure(limitRef);
      return sendJson(res, 401, { error: GENERIC_ERROR });
    }

    let verifyRes;
    let verification;
    try {
      verifyRes = await fetch(
        `https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=${encodeURIComponent(webApiKey)}`,
        {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({
            email: user.email,
            password,
            returnSecureToken: true,
          }),
          signal: AbortSignal.timeout(10000),
        }
      );
      verification = await verifyRes.json();
    } catch {
      return sendJson(res, 503, { error: 'Login service is temporarily unavailable. Please try again.' });
    }

    if (!verifyRes.ok) {
      const code = String(verification.error?.message || '').split(' : ')[0];
      if (['INVALID_LOGIN_CREDENTIALS', 'INVALID_PASSWORD', 'EMAIL_NOT_FOUND', 'USER_DISABLED'].includes(code)) {
        await recordFailure(limitRef);
        return sendJson(res, 401, { error: GENERIC_ERROR });
      }
      if (verifyRes.status === 429 || code === 'TOO_MANY_ATTEMPTS_TRY_LATER') {
        return sendJson(res, 429, { error: 'Too many attempts. Please try again later.' });
      }
      console.error('Firebase password verification unavailable:', verifyRes.status, code);
      return sendJson(res, 503, { error: 'Login service is temporarily unavailable. Please try again.' });
    }

    if (verification.localId !== userDoc.id) {
      await recordFailure(limitRef);
      return sendJson(res, 401, { error: GENERIC_ERROR });
    }

    await limitRef.delete().catch(() => {});
    const customToken = await auth.createCustomToken(userDoc.id);

    return sendJson(res, 200, { customToken });
  } catch (err) {
    return handleError(res, err);
  }
}

async function recordFailure(limitRef) {
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(limitRef);
    const prev = snap.exists ? snap.data().attempts || 0 : 0;
    const attempts = prev + 1;
    const lockedUntil =
      attempts >= MAX_ATTEMPTS
        ? new Date(Date.now() + LOCK_MINUTES * 60 * 1000)
        : null;

    tx.set(
      limitRef,
      {
        attempts: attempts >= MAX_ATTEMPTS ? 0 : attempts,
        lockedUntil,
        updatedAt: FieldValue.serverTimestamp(),
      },
      { merge: true }
    );
  });
}
