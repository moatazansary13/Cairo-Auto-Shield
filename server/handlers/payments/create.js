import crypto from 'node:crypto';
import { db, FieldValue } from '../../lib/firebase.js';
import {
  handleError,
  handleOptions,
  readJsonBody,
  sendJson,
  verifyAuth,
} from '../../lib/http.js';
import { getPlan } from '../../lib/plans.js';
import { createPaymobCheckoutUrl } from '../../lib/paymob.js';

export function getPublicBaseUrl(req) {
  const configured = process.env.PUBLIC_BASE_URL ||
    (process.env.VERCEL_PROJECT_PRODUCTION_URL
      ? `https://${process.env.VERCEL_PROJECT_PRODUCTION_URL}`
      : '');
  if (configured) {
    const url = new URL(configured);
    if (url.protocol !== 'https:') {
      throw new Error('PUBLIC_BASE_URL must use HTTPS.');
    }
    return url.origin;
  }
  const proto = req.headers['x-forwarded-proto'] || 'https';
  const host = req.headers['x-forwarded-host'] || req.headers.host;
  return `${proto}://${host}`;
}

export async function createOrReusePendingPayment({ uid, user, baseUrl }) {
  const existingSnap = await db
    .collection('payments')
    .where('uid', '==', uid)
    .where('status', '==', 'pending')
    .limit(1)
    .get();

  let paymentId;
  if (!existingSnap.empty) {
    paymentId = existingSnap.docs[0].id;
  } else {
    const plan = getPlan(user.planId);
    if (!plan) {
      const err = new Error('Customer has no valid plan.');
      err.statusCode = 400;
      throw err;
    }

    paymentId = crypto.randomUUID();
    await db.collection('payments').doc(paymentId).set({
      uid,
      planId: plan.id,
      amountEgp: plan.priceEgp,
      status: 'pending',
      mode: process.env.PAYMENT_MODE || 'mock',
      providerRef: null,
      createdAt: FieldValue.serverTimestamp(),
      paidAt: null,
    });
  }

  const mode = process.env.PAYMENT_MODE || 'mock';
  if (mode === 'paymob') {
    const plan = getPlan(user.planId);
    const paymentUrl = await createPaymobCheckoutUrl({
      paymentId,
      amountEgp: plan ? plan.priceEgp : user.planPriceEgp,
      customer: user,
    });
    return { paymentId, paymentUrl };
  }

  return {
    paymentId,
    paymentUrl: `${baseUrl}/api/payments/page?paymentId=${encodeURIComponent(paymentId)}`,
  };
}

export default async function handler(req, res) {
  if (handleOptions(req, res)) return;
  if (req.method !== 'POST') {
    return sendJson(res, 405, { error: 'Method not allowed.' });
  }

  try {
    const { uid, user } = await verifyAuth(req, ['customer', 'company']);
    const body = await readJsonBody(req);
    const targetUid = user.role === 'company' ? String(body.customerId || uid) : uid;

    const targetSnap = await db.collection('users').doc(targetUid).get();
    if (!targetSnap.exists) {
      return sendJson(res, 404, { error: 'Customer not found.' });
    }
    const targetUser = targetSnap.data();
    if (targetUser.applicationStatus !== 'approved_awaiting_payment') {
      return sendJson(res, 409, {
        error: 'Application is not awaiting payment.',
      });
    }

    const result = await createOrReusePendingPayment({
      uid: targetUid,
      user: targetUser,
      baseUrl: getPublicBaseUrl(req),
    });

    return sendJson(res, 200, result);
  } catch (err) {
    return handleError(res, err);
  }
}
