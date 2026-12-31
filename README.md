# Cairo Auto Shield

A Flutter car insurance app with Firebase authentication and Firestore, a Node.js API on Vercel, Cloudinary uploads, and live tow-truck tracking.

## Features

- Customer insurance applications, approval, payment and Insurance ID login
- Accident reports with GPS, photos and local drafts
- Company review, truck and mechanic assignment, and claim status updates
- Live truck locations, navigation-style maps and driving routes
- Push notifications and email notifications

## Repository layout

| Path | Purpose |
| --- | --- |
| `lib/` | Flutter app, organized by feature |
| `server/api/` | Vercel API entry point |
| `server/handlers/` | API handlers |
| `server/lib/` | Shared server services |
| `server/scripts/` | Development seed data |
| `server/tests/` and `test/` | Node and Flutter tests |
| `firestore.rules` | Firestore access rules |
| `assets/maps/` | Navigation map style and credits |

## Local setup

1. Install Flutter 3.47.5 or a compatible version with Dart 3.13.4, Node.js 22, and the Android SDK. The Android build uses NDK 28.2.13676358.
2. Create a Firebase project. Enable Email/Password Authentication and Cloud Firestore.
3. Register Android package `com.carinsurance.demo` and place the downloaded configuration at `android/app/google-services.json`. Keep it out of Git.
4. Deploy the Firestore rules to the intended development project after reviewing them.

```powershell
npx --yes firebase-tools login
npx --yes firebase-tools deploy --only firestore:rules --project YOUR_FIREBASE_PROJECT_ID
```

The rules in GitHub do not deploy automatically. The command replaces the rules for the default Firestore database. The Firebase Console Rules tab can also publish the file.

### Server

```powershell
cd server
npm ci
npm test
```

For Vercel, connect the repository with the root directory set to `server`. Configure these environment variables in the deployment settings.

| Variable | Purpose |
| --- | --- |
| `FIREBASE_SERVICE_ACCOUNT_JSON` | Firebase Admin service account JSON |
| `FIREBASE_WEB_API_KEY` | Firebase Web API key for password verification |
| `GMAIL_USER`, `GMAIL_APP_PASSWORD` | Gmail account and app password for email |
| `CLOUDINARY_CLOUD_NAME`, `CLOUDINARY_API_KEY`, `CLOUDINARY_API_SECRET` | Signed photo uploads |
| `PUBLIC_BASE_URL` | HTTPS URL of the current Vercel deployment |
| `PAYMENT_MODE` | `mock` for development or `paymob` |
| `PAYMOB_API_KEY`, `PAYMOB_INTEGRATION_ID`, `PAYMOB_IFRAME_ID`, `PAYMOB_HMAC_SECRET` | Paymob configuration when enabled |

The complete variable list is in [server/.env.example](server/.env.example). Copy it to `server/.env` for local development and fill it with development values supplied by your team. The file is ignored by Git.

For a local seed run, Node can load that file explicitly from the `server` directory with `node --env-file=.env scripts/seed.js`. Set the same variables in Vercel for the deployed API. Share actual credentials through your team's private channel or grant access to the shared development services.

Mock payments are for development. Review payment and authentication security before any production deployment.

### Run the app

From the repository root, run

```powershell
flutter pub get
flutter run --dart-define=API_BASE_URL=https://YOUR_DEPLOYMENT.vercel.app
```

The app bundles `.env.example` for public defaults. The `API_BASE_URL` Dart define overrides its URL at build time. Rebuild after changing the URL. Never place secrets in app configuration.

### Optional development seed

The seed script creates or updates demo users and mechanic shops. It resets the seeded users' passwords and FCM token lists, so use a separate development Firebase project.

Provide `FIREBASE_SERVICE_ACCOUNT_JSON` in the environment or place the service account at `server/serviceAccountKey.json`. Optional password overrides are `SEED_COMPANY_PASSWORD` and `SEED_TRUCK_PASSWORD`.

```powershell
cd server
npm run seed
```

The script defines the demo email addresses and default development passwords.

## Verification

```powershell
flutter analyze
flutter test
cd server
npm test
```

For live tracking, assign a truck and mechanic to an accepted claim, then start driving from the truck account. Location permission and GPS must be enabled on the truck device. Customers can open the claim to see shared positions and the route.

See [CONTRIBUTING.md](CONTRIBUTING.md) for development practices and [map credits](assets/maps/README.md) for the map style licenses.
