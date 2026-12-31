import crypto from 'node:crypto';

export async function createPaymobCheckoutUrl({
  paymentId,
  amountEgp,
  customer,
}) {
  const apiKey = process.env.PAYMOB_API_KEY;
  const integrationId = process.env.PAYMOB_INTEGRATION_ID;
  const iframeId = process.env.PAYMOB_IFRAME_ID;

  if (!apiKey || !integrationId || !iframeId) {
    throw new Error('Paymob environment variables are not configured.');
  }

  const authRes = await fetch('https://accept.paymob.com/api/auth/tokens', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ api_key: apiKey }),
  });
  const authData = await authRes.json();
  if (!authRes.ok || !authData.token) {
    throw new Error('Failed to authenticate with Paymob.');
  }

  const amountCents = Number(amountEgp) * 100;
  const orderRes = await fetch('https://accept.paymob.com/api/ecommerce/orders', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      auth_token: authData.token,
      delivery_needed: 'false',
      amount_cents: String(amountCents),
      currency: 'EGP',
      merchant_order_id: paymentId,
      items: [],
    }),
  });
  const orderData = await orderRes.json();
  if (!orderRes.ok || !orderData.id) {
    throw new Error('Failed to register Paymob order.');
  }

  const nameParts = String(customer.name || 'Customer Name').trim().split(/\s+/);
  const firstName = nameParts[0] || 'Customer';
  const lastName = nameParts.slice(1).join(' ') || 'User';

  const keyRes = await fetch('https://accept.paymob.com/api/acceptance/payment_keys', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      auth_token: authData.token,
      amount_cents: String(amountCents),
      expiration: 3600,
      order_id: orderData.id,
      currency: 'EGP',
      integration_id: Number(integrationId),
      billing_data: {
        apartment: 'NA',
        email: customer.email || 'customer@example.com',
        floor: 'NA',
        first_name: firstName,
        street: 'NA',
        building: 'NA',
        phone_number: customer.phone || '+201000000000',
        shipping_method: 'NA',
        postal_code: 'NA',
        city: 'Cairo',
        country: 'EG',
        last_name: lastName,
        state: 'Cairo',
      },
    }),
  });
  const keyData = await keyRes.json();
  if (!keyRes.ok || !keyData.token) {
    throw new Error('Failed to create Paymob payment key.');
  }

  return `https://accept.paymob.com/api/acceptance/iframes/${iframeId}?payment_token=${encodeURIComponent(keyData.token)}`;
}

export function verifyPaymobHmac(obj, receivedHmac, secret) {
  if (!obj || !receivedHmac || !secret) return false;

  const fields = [
    obj.amount_cents,
    obj.created_at,
    obj.currency,
    obj.error_occured,
    obj.has_parent_transaction,
    obj.id,
    obj.integration_id,
    obj.is_3d_secure,
    obj.is_auth,
    obj.is_capture,
    obj.is_refunded,
    obj.is_standalone_payment,
    obj.is_voided,
    obj.order?.id,
    obj.owner,
    obj.pending,
    obj.source_data?.pan,
    obj.source_data?.sub_type,
    obj.source_data?.type,
    obj.success,
  ];

  const concatenated = fields.map((v) => String(v ?? '')).join('');
  const expected = crypto
    .createHmac('sha512', secret)
    .update(concatenated)
    .digest('hex');

  const a = Buffer.from(expected, 'utf8');
  const b = Buffer.from(String(receivedHmac).toLowerCase(), 'utf8');
  return a.length === b.length && crypto.timingSafeEqual(a, b);
}
