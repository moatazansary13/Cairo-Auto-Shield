import test from 'node:test';
import assert from 'node:assert/strict';
import crypto from 'node:crypto';
import { isTruckActiveStatus, validateAccidentTransition } from '../lib/accident_flow.js';
import { verifyPaymobHmac } from '../lib/paymob.js';

test('the truck becomes available once the job is sent to the mechanic', () => {
  for (const status of ['accepted', 'assigned', 'truck_on_way']) {
    assert.equal(isTruckActiveStatus(status), true);
  }
  for (const status of ['to_mechanic', 'being_fixed', 'ready_for_pickup', 'completed']) {
    assert.equal(isTruckActiveStatus(status), false);
  }
});

test('the assigned driver can send the job to the mechanic but cannot advance repairs', () => {
  const handoff = {
    currentStatus: 'truck_on_way',
    nextStatus: 'to_mechanic',
    actorRole: 'truck',
    actorUid: 'truck-1',
    accident: { assignedTruckId: 'truck-1', mechanicShopId: 'shop-1' },
  };
  assert.equal(validateAccidentTransition(handoff), true);
  assert.throws(
    () => validateAccidentTransition({ ...handoff, actorUid: 'truck-2' }),
    /not assigned/i,
  );
  assert.throws(
    () => validateAccidentTransition({ ...handoff, currentStatus: 'to_mechanic', nextStatus: 'being_fixed' }),
    /Only company/i,
  );
});

test('valid accident status transitions succeed in exact order', () => {
  const assigned = { assignedTruckId: 'truck-1', mechanicShopId: 'shop-1' };

  assert.equal(validateAccidentTransition({
    currentStatus: 'assigned',
    nextStatus: 'truck_on_way',
    actorRole: 'truck',
    actorUid: 'truck-1',
    accident: assigned,
  }), true);

  assert.equal(
    validateAccidentTransition({
      currentStatus: 'submitted',
      nextStatus: 'accepted',
      actorRole: 'company',
      actorUid: 'comp-1',
      accident: {},
    }),
    true
  );

  assert.equal(
    validateAccidentTransition({
      currentStatus: 'accepted',
      nextStatus: 'truck_on_way',
      actorRole: 'truck',
      actorUid: 'truck-1',
      accident: assigned,
    }),
    true
  );

  assert.equal(
    validateAccidentTransition({
      currentStatus: 'truck_on_way',
      nextStatus: 'to_mechanic',
      actorRole: 'truck',
      actorUid: 'truck-1',
      accident: assigned,
    }),
    true
  );

  assert.equal(
    validateAccidentTransition({
      currentStatus: 'to_mechanic',
      nextStatus: 'being_fixed',
      actorRole: 'company',
      actorUid: 'comp-1',
      accident: assigned,
    }),
    true
  );

  assert.equal(
    validateAccidentTransition({
      currentStatus: 'being_fixed',
      nextStatus: 'ready_for_pickup',
      actorRole: 'company',
      actorUid: 'comp-1',
      accident: assigned,
    }),
    true
  );

  assert.equal(
    validateAccidentTransition({
      currentStatus: 'ready_for_pickup',
      nextStatus: 'completed',
      actorRole: 'company',
      actorUid: 'comp-1',
      accident: assigned,
    }),
    true
  );
});

test('invalid transitions, missing assignment, and missing decline reason throw', () => {
  assert.throws(
    () =>
      validateAccidentTransition({
        currentStatus: 'submitted',
        nextStatus: 'declined',
        actorRole: 'company',
        actorUid: 'comp-1',
        accident: {},
        reason: '',
      }),
    /reason is required/i
  );

  assert.throws(
    () =>
      validateAccidentTransition({
        currentStatus: 'accepted',
        nextStatus: 'truck_on_way',
        actorRole: 'truck',
        actorUid: 'truck-1',
        accident: { assignedTruckId: 'truck-1', mechanicShopId: null },
      }),
    /assign a tow truck and mechanic/i
  );

  assert.throws(
    () =>
      validateAccidentTransition({
        currentStatus: 'submitted',
        nextStatus: 'completed',
        actorRole: 'company',
        actorUid: 'comp-1',
        accident: {},
      }),
    /Invalid status transition/i
  );
});

test('verifyPaymobHmac accepts valid SHA-512 HMAC and rejects tampered data', () => {
  const secret = 'test_hmac_secret';
  const obj = {
    amount_cents: 600000,
    created_at: '2026-12-29T10:00:00',
    currency: 'EGP',
    error_occured: false,
    has_parent_transaction: false,
    id: 12345,
    integration_id: 999,
    is_3d_secure: true,
    is_auth: false,
    is_capture: false,
    is_refunded: false,
    is_standalone_payment: true,
    is_voided: false,
    order: { id: 555, merchant_order_id: 'pay-1' },
    owner: 1,
    pending: false,
    source_data: { pan: '2346', sub_type: 'MasterCard', type: 'card' },
    success: true,
  };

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
    obj.order.id,
    obj.owner,
    obj.pending,
    obj.source_data.pan,
    obj.source_data.sub_type,
    obj.source_data.type,
    obj.success,
  ]
    .map((v) => String(v))
    .join('');

  const validHmac = crypto.createHmac('sha512', secret).update(fields).digest('hex');

  assert.equal(verifyPaymobHmac(obj, validHmac, secret), true);
  assert.equal(verifyPaymobHmac({ ...obj, amount_cents: 100 }, validHmac, secret), false);
});
