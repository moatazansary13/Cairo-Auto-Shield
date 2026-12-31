import { db } from '../../lib/firebase.js';

function escapeHtml(str) {
  return String(str || '')
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;');
}

export default async function handler(req, res) {
  if (req.method !== 'GET') {
    res.status(405).send('Method not allowed');
    return;
  }

  const paymentId = String(req.query?.paymentId || '').trim();
  if (!paymentId) {
    res.status(400).send('Missing paymentId');
    return;
  }

  const paySnap = await db.collection('payments').doc(paymentId).get();
  if (!paySnap.exists) {
    res.status(404).send('Payment not found');
    return;
  }

  const payment = paySnap.data();
  const userSnap = await db.collection('users').doc(payment.uid).get();
  const user = userSnap.exists ? userSnap.data() : {};
  const isPaid = payment.status === 'paid';

  res.setHeader('Content-Type', 'text/html; charset=utf-8');
  res.status(200).send(`<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width,initial-scale=1" />
  <title>Cairo Auto Shield — Mock Payment</title>
  <style>
    body { font-family: system-ui, sans-serif; background: #f4f6f9; margin: 0; padding: 24px; display: flex; justify-content: center; }
    .card { background: #fff; max-width: 440px; width: 100%; border-radius: 16px; padding: 24px; box-shadow: 0 4px 18px rgba(0,0,0,.08); }
    h1 { margin-top: 0; font-size: 20px; color: #0f4c81; }
    .row { display: flex; justify-content: space-between; margin: 10px 0; }
    .badge { display: inline-block; padding: 4px 10px; border-radius: 999px; font-size: 12px; font-weight: 600; background: ${isPaid ? '#dcfce7' : '#fef3c7'}; color: ${isPaid ? '#166534' : '#92400e'}; }
    button { width: 100%; padding: 14px; border: 0; border-radius: 12px; background: #0f4c81; color: #fff; font-size: 16px; font-weight: 600; cursor: pointer; margin-top: 16px; }
    button:disabled { opacity: .6; cursor: not-allowed; }
    .msg { margin-top: 14px; font-size: 14px; color: #166534; }
  </style>
</head>
<body>
  <div class="card">
    <h1>Cairo Auto Shield — Test Payment</h1>
    <span class="badge">${isPaid ? 'PAID' : 'AWAITING PAYMENT'}</span>
    <div class="row"><span>Customer</span><strong>${escapeHtml(user.name)}</strong></div>
    <div class="row"><span>Plan</span><strong>${escapeHtml(String(payment.planId || '').toUpperCase())}</strong></div>
    <div class="row"><span>Amount</span><strong>EGP ${escapeHtml(payment.amountEgp)}</strong></div>
    ${
      isPaid
        ? `<p class="msg">Payment already confirmed. Check your email for your Insurance ID.</p>`
        : `<form method="POST" action="/api/payments/callback">
             <input type="hidden" name="paymentId" value="${escapeHtml(paymentId)}" />
             <button type="submit">Confirm Mock Payment (EGP ${escapeHtml(payment.amountEgp)})</button>
           </form>`
    }
  </div>
</body>
</html>`);
}
