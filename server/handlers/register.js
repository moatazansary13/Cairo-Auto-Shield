import { auth, db, FieldValue } from '../lib/firebase.js';
import { handleError, handleOptions, readJsonBody, sendJson } from '../lib/http.js';
import { getPlan } from '../lib/plans.js';
import { sendPushToRole } from '../lib/push.js';

export default async function handler(req, res) {
  if (handleOptions(req, res)) return;
  if (req.method !== 'POST') {
    return sendJson(res, 405, { error: 'Method not allowed.' });
  }

  let createdUid = null;
  try {
    const body = await readJsonBody(req);
    const name = String(body.name || '').trim();
    const phone = String(body.phone || '').trim();
    const email = String(body.email || '').trim().toLowerCase();
    const password = String(body.password || '');
    const planId = String(body.planId || '').trim();
    const vehicle = body.vehicle || {};

    const model = String(vehicle.model || '').trim();
    const year = Number(vehicle.year);
    const plate = String(vehicle.plate || '').trim();
    const color = String(vehicle.color || '').trim();

    if (!/^[\p{L}\p{M}\s.'-]{3,60}$/u.test(name)) {
      return sendJson(res, 400, { error: 'Enter a valid name (letters only).' });
    }
    if (!/^01[0125]\d{8}$/.test(phone)) {
      return sendJson(res, 400, { error: 'Enter a valid Egyptian mobile number.' });
    }
    if (!/^[\w.+-]+@[\w-]+(\.[\w-]+)+$/.test(email)) {
      return sendJson(res, 400, { error: 'Enter a valid email address.' });
    }
    if (password.length < 8 || !/[A-Za-z]/.test(password) || !/\d/.test(password)) {
      return sendJson(res, 400, { error: 'Password needs 8+ characters with letters and numbers.' });
    }
    const maxYear = new Date().getFullYear() + 1;
    if (!model || !Number.isInteger(year) || year < 1950 || year > maxYear) {
      return sendJson(res, 400, { error: 'Enter a valid vehicle model and year.' });
    }
    if (!/^(?=.*\p{L})(?=.*\p{N})[\p{L}\p{N}\s-]{2,12}$/u.test(plate)) {
      return sendJson(res, 400, { error: 'Enter a valid license plate.' });
    }
    if (!/^[\p{L}\s]{3,20}$/u.test(color)) {
      return sendJson(res, 400, { error: 'Enter a valid color.' });
    }

    const plan = getPlan(planId);
    if (!plan) {
      return sendJson(res, 400, { error: 'Invalid insurance plan selected.' });
    }

    let userRecord;
    try {
      userRecord = await auth.createUser({
        email,
        password,
        displayName: name,
      });
      createdUid = userRecord.uid;
    } catch (err) {
      if (err.code === 'auth/email-already-exists') {
        return sendJson(res, 409, { error: 'An account with this email already exists.' });
      }
      throw err;
    }

    const now = FieldValue.serverTimestamp();
    await db.collection('users').doc(userRecord.uid).set({
      uid: userRecord.uid,
      role: 'customer',
      name,
      phone,
      email,
      applicationStatus: 'pending',
      rejectionReason: null,
      insuranceId: null,
      address: null,
      planId: plan.id,
      planPriceEgp: plan.priceEgp,
      vehicle: {
        model,
        year,
        plate,
        color,
        photoUrls: [],
      },
      fcmTokens: [],
      createdAt: now,
      updatedAt: now,
    });

    await sendPushToRole('company', {
      title: 'New Insurance Application',
      body: `${name} applied for ${plan.name} (${model}).`,
      data: { type: 'application', customerId: userRecord.uid },
    }).catch(() => {});

    return sendJson(res, 201, {
      uid: userRecord.uid,
      applicationStatus: 'pending',
      planId: plan.id,
      planPriceEgp: plan.priceEgp,
    });
  } catch (err) {
    if (createdUid) {
      await auth.deleteUser(createdUid).catch(() => {});
    }
    return handleError(res, err);
  }
}
