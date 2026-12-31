import { validPoint } from '../../lib/coordinates.js';
import crypto from 'node:crypto';
import { db, FieldValue } from '../../lib/firebase.js';
import {
  handleError,
  handleOptions,
  readJsonBody,
  sendJson,
  verifyAuth,
} from '../../lib/http.js';
import { sendPushToRole } from '../../lib/push.js';

export default async function handler(req, res) {
  if (handleOptions(req, res)) return;
  if (req.method !== 'POST') {
    return sendJson(res, 405, { error: 'Method not allowed.' });
  }

  try {
    const { uid, user } = await verifyAuth(req, ['customer']);
    if (user.applicationStatus !== 'active') {
      return sendJson(res, 403, {
        error: 'Only active customers can submit accident reports.',
      });
    }

    const expiresAt = user.policyExpiresAt?.toDate?.();
    if (expiresAt && expiresAt < new Date()) {
      return sendJson(res, 403, { error: 'Your policy has expired. Please renew it first.' });
    }

    const body = await readJsonBody(req);
    const description = String(body.description || '').trim();
    const incidentAt = String(body.incidentAt || '').trim();
    const location = body.location || {};
    const { lat, lng } = location;
    const address = String(location.address || '').trim();
    const photoUrls = Array.isArray(body.photoUrls) ? body.photoUrls : [];

    if (description.length < 5) {
      return sendJson(res, 400, { error: 'Please describe what happened.' });
    }
    if (!incidentAt || Number.isNaN(Date.parse(incidentAt))) {
      return sendJson(res, 400, { error: 'Valid incident date and time are required.' });
    }
    if (Date.parse(incidentAt) > Date.now()) {
      return sendJson(res, 400, { error: 'Incident time cannot be in the future.' });
    }
    if (!validPoint(lat, lng)) {
      return sendJson(res, 400, { error: 'Valid accident coordinates are required.' });
    }
    if (photoUrls.length > 4) {
      return sendJson(res, 400, { error: 'Maximum 4 accident photos allowed.' });
    }
    const cleanPhotos = photoUrls
      .map((u) => String(u || '').trim())
      .filter((u) => u.startsWith('https://'));
    if (cleanPhotos.length !== photoUrls.length) {
      return sendJson(res, 400, { error: 'All photo URLs must use HTTPS.' });
    }

    const accidentId = crypto.randomUUID();
    const now = FieldValue.serverTimestamp();
    const nowIso = new Date().toISOString();

    await db.collection('accidents').doc(accidentId).set({
      customerId: uid,
      customerName: user.name || '',
      customerPhone: user.phone || '',
      insuranceId: user.insuranceId || '',
      vehicle: user.vehicle || null,
      status: 'submitted',
      declineReason: null,
      description,
      incidentAt,
      location: { lat, lng, address },
      photoUrls: cleanPhotos,
      assignedTruckId: null,
      assignedTruckName: null,
      mechanicShopId: null,
      mechanicShopName: null,
      mechanicLocation: null,
      statusHistory: [
        {
          status: 'submitted',
          byUid: uid,
          byRole: 'customer',
          note: 'Accident reported',
          at: nowIso,
        },
      ],
      createdAt: now,
      updatedAt: now,
    });

    await sendPushToRole('company', {
      title: 'New Accident Reported',
      body: `${user.name || 'Customer'} reported an accident.`,
      data: { type: 'accident', accidentId },
    }).catch(() => {});

    return sendJson(res, 201, { ok: true, accidentId, status: 'submitted' });
  } catch (err) {
    return handleError(res, err);
  }
}
