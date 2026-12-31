import crypto from 'node:crypto';
import { db, FieldValue } from '../../lib/firebase.js';
import {
  handleError,
  handleOptions,
  readJsonBody,
  sendJson,
} from '../../lib/http.js';
import { sendMail } from '../../lib/mailer.js';
import { verifyPaymobHmac } from '../../lib/paymob.js';

function generateInsuranceId() {
  const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  const bytes = crypto.randomBytes(8);
  let code = '';
  for (let i = 0; i < 8; i += 1) {
    code += alphabet[bytes[i] % alphabet.length];
  }
  return `INS-${code}`;
}

async function parseFormOrJson(req) {
  if (typeof req.body === 'string' && req.headers['content-type']?.includes('application/x-www-form-urlencoded')) {
    return Object.fromEntries(new URLSearchParams(req.body));
  }
  if (req.body && typeof req.body === 'object') {
    return req.body;
  }
  const chunks = [];
  for await (const c of req) chunks.push(c);
  const raw = Buffer.concat(chunks).toString('utf8');
  if (req.headers['content-type']?.includes('application/x-www-form-urlencoded')) {
    return Object.fromEntries(new URLSearchParams(raw));
  }
  return raw ? JSON.parse(raw) : {};
}

export default async function handler(req, res) {
  if (handleOptions(req, res)) return;
  if (req.method !== 'POST') {
    return sendJson(res, 405, { error: 'Method not allowed.' });
  }

  try {
    const body = await parseFormOrJson(req);
    const isPaymob = process.env.PAYMENT_MODE === 'paymob';
    let paymentId = isPaymob ? '' : String(body.paymentId || '').trim();
    let providerRef = null;

    if (isPaymob) {
      const hmac = String(req.query?.hmac || body.hmac || '');
      const secret = process.env.PAYMOB_HMAC_SECRET || '';
      if (!verifyPaymobHmac(body.obj, hmac, secret)) {
        return sendJson(res, 403, { error: 'Invalid Paymob HMAC signature.' });
      }
      if (body.obj.success !== true && body.obj.success !== 'true') {
        return sendJson(res, 200, { ok: false, message: 'Payment not successful.' });
      }
      paymentId = String(body.obj.order?.merchant_order_id || '').trim();
      providerRef = `PAYMOB-${body.obj.id || Date.now()}`;
    }

    if (!paymentId) {
      return sendJson(res, 400, { error: 'paymentId is required.' });
    }

    const payRef = db.collection('payments').doc(paymentId);
    const result = await db.runTransaction(async (tx) => {
      const paySnap = await tx.get(payRef);
      if (!paySnap.exists) {
        const err = new Error('Payment not found.');
        err.statusCode = 404;
        throw err;
      }

      const payment = paySnap.data();
            if (
              isPaymob &&
              (Number(body.obj.amount_cents) !== payment.amountEgp * 100 ||
                body.obj.currency !== 'EGP')
            ) {
              const err = new Error('Paid amount does not match the plan price.');
              err.statusCode = 400;
              throw err;
            }
      const userRef = db.collection('users').doc(payment.uid);
      const userSnap = await tx.get(userRef);
      if (!userSnap.exists) {
        const err = new Error('Customer not found.');
        err.statusCode = 404;
        throw err;
      }
      const user = userSnap.data();

      if (payment.status === 'paid') {
        return {
          alreadyPaid: true,
          insuranceId: user.insuranceId,
          email: user.email,
          name: user.name,
        };
      }

      const insuranceId = user.insuranceId || generateInsuranceId();
      const now = FieldValue.serverTimestamp();
      const startsAt = new Date();
      const expiresAt = new Date(startsAt);
      expiresAt.setFullYear(expiresAt.getFullYear() + 1);

      tx.update(payRef, {
        status: 'paid',
        providerRef: providerRef || payment.providerRef || `MOCK-${Date.now()}`,
        paidAt: now,
      });

      tx.update(userRef, {
        applicationStatus: 'active',
        insuranceId,
        policyStartsAt: startsAt,
        policyExpiresAt: expiresAt,
        updatedAt: now,
      });

      return {
        alreadyPaid: false,
        insuranceId,
        email: user.email,
        name: user.name,
      };
    });

    if (!result.alreadyPaid && result.email) {
      await sendMail({
        to: result.email,
        subject: 'Your Cairo Auto Shield Insurance ID',
        text: `Hi ${result.name},\n\nYour payment is confirmed and your policy is now active!\nYour Insurance ID is: ${result.insuranceId}\n\nUse this Insurance ID and your password to log in to the app.`,
      }).catch((e) => console.error('Failed to send Insurance ID email:', e));
    }

    const isForm = req.headers['content-type']?.includes('application/x-www-form-urlencoded');
    if (isForm) {
      res.setHeader('Content-Type', 'text/html; charset=utf-8');
      return res.status(200).send(`<!doctype html>
<html><body style="font-family:system-ui;padding:32px;text-align:center;">
  <h2>Payment Confirmed!</h2>
  <p>Your Insurance ID has been emailed to you. You can now return to the app and log in with your Insurance ID.</p>
</body></html>`);
    }

    return sendJson(res, 200, {
      ok: true,
      alreadyPaid: result.alreadyPaid,
      insuranceId: result.insuranceId,
    });
  } catch (err) {
    return handleError(res, err);
  }
}
