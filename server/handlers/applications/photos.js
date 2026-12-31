import { db, FieldValue } from '../../lib/firebase.js';
import {
  handleError,
  handleOptions,
  readJsonBody,
  sendJson,
  verifyAuth,
} from '../../lib/http.js';

export default async function handler(req, res) {
  if (handleOptions(req, res)) return;
  if (req.method !== 'POST') {
    return sendJson(res, 405, { error: 'Method not allowed.' });
  }

  try {
    const { uid } = await verifyAuth(req, ['customer']);
    const body = await readJsonBody(req);
    const urls = Array.isArray(body.photoUrls) ? body.photoUrls : null;

    if (!urls || urls.length > 4) {
      return sendJson(res, 400, { error: 'Provide up to 4 photo URLs.' });
    }

    const cleanUrls = urls
      .map((u) => String(u || '').trim())
      .filter((u) => u.startsWith('https://'));

    if (cleanUrls.length !== urls.length) {
      return sendJson(res, 400, { error: 'All photo URLs must use HTTPS.' });
    }

    await db.collection('users').doc(uid).update({
      'vehicle.photoUrls': cleanUrls,
      updatedAt: FieldValue.serverTimestamp(),
    });

    return sendJson(res, 200, { ok: true, photoUrls: cleanUrls });
  } catch (err) {
    return handleError(res, err);
  }
}
