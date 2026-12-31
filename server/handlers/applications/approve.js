import { db, FieldValue } from '../../lib/firebase.js';
import {
  handleError,
  handleOptions,
  readJsonBody,
  sendJson,
  verifyAuth,
} from '../../lib/http.js';
import { sendMail } from '../../lib/mailer.js';
import { sendPushToUser } from '../../lib/push.js';
import { createOrReusePendingPayment, getPublicBaseUrl } from '../payments/create.js';

export default async function handler(req, res) {
  if (handleOptions(req, res)) return;
  if (req.method !== 'POST') {
    return sendJson(res, 405, { error: 'Method not allowed.' });
  }

  try {
    await verifyAuth(req, ['company']);
    const body = await readJsonBody(req);
    const customerId = String(body.customerId || '').trim();
    if (!customerId) {
      return sendJson(res, 400, { error: 'customerId is required.' });
    }

    const ref = db.collection('users').doc(customerId);
    const snap = await ref.get();
    if (!snap.exists) {
      return sendJson(res, 404, { error: 'Customer application not found.' });
    }

    const customer = snap.data();
    if (customer.role !== 'customer') {
      return sendJson(res, 400, { error: 'Target user is not a customer.' });
    }
    if (customer.applicationStatus !== 'pending') {
      return sendJson(res, 409, {
        error: `Cannot approve application in status "${customer.applicationStatus}".`,
      });
    }

    await ref.update({
      applicationStatus: 'approved_awaiting_payment',
      rejectionReason: null,
      updatedAt: FieldValue.serverTimestamp(),
    });

    const payment = await createOrReusePendingPayment({
      uid: customerId,
      user: customer,
      baseUrl: getPublicBaseUrl(req),
    });

    if (customer.email) {
      await sendMail({
        to: customer.email,
        subject: 'Your Car Insurance Application is Approved',
        text: `Hi ${customer.name},\n\nGreat news! Your application has been approved.\nPlease complete your yearly payment (EGP ${customer.planPriceEgp}) using this link:\n${payment.paymentUrl}\n\nAfter payment, you will receive your Insurance ID by email.`,
      }).catch((e) => console.error('Approval email error:', e));
    }

    await sendPushToUser(customerId, {
      title: 'Application Approved',
      body: 'Your insurance application was approved! Check your email for the payment link.',
      data: { type: 'application_status', status: 'approved_awaiting_payment' },
    }).catch(() => {});

    return sendJson(res, 200, {
      ok: true,
      customerId,
      applicationStatus: 'approved_awaiting_payment',
      paymentUrl: payment.paymentUrl,
    });
  } catch (err) {
    return handleError(res, err);
  }
}
