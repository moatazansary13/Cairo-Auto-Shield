import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import admin from 'firebase-admin';

const __dirname = path.dirname(fileURLToPath(import.meta.url));

if (admin.apps.length === 0) {
  const rawJson = process.env.FIREBASE_SERVICE_ACCOUNT_JSON;
  if (rawJson) {
    admin.initializeApp({
      credential: admin.credential.cert(JSON.parse(rawJson)),
    });
  } else {
    const localKeyPath = path.resolve(__dirname, '..', 'serviceAccountKey.json');
    if (fs.existsSync(localKeyPath)) {
      admin.initializeApp({
        credential: admin.credential.cert(
          JSON.parse(fs.readFileSync(localKeyPath, 'utf8'))
        ),
      });
    } else {
      admin.initializeApp();
    }
  }
}

export const db = admin.firestore();
export const auth = admin.auth();
export const FieldValue = admin.firestore.FieldValue;
export default admin;
