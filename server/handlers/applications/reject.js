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

export default async function handler(req, res) {
  if (handleOptions(req, res)) return;
  if (req.method !== 'POST') {
    return sendJson(res, 405, { error: 'Method not allowed.' });
  }

  try {
    await verifyAuth(req, ['company']);
    const body = await readJsonBody(req);
    const customerId = String(body.customerId || '').trim();
    const reason = String(body.reason || '').trim();

    if (!customerId) {
      return sendJson(res, 400, { error: 'customerId is required.' });
    }
    if (reason.length < 3) {
      return sendJson(res, 400, { error: 'A rejection reason is required.' });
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
        error: `Cannot reject application in status "${customer.applicationStatus}".`,
      });
    }

    await ref.update({
      applicationStatus: 'rejected',
      rejectionReason: reason,
      updatedAt: FieldValue.serverTimestamp(),
    });

    if (customer.email) {
      await sendMail({
        to: customer.email,
        subject: 'Car Insurance Application Update',
        text: `Hi ${customer.name},\n\nUnfortunately your application was rejected for the following reason:\n${reason}`,
      }).catch((e) => console.error('Rejection email error:', e));
    }

    await sendPushToUser(customerId, {
      title: 'Application Rejected',
      body: `Reason: ${reason}`,
      data: { type: 'application_status', status: 'rejected' },
    }).catch(() => {});

    return sendJson(res, 200, {
      ok: true,
      customerId,
      applicationStatus: 'rejected',
      rejectionReason: reason,
    });
  } catch (err) {
    return handleError(res, err);
  }
}
