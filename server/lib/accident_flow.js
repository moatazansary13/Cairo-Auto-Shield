export function isTruckActiveStatus(status) {
  return status === 'accepted' || status === 'assigned' || status === 'truck_on_way';
}

export const ACCIDENT_TRANSITIONS = {
  submitted: {
    accepted: { role: 'company', requiresReason: false },
    declined: { role: 'company', requiresReason: true },
  },
  accepted: {
    truck_on_way: { role: 'truck', requiresReason: false, requiresAssignment: true },
  },
  assigned: {
    truck_on_way: { role: 'truck', requiresReason: false, requiresAssignment: true },
  },
  truck_on_way: {
    to_mechanic: { role: 'truck', requiresReason: false },
  },
  to_mechanic: {
    being_fixed: { role: 'company', requiresReason: false },
  },
  being_fixed: {
    ready_for_pickup: { role: 'company', requiresReason: false },
  },
  ready_for_pickup: {
    completed: { role: 'company', requiresReason: false },
  },
};

export function validateAccidentTransition({
  currentStatus,
  nextStatus,
  actorRole,
  actorUid,
  accident,
  reason = '',
}) {
  const allowedFromCurrent = ACCIDENT_TRANSITIONS[currentStatus];
  if (!allowedFromCurrent || !allowedFromCurrent[nextStatus]) {
    const err = new Error(
      `Invalid status transition from "${currentStatus}" to "${nextStatus}".`
    );
    err.statusCode = 409;
    throw err;
  }

  const rule = allowedFromCurrent[nextStatus];
  if (actorRole !== rule.role) {
    const err = new Error(`Only ${rule.role} can move status to "${nextStatus}".`);
    err.statusCode = 403;
    throw err;
  }

  if (actorRole === 'truck' && accident.assignedTruckId !== actorUid) {
    const err = new Error('You are not assigned to this accident.');
    err.statusCode = 403;
    throw err;
  }

  if (rule.requiresAssignment && (!accident.assignedTruckId || !accident.mechanicShopId)) {
    const err = new Error(
      'Company must assign a tow truck and mechanic shop before dispatch.'
    );
    err.statusCode = 409;
    throw err;
  }

  if (rule.requiresReason && String(reason || '').trim().length < 3) {
    const err = new Error('A decline reason is required.');
    err.statusCode = 400;
    throw err;
  }

  return true;
}
