import { auth, db } from '../lib/firebase.js';
import { handleError, handleOptions, readJsonBody, sendJson } from '../lib/http.js';
import { sendMail } from '../lib/mailer.js';

export default async function handler(req, res) {
  if (handleOptions(req, res)) return;
  if (req.method !== 'POST') {
    return sendJson(res, 405, { error: 'Method not allowed.' });
  }

  try {
    const body = await readJsonBody(req);
    const insuranceId = String(body.insuranceId || '')
      .replace(/\s+/g, '').replace(/[‐‑‒–—−]/g, '-').toUpperCase();
    if (!insuranceId) {
      return sendJson(res, 400, { error: 'Insurance ID is required.' });
    }

    const usersSnap = await db
      .collection('users')
      .where('insuranceId', '==', insuranceId)
      .limit(1)
      .get();

    if (!usersSnap.empty) {
      const user = usersSnap.docs[0].data();
      if (user.role === 'customer' && user.email) {
        const link = await auth.generatePasswordResetLink(user.email);
        await sendMail({
          to: user.email,
          subject: 'Cairo Auto Shield — Password Reset',
          text: `Hi ${user.name || 'Customer'},\n\nReset your password using this link:\n${link}`,
        }).catch((e) => console.error('Reset email error:', e));
      }
    }

    return sendJson(res, 200, {
      ok: true,
      message: 'If this Insurance ID exists, a password reset link has been sent to the registered email.',
    });
  } catch (err) {
    return handleError(res, err);
  }
}
