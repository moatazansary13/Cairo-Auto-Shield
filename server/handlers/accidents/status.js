import { db, FieldValue } from '../../lib/firebase.js';
import { validateAccidentTransition } from '../../lib/accident_flow.js';
import {
  handleError,
  handleOptions,
  readJsonBody,
  sendJson,
  verifyAuth,
} from '../../lib/http.js';
import { sendPushToRole, sendPushToUser } from '../../lib/push.js';

export default async function handler(req, res) {
  if (handleOptions(req, res)) return;
  if (req.method !== 'POST') {
    return sendJson(res, 405, { error: 'Method not allowed.' });
  }

  try {
    const { uid, user } = await verifyAuth(req, ['company', 'truck']);
    const body = await readJsonBody(req);
    const accidentId = String(body.accidentId || '').trim();
    const nextStatus = String(body.nextStatus || '').trim();
    const reason = String(body.reason || '').trim();

    if (!accidentId || !nextStatus) {
      return sendJson(res, 400, { error: 'accidentId and nextStatus are required.' });
    }

    const accRef = db.collection('accidents').doc(accidentId);
    let customerId = null;
    await db.runTransaction(async (tx) => {
      const snap = await tx.get(accRef);
      if (!snap.exists) {
        const err = new Error('Accident not found.');
        err.statusCode = 404;
        throw err;
      }

      const accident = snap.data();
      customerId = accident.customerId;
      validateAccidentTransition({
        currentStatus: accident.status,
        nextStatus,
        actorRole: user.role,
        actorUid: uid,
        accident,
        reason,
      });

      const history = Array.isArray(accident.statusHistory)
        ? [...accident.statusHistory]
        : [];
      history.push({
        status: nextStatus,
        byUid: uid,
        byRole: user.role,
        note: reason || `Moved to ${nextStatus}`,
        at: new Date().toISOString(),
      });

      const update = {
        status: nextStatus,
        statusHistory: history,
        updatedAt: FieldValue.serverTimestamp(),
      };
      if (nextStatus === 'declined') {
        update.declineReason = reason;
      }

      tx.update(accRef, update);
    });

    if (customerId) {
      await sendPushToUser(customerId, {
        title: 'Claim Status Updated',
        body: `Your accident claim is now: ${nextStatus.replace(/_/g, ' ')}.`,
        data: { type: 'accident', accidentId, status: nextStatus },
      }).catch(() => {});
    }
    if (user.role === 'truck') {
      await sendPushToRole('company', {
        title: 'Truck Job Update',
        body: `Claim ${accidentId.slice(0, 8)} moved to ${nextStatus.replace(/_/g, ' ')}.`,
        data: { type: 'accident', accidentId, status: nextStatus },
      }).catch(() => {});
    }

    return sendJson(res, 200, { ok: true, accidentId, status: nextStatus });
  } catch (err) {
    return handleError(res, err);
  }
}
