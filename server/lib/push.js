import admin, { db, FieldValue } from './firebase.js';

export async function sendPushToUser(uid, { title, body, data = {} }) {
  if (!uid) return;
  const snap = await db.collection('users').doc(uid).get();
  if (!snap.exists) return;

  const tokens = Array.isArray(snap.data().fcmTokens)
    ? snap.data().fcmTokens.filter(Boolean)
    : [];
  if (tokens.length === 0) return;

  const stringData = Object.fromEntries(
    Object.entries(data).map(([k, v]) => [k, String(v ?? '')])
  );

  const response = await admin.messaging().sendEachForMulticast({
    tokens,
    notification: { title, body },
    data: stringData,
  });

  const invalidTokens = [];
  response.responses.forEach((r, idx) => {
    if (
      !r.success &&
      (r.error?.code === 'messaging/registration-token-not-registered' ||
        r.error?.code === 'messaging/invalid-registration-token')
    ) {
      invalidTokens.push(tokens[idx]);
    }
  });

  if (invalidTokens.length > 0) {
    await snap.ref.update({
      fcmTokens: FieldValue.arrayRemove(...invalidTokens),
    });
  }
}

export async function sendPushToRole(role, payload) {
  const snap = await db.collection('users').where('role', '==', role).get();
  await Promise.all(
    snap.docs.map((doc) => sendPushToUser(doc.id, payload).catch(() => {}))
  );
}
