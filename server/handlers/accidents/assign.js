import { validPoint } from '../../lib/coordinates.js';
import { isTruckActiveStatus } from '../../lib/accident_flow.js';
import { db, FieldValue } from '../../lib/firebase.js';
import {
  handleError,
  handleOptions,
  readJsonBody,
  sendJson,
  verifyAuth,
} from '../../lib/http.js';
import { sendPushToUser } from '../../lib/push.js';

export default async function handler(req, res) {
  if (handleOptions(req, res)) return;
  if (req.method !== 'POST') {
    return sendJson(res, 405, { error: 'Method not allowed.' });
  }

  try {
    const { uid } = await verifyAuth(req, ['company']);
    const body = await readJsonBody(req);
    const accidentId = String(body.accidentId || '').trim();
    const truckId = String(body.truckId || '').trim();
    const mechanicShopId = String(body.mechanicShopId || '').trim();

    if (!accidentId || !truckId || !mechanicShopId) {
      return sendJson(res, 400, {
        error: 'accidentId, truckId, and mechanicShopId are required.',
      });
    }

    const [accSnap, truckSnap, shopSnap] = await Promise.all([
      db.collection('accidents').doc(accidentId).get(),
      db.collection('users').doc(truckId).get(),
      db.collection('mechanicShops').doc(mechanicShopId).get(),
    ]);

    if (!accSnap.exists) return sendJson(res, 404, { error: 'Accident not found.' });
    if (!['accepted', 'assigned'].includes(accSnap.data().status)) {
      return sendJson(res, 409, {
        error: 'Accept the claim before assigning assistance.',
      });
    }
    if (!truckSnap.exists || truckSnap.data().role !== 'truck') {
      return sendJson(res, 400, { error: 'Invalid tow truck selected.' });
    }
    if (!shopSnap.exists) {
      return sendJson(res, 400, { error: 'Invalid mechanic shop selected.' });
    }

    const truckJobs = await db.collection('accidents').where('assignedTruckId', '==', truckId).get();
    if (truckJobs.docs.some((doc) => doc.id !== accidentId && isTruckActiveStatus(doc.data().status))) {
      return sendJson(res, 409, { error: 'This tow truck is busy with another accident.' });
    }

    const truck = truckSnap.data();
    const shop = shopSnap.data();
    if (!validPoint(shop.lat, shop.lng)) {
      return sendJson(res, 400, { error: 'The mechanic shop needs valid GPS coordinates.' });
    }

    const accident = accSnap.data();
    const history = Array.isArray(accident.statusHistory) ? [...accident.statusHistory] : [];
    if (accident.status !== 'assigned') {
      history.push({
        status: 'assigned',
        byUid: uid,
        byRole: 'company',
        note: 'Tow truck and mechanic assigned',
        at: new Date().toISOString(),
      });
    }

    await accSnap.ref.update({
      status: 'assigned',
      statusHistory: history,
      assignedTruckId: truckId,
      assignedTruckName: truck.name || truck.email,
      mechanicShopId,
      mechanicShopName: shop.name,
      mechanicLocation: {
        lat: shop.lat,
        lng: shop.lng,
        address: shop.address || '',
      },
      updatedAt: FieldValue.serverTimestamp(),
    });

    await sendPushToUser(truckId, {
      title: 'New Tow Job Assigned',
      body: `Assigned to ${accSnap.data().customerName || 'a customer'} (${shop.name}).`,
      data: { type: 'accident', accidentId },
    }).catch(() => {});

    return sendJson(res, 200, {
      ok: true,
      accidentId,
      status: 'assigned',
      assignedTruckId: truckId,
      mechanicShopId,
    });
  } catch (err) {
    return handleError(res, err);
  }
}
