import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import admin from 'firebase-admin';

const __dirname = path.dirname(fileURLToPath(import.meta.url));

function initFirebaseAdmin() {
  if (admin.apps.length > 0) return admin.app();

  const rawJson = process.env.FIREBASE_SERVICE_ACCOUNT_JSON;
  if (rawJson) {
    const serviceAccount = JSON.parse(rawJson);
    return admin.initializeApp({
      credential: admin.credential.cert(serviceAccount),
    });
  }

  const localKeyPath = path.resolve(__dirname, '..', 'serviceAccountKey.json');
  if (fs.existsSync(localKeyPath)) {
    const serviceAccount = JSON.parse(fs.readFileSync(localKeyPath, 'utf8'));
    return admin.initializeApp({
      credential: admin.credential.cert(serviceAccount),
    });
  }

  throw new Error(
    'Missing Firebase credentials. Set FIREBASE_SERVICE_ACCOUNT_JSON or place server/serviceAccountKey.json locally (do not commit).'
  );
}

async function upsertAuthUser({ email, password, displayName }) {
  try {
    const existing = await admin.auth().getUserByEmail(email);
    await admin.auth().updateUser(existing.uid, {
      password,
      displayName,
    });
    return existing;
  } catch (err) {
    if (err.code === 'auth/user-not-found') {
      return admin.auth().createUser({
        email,
        password,
        displayName,
      });
    }
    throw err;
  }
}

async function seedAccounts(db) {
  const accounts = [
    {
      email: 'company@carinsurance.demo',
      password: process.env.SEED_COMPANY_PASSWORD || 'Company123!',
      name: 'Cairo Auto Insurance Admin',
      phone: '+201000000001',
      role: 'company',
    },
    {
      email: 'truck1@carinsurance.demo',
      password: process.env.SEED_TRUCK_PASSWORD || 'Truck123!',
      name: 'Tow Truck Alpha (Nasr City)',
      phone: '+201000000002',
      role: 'truck',
    },
    {
      email: 'truck2@carinsurance.demo',
      password: process.env.SEED_TRUCK_PASSWORD || 'Truck123!',
      name: 'Tow Truck Beta (Maadi)',
      phone: '+201000000003',
      role: 'truck',
    },
  ];

  const now = admin.firestore.FieldValue.serverTimestamp();
  for (const acc of accounts) {
    const userRecord = await upsertAuthUser({
      email: acc.email,
      password: acc.password,
      displayName: acc.name,
    });

    await db.collection('users').doc(userRecord.uid).set(
      {
        uid: userRecord.uid,
        role: acc.role,
        name: acc.name,
        phone: acc.phone,
        email: acc.email,
        applicationStatus: 'active',
        fcmTokens: [],
        updatedAt: now,
        createdAt: now,
      },
      { merge: true }
    );
    console.log(`Seeded ${acc.role}: ${acc.email} (uid: ${userRecord.uid})`);
  }
}

async function seedMechanicShops(db) {
  const shops = [
    {
      id: 'nasr_city_auto',
      name: 'Nasr City Auto Care',
      address: 'Abbas El Akkad St, Nasr City, Cairo',
      lat: 30.0561,
      lng: 31.3301,
    },
    {
      id: 'maadi_motors',
      name: 'Maadi Motors Workshop',
      address: 'Road 9, Maadi, Cairo',
      lat: 29.9602,
      lng: 31.2569,
    },
    {
      id: 'dokki_garage',
      name: 'Dokki Express Garage',
      address: 'Tahrir St, Dokki, Giza',
      lat: 30.0385,
      lng: 31.2119,
    },
  ];

  for (const shop of shops) {
    await db.collection('mechanicShops').doc(shop.id).set(
      {
        name: shop.name,
        address: shop.address,
        lat: shop.lat,
        lng: shop.lng,
      },
      { merge: true }
    );
    console.log(`Seeded mechanic shop: ${shop.name}`);
  }
}

async function main() {
  initFirebaseAdmin();
  const db = admin.firestore();
  await seedAccounts(db);
  await seedMechanicShops(db);
  console.log('Seed completed successfully.');
}

main().catch((err) => {
  console.error('Seed failed:', err);
  process.exit(1);
});
